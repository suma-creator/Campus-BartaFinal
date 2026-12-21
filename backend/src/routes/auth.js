
const express = require('express');
const { pool } = require('../db');
const { ApiError } = require('../errors');
const { requireAuth } = require('../auth');

const router = express.Router();

function getSupabaseConfig() {
  const url = process.env.SUPABASE_URL?.replace(/\/+$/, '');
  const anonKey = process.env.SUPABASE_ANON_KEY;

  if (!url || !anonKey) {
    throw new ApiError(
      500,
      'Supabase authentication is not configured'
    );
  }

  return { url, anonKey };
}

// Login using Student ID, Teacher ID, Admin ID or Email.
router.post('/login', async (req, res) => {
  const identifier =
    typeof req.body?.identifier === 'string'
      ? req.body.identifier.trim()
      : typeof req.body?.email === 'string'
        ? req.body.email.trim()
        : '';

  const password =
    typeof req.body?.password === 'string'
      ? req.body.password
      : '';

  if (!identifier || !password) {
    throw new ApiError(
      400,
      'Login ID/Email and password are required'
    );
  }

  // Find the application account.
  const { rows } = await pool.query(
    `SELECT id, auth_user_id, login_id, email, name, role, status
       FROM public.users
      WHERE status = 'active' AND deleted_at IS NULL AND email IS NOT NULL
        AND (lower(trim(login_id)) = lower(trim($1))
         OR lower(trim(email)) = lower(trim($1)))
      ORDER BY CASE
        WHEN lower(trim(login_id)) = lower(trim($1)) THEN 0
        ELSE 1
      END
      LIMIT 1`,
    [identifier]
  );

  const profile = rows[0];

  if (!profile || profile.status !== 'active') {
    throw new ApiError(
      401,
      'Invalid Login ID, Email or Password'
    );
  }

  const { url, anonKey } = getSupabaseConfig();

  let response;

  try {
    response = await fetch(
      `${url}/auth/v1/token?grant_type=password`,
      {
        method: 'POST',
        headers: {
          apikey: anonKey,
          'Content-Type': 'application/json'
        },
        body: JSON.stringify({
          email: profile.email,
          password
        })
      }
    );
  } catch (error) {
    console.error(
      'Supabase login connection failed:',
      error.message
    );

    throw new ApiError(
      503,
      'Authentication service unavailable'
    );
  }

  const data = await response.json().catch(() => ({}));

  if (!response.ok) {
    console.error('SUPABASE AUTH DIAGNOSTIC:', {
      status: response.status,
      error: data.error,
      error_code: data.error_code,
      message: data.msg || data.message
    });

    if (response.status >= 500) {
      throw new ApiError(
        503,
        'Authentication service unavailable'
      );
    }

    throw new ApiError(
      401,
      'Invalid Login ID, Email or Password'
    );
  }

  if (!data.access_token || !data.refresh_token || data.user?.id !== profile.auth_user_id) {
    throw new ApiError(
      502,
      'Invalid authentication response from Supabase'
    );
  }

  res.json({
    access_token: data.access_token,
    refresh_token: data.refresh_token,
    token_type: data.token_type,
    expires_in: data.expires_in,
    user: {
      id: profile.id,
      login_id: profile.login_id,
      email: profile.email,
      name: profile.name,
      role: profile.role
    }
  });
});

// Load the verified Campus Barta profile.
// Allow this endpoint even if the temporary password must be changed.
router.get(
  '/me',
  (req, res, next) =>
    requireAuth(req, res, next, {
      allowPasswordChange: true
    }),
  async (req, res) => {
    const { rows } = await pool.query(
      `SELECT id, login_id, email, name, role, status,
              department_id, batch, section, current_semester,
              must_change_password
         FROM public.users
        WHERE id = $1`,
      [req.user.id]
    );

    const user = rows[0];

    if (!user || user.status !== 'active') {
      throw new ApiError(
        401,
        'Account is not active or does not exist'
      );
    }

    res.json({ user });
  }
);

// Return the minimal profile for an invited account after Supabase verifies its invite link.
router.get(
  '/invitation',
  (req, res, next) => requireAuth(req, res, next, { allowInvited: true, allowPasswordChange: true }),
  async (req, res) => {
    if (req.user.status !== 'invited') {
      throw new ApiError(409, 'This account does not have a pending invitation');
    }
    const { rows } = await pool.query(
      `SELECT id, login_id, email, name, role, status,
              department_id, batch, section, current_semester
         FROM public.users WHERE id=$1`,
      [req.user.id]
    );
    const user = rows[0];
    res.json({ user: { ...user, must_change_password: true } });
  }
);

