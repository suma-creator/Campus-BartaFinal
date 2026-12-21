
const { pool, withTx } = require('../db');
const { audit } = require('../audit');
const { ApiError } = require('../errors');
const crypto = require('node:crypto');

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

async function createSupabaseUser({ email, name, loginId, role, temporaryPassword }) {
  let supabaseUrl = process.env.SUPABASE_URL?.trim();
  while (supabaseUrl?.endsWith('/')) {
    supabaseUrl = supabaseUrl.slice(0, -1);
  }
  const serviceKey = process.env.SUPABASE_SERVICE_ROLE_KEY;
  if (!supabaseUrl || !serviceKey) {
    throw new ApiError(500, 'Supabase Admin API is not configured');
  }

  let response;
  try {
    response = await fetch(`${supabaseUrl}/auth/v1/admin/users`, {
      method: 'POST',
      headers: {
        apikey: serviceKey,
        Authorization: `Bearer ${serviceKey}`,
        'Content-Type': 'application/json'
      },
      body: JSON.stringify({
        email,
        password: temporaryPassword,
        email_confirm: true,
        user_metadata: { name, login_id: loginId, app_role: role }
      })
    });
  } catch (error) {
    console.error('Supabase account creation request failed:', error.message);
    throw new ApiError(503, 'Authentication service unavailable');
  }

  const data = await response.json().catch(() => ({}));
  if (!response.ok) {
    if (response.status === 409 || response.status === 422) {
      throw new ApiError(409, 'This email is already registered');
    }
    // Do not log request bodies, credentials, or service-role secrets.
    console.error('Supabase Auth account creation failed:', response.status,
      data.code || data.error_code || data.msg || data.message || 'Unknown Auth error');
    throw new ApiError(502, 'Could not create the authentication account');
  }
  if (!data.id) {
    throw new ApiError(502, 'Supabase did not return the created account ID');
  }
  return data;
}

async function deleteSupabaseUser(userId) {
  let supabaseUrl = process.env.SUPABASE_URL?.trim();
  while (supabaseUrl?.endsWith('/')) {
    supabaseUrl = supabaseUrl.slice(0, -1);
  }
  const serviceKey = process.env.SUPABASE_SERVICE_ROLE_KEY;

  if (!supabaseUrl || !serviceKey) {
    console.error('Supabase Auth deletion is not configured:', {
      hasUrl: Boolean(supabaseUrl),
      hasServiceRoleKey: Boolean(serviceKey)
    });
    return false;
  }

  // Retry transient network, rate-limit, and Supabase server failures.
  for (let attempt = 1; attempt <= 3; attempt += 1) {
    try {
      const response = await fetch(
        supabaseUrl + '/auth/v1/admin/users/' + encodeURIComponent(userId),
        {
          method: 'DELETE',
          headers: { apikey: serviceKey, Authorization: 'Bearer ' + serviceKey },
          signal: AbortSignal.timeout(10000)
        }
      );
      if (response.ok || response.status === 404) return true;
      const body = await response.json().catch(() => ({}));
      const errorCode = body.code || body.error_code || body.error || 'unknown';
      console.error('Supabase Auth deletion rejected:', {
        status: response.status, code: String(errorCode).slice(0, 120), attempt
      });
      if (response.status < 500 && response.status !== 429) return false;
    } catch (error) {
      console.error('Supabase Auth deletion request failed:', {
        name: error.name, message: error.message, attempt
      });
    }
    if (attempt < 3) await new Promise((resolve) => setTimeout(resolve, attempt * 1000));
  }
  return false;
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

  // A permanently deleted identity may be linked to a brand-new Auth UUID.
  // All official academic identity fields must match before relinking.
  const existing = await pool.query(
    `SELECT id, login_id, email, name, role, status, deleted_at,
            auth_user_id, department_id, batch, section, current_semester
       FROM public.users
      WHERE lower(trim(login_id)) = lower(trim($1))
         OR lower(trim(email)) = lower(trim($2))
      LIMIT 1`,
    [common.login_id, common.email]
  );
  const prior = existing.rows[0] || null;
  let relinkIdentity = false;

  if (prior) {
    const sameName = String(prior.name || '').trim().toLowerCase() === common.name.toLowerCase();
    const sameDepartment = prior.department_id === common.department_id;
    const sameStudentBatch = role !== 'student' || String(prior.batch || '') === String(extra.batch || '');
    const eligibleForRelink =
      prior.login_id.toLowerCase() === common.login_id.toLowerCase() &&
      prior.email == null &&
      prior.auth_user_id == null &&
      prior.deleted_at != null &&
      prior.status === 'disabled' &&
      prior.role === role &&
      sameName && sameDepartment && sameStudentBatch;

    if (!eligibleForRelink) {
      throw new ApiError(409, 'Login ID or email already exists, or the academic identity details do not match');
    }
    relinkIdentity = true;
  }

  // Create a confirmed Supabase Auth user with a one-time temporary password.
  // Email delivery is deliberately not part of account creation.
  const temporaryPassword = crypto.randomBytes(18).toString('base64url');
  const authUser = await createSupabaseUser({
    email: common.email,
    name: common.name,
    loginId: common.login_id,
    role,
    temporaryPassword
  });

  let identityId;
  try {
    await withTx(async (c) => {
      if (relinkIdentity) {
        const linked = await c.query(
          `UPDATE public.users
              SET auth_user_id=$2, email=$3, status='active',
                  deleted_at=NULL, deleted_by=NULL,
                  token_version=token_version+1, must_change_password=true
            WHERE id=$1 AND deleted_at IS NOT NULL
              AND auth_user_id IS NULL AND email IS NULL
            RETURNING id`,
          [prior.id, authUser.id, common.email]
        );
        if (!linked.rows[0]) {
          throw new ApiError(409, 'This academic identity has already been linked to another account');
        }
        identityId = linked.rows[0].id;
      } else {
        const inserted = await c.query(
          `INSERT INTO public.users
            (auth_user_id, login_id, email, name, role, status,
             department_id, batch, section, current_semester,
             must_change_password)
           VALUES
            ($1, $2, $3, $4, $5, 'active',
             $6, $7, $8, $9, $10)
           RETURNING id`,
          [
            authUser.id,
            common.login_id,
            common.email,
            common.name,
            role,
            common.department_id,
            role === 'student' ? extra.batch : null,
            role === 'student' ? extra.section : null,
            role === 'student' ? extra.current_semester : null,
            true
          ]
        );
        identityId = inserted.rows[0].id;
      }

      if (role === 'teacher') {
        await c.query(
          `INSERT INTO public.faculty
            (id, name, designation, email, phone, room,
             department_id)
           VALUES ($1, $2, $3, $4, $5, $6, $7)
           ON CONFLICT (id) DO UPDATE SET
             name=EXCLUDED.name, designation=EXCLUDED.designation,
             email=EXCLUDED.email, phone=EXCLUDED.phone,
             room=EXCLUDED.room, department_id=EXCLUDED.department_id`,
          [
            identityId,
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
        relinkIdentity ? `account.${role}.relink` : `account.${role}.create`,
        'user',
        identityId,
        null,
        {
          login_id: common.login_id,
          name: common.name,
          role,
          department_id: common.department_id,
          relinked_existing_identity: relinkIdentity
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
    id: identityId,
    login_id: common.login_id,
    email: common.email,
    name: common.name,
    role,
    status: 'active',
    relinked_existing_identity: relinkIdentity,
    must_change_password: true,
    temporary_password: temporaryPassword,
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

module.exports = { createAccount, deleteSupabaseUser };