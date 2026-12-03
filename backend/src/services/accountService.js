
const { pool, withTx } = require('../db');
const { audit } = require('../audit');
const { ApiError } = require('../errors');

const UUID_RE =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

function requiredString(value, field, maxLength = 150) {
  if (typeof value !== 'string' || !value.trim()) {
    throw new ApiError(400, `${field} is required`);
  }

  const result = value.trim();

  if (result.length > maxLength) {
    throw new ApiError(400, `${field} is too long`);
  }

  return result;
}

function optionalString(value, field, maxLength = 100) {
  if (value == null || value === '') return null;
  return requiredString(value, field, maxLength);
}

function validateCommon(body) {
  const login_id = requiredString(
    body.login_id,
    'login_id',
    50
  );

  const email = requiredString(body.email, 'email', 254).toLowerCase();

  const name = requiredString(
    body.name,
    'name',
    150
  );

  const department_id = requiredString(
    body.department_id,
    'department_id',
    36
  );

  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
    throw new ApiError(
      400,
      'A valid email address is required'
    );
  }

  if (!UUID_RE.test(department_id)) {
    throw new ApiError(
      400,
      'Invalid department_id'
    );
  }

  return {
    login_id,
    email,
    name,
    department_id
  };
}

async function inviteSupabaseUser({ email, name, loginId, role }) {
  const supabaseUrl = process.env.SUPABASE_URL?.replace(/\/+$/, '');
  const serviceKey = process.env.SUPABASE_SERVICE_ROLE_KEY;
  if (!supabaseUrl || !serviceKey) {
    throw new ApiError(500, 'Supabase Admin API is not configured');
  }

  const redirectTo = process.env.SUPABASE_INVITE_REDIRECT_URL ||
    'campusbarta://auth/callback';
  let response;
  try {
    const endpoint = new URL('/auth/v1/invite', supabaseUrl);
    endpoint.searchParams.set('redirect_to', redirectTo);
    response = await fetch(endpoint, {
      method: 'POST',
      headers: {
        apikey: serviceKey,
        Authorization: `Bearer ${serviceKey}`,
        'Content-Type': 'application/json'
      },
      body: JSON.stringify({
        email,
        data: { name, login_id: loginId, app_role: role }
      })
    });
  } catch (error) {
    console.error('Supabase invitation request failed:', error.message);
    throw new ApiError(503, 'Authentication service unavailable');
  }

  const data = await response.json().catch(() => ({}));
  if (!response.ok) {
    if (response.status === 409 || response.status === 422) {
      throw new ApiError(409, 'This email is already registered or invited');
    }
    console.error('Supabase invitation failed:', response.status);
    throw new ApiError(502, 'Could not send the account invitation email');
  }
  if (!data.id) {
    throw new ApiError(502, 'Supabase did not return an invited account ID');
  }
  return data;
}

async function deleteSupabaseUser(userId) {
  const supabaseUrl =
    process.env.SUPABASE_URL?.replace(/\/+$/, '');

  const serviceKey =
    process.env.SUPABASE_SERVICE_ROLE_KEY;

  if (!supabaseUrl || !serviceKey) return false;

  try {
    const response = await fetch(
      `${supabaseUrl}/auth/v1/admin/users/${encodeURIComponent(userId)}`,
      {
        method: 'DELETE',
        headers: {
          apikey: serviceKey,
          Authorization: `Bearer ${serviceKey}`
        }
      }
    );

    return response.ok;
  } catch (error) {
    console.error(
      'Supabase Auth rollback failed:',
      error.message
    );

    return false;
  }
}

async function createAccount(body, role, actorId) {
  if (!['student', 'teacher'].includes(role)) {
    throw new ApiError(
      400,
      'Unsupported account role'
    );
  }

  const common = validateCommon(body);

  // Accept any department that exists in the university database.
  // Department scoping is enforced by the selected department ID and
  // the account-creation permissions, not by a hard-coded pilot code.
  const department = await pool.query(
    `SELECT id
       FROM departments
      WHERE id = $1`,
    [common.department_id]
  );

  if (!department.rows[0]) {
    throw new ApiError(400, 'The selected department does not exist');
  }

  let extra = {};

  if (role === 'student') {
    const batch = requiredString(
      body.batch,
      'batch',
      30
    );

    const section = optionalString(
      body.section,
      'section',
      30
    );

    const semester = Number(body.current_semester);

    if (
      !Number.isInteger(semester) ||
      semester < 1 ||
      semester > 8
    ) {
      throw new ApiError(
        400,
        'current_semester must be between 1 and 8'
      );
    }

    extra = {
      batch,
      section,
      current_semester: semester
    };
  } else {
    extra = {
      designation: requiredString(
        body.designation,
        'designation',
        100
      ),
      phone: optionalString(
        body.phone,
        'phone',
        30
      ),
      room: optionalString(
        body.room,
        'room',
        50
      )
    };
  }

  // Check duplicate account before creating Supabase Auth user.
  const existing = await pool.query(
    `SELECT id
       FROM public.users
      WHERE login_id = $1 OR email = $2
      LIMIT 1`,
    [common.login_id, common.email]
  );

  if (existing.rows.length) {
    throw new ApiError(
      409,
      'Login ID or email already exists'
    );
  }

  // Send an invitation; the recipient chooses their own password.
  const authUser = await inviteSupabaseUser({
    email: common.email,
    name: common.name,
    loginId: common.login_id,
    role
  });

  try {
    await withTx(async (c) => {
      await c.query(
        `INSERT INTO public.users
          (id, login_id, email, name, role, status,
           department_id, batch, section, current_semester,
           must_change_password)
         VALUES
          ($1, $2, $3, $4, $5, 'invited',
           $6, $7, $8, $9, $10)`,
        [
          authUser.id,
          common.login_id,
          common.email,
          common.name,
          role,
          common.department_id,
          role === 'student' ? extra.batch : null,
          role === 'student' ? extra.section : null,
          role === 'student'
            ? extra.current_semester
            : null,
          true
        ]
      );

      if (role === 'teacher') {
        await c.query(
          `INSERT INTO public.faculty
            (id, name, designation, email, phone, room,
             department_id)
           VALUES ($1, $2, $3, $4, $5, $6, $7)`,
          [
            authUser.id,
            common.name,
            extra.designation,
            common.email,
            extra.phone,
            extra.room,
            common.department_id
          ]
        );
      }

      await audit(
        c,
        actorId,
        `account.${role}.create`,
        'user',
        authUser.id,
        null,
        {
          login_id: common.login_id,
          email: common.email,
          name: common.name,
          role,
          department_id: common.department_id
        }
      );
    });
  } catch (error) {
    const deleted = await deleteSupabaseUser(
      authUser.id
    );

    if (!deleted) {
      console.error(
        'IMPORTANT: Auth account cleanup needs attention for user ID:',
        authUser.id
      );
    }

    if (error.code === '23505') {
      throw new ApiError(
        409,
        'Login ID or email already exists'
      );
    }

    if (error.code === '23503') {
      throw new ApiError(
        400,
        'The selected department does not exist'
      );
    }

    throw error;
  }

  return {
    id: authUser.id,
    login_id: common.login_id,
    email: common.email,
    name: common.name,
    role,
    status: 'invited',
    invitation_sent: true,
    department_id: common.department_id,
    ...(role === 'student'
      ? {
          batch: extra.batch,
          section: extra.section,
          current_semester: extra.current_semester
        }
      : {
          designation: extra.designation,
          phone: extra.phone,
          room: extra.room
        })
  };
}

module.exports = { createAccount };