// Complete invitation only after the invited user chooses their own password.
router.post(
  '/complete-invitation',
  (req, res, next) => requireAuth(req, res, next, { allowInvited: true, allowPasswordChange: true }),
  async (req, res) => {
    if (req.user.status !== 'invited') {
      throw new ApiError(409, 'This account does not have a pending invitation');
    }
    const newPassword = typeof req.body?.new_password === 'string' ? req.body.new_password : '';
    if (newPassword.length < 8) {
      throw new ApiError(400, 'Password must contain at least 8 characters');
    }
    const { url, anonKey } = getSupabaseConfig();
    const token = req.headers.authorization?.split(' ')[1];
    let response;
    try {
      response = await fetch(`${url}/auth/v1/user`, {
        method: 'PUT',
        headers: {
          apikey: anonKey,
          Authorization: `Bearer ${token}`,
          'Content-Type': 'application/json'
        },
        body: JSON.stringify({ password: newPassword })
      });
    } catch (error) {
      console.error('Invitation password update failed:', error.message);
      throw new ApiError(503, 'Authentication service unavailable');
    }
    const data = await response.json().catch(() => ({}));
    if (!response.ok) {
      if (response.status >= 500) throw new ApiError(503, 'Authentication service unavailable');
      throw new ApiError(400, data.msg || data.message || 'Could not set account password');
    }
    const updated = await pool.query(
      `UPDATE public.users
          SET status='active', must_change_password=false
        WHERE id=$1 AND status='invited'
        RETURNING id`,
      [req.user.id]
    );
    if (!updated.rows[0]) throw new ApiError(409, 'Invitation has already been completed');
    const profile = await pool.query(
      `SELECT id, login_id, email, name, role, status, department_id,
              batch, section, current_semester, must_change_password
         FROM public.users WHERE id=$1`,
      [req.user.id]
    );
    res.json({ ok: true, user: profile.rows[0] });
  }
);

// Change the temporary password.
router.post(
  '/change-password',
  (req, res, next) =>
    requireAuth(req, res, next, {
      allowPasswordChange: true
    }),
  async (req, res) => {
    const newPassword =
      typeof req.body?.new_password === 'string'
        ? req.body.new_password
        : '';

    if (newPassword.length < 8) {
      throw new ApiError(
        400,
        'Password must contain at least 8 characters'
      );
    }

    const { url, anonKey } = getSupabaseConfig();

    const token = req.headers.authorization?.split(' ')[1];

    if (!token) {
      throw new ApiError(
        401,
        'Authentication token is required'
      );
    }

    let response;

    try {
      response = await fetch(
        `${url}/auth/v1/user`,
        {
          method: 'PUT',
          headers: {
            apikey: anonKey,
            Authorization: `Bearer ${token}`,
            'Content-Type': 'application/json'
          },
          body: JSON.stringify({
            password: newPassword
          })
        }
      );
    } catch (error) {
      console.error(
        'Password update connection failed:',
        error.message
      );

      throw new ApiError(
        503,
        'Authentication service unavailable'
      );
    }

    const data = await response.json().catch(() => ({}));

    if (!response.ok) {
      console.error('SUPABASE PASSWORD UPDATE ERROR:', {
        status: response.status,
        error: data.error,
        error_code: data.error_code,
        message: data.msg || data.message
      });

      if (response.status >= 500) {
        throw new ApiError(
          503,
          'Authentication service unavailable'
        );
      }

      throw new ApiError(
        400,
        data.msg ||
          data.message ||
          'Could not change password'
      );
    }

    // Unlock normal application access only after Supabase
    // confirms that the password update was successful.
    await pool.query(
      `UPDATE public.users
          SET must_change_password = false
        WHERE id = $1`,
      [req.user.id]
    );

    res.json({
      ok: true,
      message: 'Password changed successfully'
    });
  }
);


/**
 * Request password recovery using either a university Login ID or email.
 * Always return the same public response so account existence is not disclosed.
 */
router.post('/forgot-password', async (req, res) => {
  const identifier =
    typeof req.body?.identifier === 'string'
      ? req.body.identifier.trim()
      : '';

  if (!identifier || identifier.length > 254) {
    throw new ApiError(400, 'Login ID or Email is required');
  }

  const { rows } = await pool.query(
    `SELECT email
       FROM public.users
      WHERE status='active' AND deleted_at IS NULL AND email IS NOT NULL
        AND (lower(trim(login_id)) = lower(trim($1))
         OR lower(trim(email)) = lower(trim($1)))
      ORDER BY CASE
        WHEN lower(trim(login_id)) = lower(trim($1)) THEN 0
        ELSE 1
      END
      LIMIT 1`,
    [identifier]
  );

  // Do not reveal whether an account exists or is active.
  if (rows[0]) {
    const { url, anonKey } = getSupabaseConfig();
    let response;
    try {
      response = await fetch(`${url}/auth/v1/recover`, {
        method: 'POST',
        headers: {
          apikey: anonKey,
          'Content-Type': 'application/json'
        },
        body: JSON.stringify({ email: rows[0].email })
      });
    } catch (error) {
      console.error('Password recovery connection failed:', error.message);
      throw new ApiError(503, 'Authentication service unavailable');
    }

    if (!response.ok && response.status >= 500) {
      throw new ApiError(503, 'Authentication service unavailable');
    }
    // A non-5xx response is intentionally not exposed to the caller.
  }

  res.json({
    ok: true,
    message: 'If the account is registered, a password recovery email will be sent.'
  });
});

module.exports = router;
