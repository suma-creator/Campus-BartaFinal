const router = require('express').Router();
const { pool } = require('../db');
const { ApiError } = require('../errors');

router.post('/', async (req, res) => {
  const token = typeof req.body?.token === 'string' ? req.body.token.trim() : '';
  const platform = typeof req.body?.platform === 'string'
    ? req.body.platform.trim().toLowerCase()
    : 'android';

  if (token.length < 20 || token.length > 4096) {
    throw new ApiError(400, 'A valid FCM registration token is required');
  }
  if (!['android', 'ios'].includes(platform)) {
    throw new ApiError(400, 'Unsupported device platform');
  }

  await pool.query(
    `insert into public.push_device_tokens(user_id, token, platform)
     values($1, $2, $3)
     on conflict(token) do update
       set user_id=excluded.user_id,
           platform=excluded.platform,
           updated_at=now()`,
    [req.user.id, token, platform]
  );

  res.status(201).json({ ok: true });
});

router.delete('/', async (req, res) => {
  const token = typeof req.body?.token === 'string' ? req.body.token.trim() : '';
  if (!token) throw new ApiError(400, 'FCM registration token is required');

  await pool.query(
    'delete from public.push_device_tokens where user_id=$1 and token=$2',
    [req.user.id, token]
  );
  res.json({ ok: true });
});

module.exports = router;
