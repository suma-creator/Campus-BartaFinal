
const { pool } = require('./db');
const { ApiError } = require('./errors');

async function requireAuth(req, res, next, options = {}) {
  const [scheme, token] = (req.headers.authorization || '').split(' ');

  if (scheme !== 'Bearer' || !token) {
    throw new ApiError(401, 'Authentication required');
  }

  if (!process.env.SUPABASE_URL || !process.env.SUPABASE_ANON_KEY) {
    throw new ApiError(500, 'Supabase authentication is not configured');
  }

  let authUser;

  // Verify access token with Supabase Auth
  try {
    const supabaseUrl = process.env.SUPABASE_URL.replace(/\/+$/, '');

    const response = await fetch(`${supabaseUrl}/auth/v1/user`, {
      method: 'GET',
      headers: {
        apikey: process.env.SUPABASE_ANON_KEY,
        Authorization: `Bearer ${token}`
      }
    });

    if (!response.ok) {
      throw new ApiError(401, 'Invalid or expired session');
    }

    authUser = await response.json();
  } catch (error) {
    if (error instanceof ApiError) throw error;

    console.error('Supabase Auth verification failed:', error.message);
    throw new ApiError(503, 'Authentication service unavailable');
  }

  if (!authUser || !authUser.id) {
    throw new ApiError(401, 'Invalid authentication session');
  }

  // Read the application profile and permissions from our database
  const { rows } = await pool.query(
    `SELECT id, email, name, role, status, login_id, must_change_password, deleted_at, department_id, batch, section, current_semester
     FROM public.users
     WHERE auth_user_id = $1`,
    [authUser.id]
  );

  const user = rows[0];

  if (!user || user.deleted_at || (user.status !== 'active' && !(options.allowInvited && user.status === 'invited'))) {
    throw new ApiError(401, 'Account is not active or does not exist');
  }

  // Never trust role information sent by the client
  req.user = {
    id: user.id,
    email: user.email,
    name: user.name,
    role: user.role,
    status: user.status,
    loginId: user.login_id,
    mustChangePassword: user.must_change_password === true,
    department_id: user.department_id,
    batch: user.batch,
    current_semester: user.current_semester,
    section: user.section
  };

  if (req.user.mustChangePassword && !options.allowPasswordChange) {
    throw new ApiError(403, 'You must change your temporary password before using Campus Barta.');
  }
  next();
}

const requireRole = (...roles) => (req, res, next) => {
  if (!req.user || !roles.includes(req.user.role)) {
    throw new ApiError(403, 'Forbidden');
  }

  next();
};

module.exports = { requireAuth, requireRole };
