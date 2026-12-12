require('dotenv').config();
const { Pool, types } = require('pg');
types.setTypeParser(1700, (v) => parseFloat(v)); // numeric -> number
types.setTypeParser(20, (v) => parseInt(v, 10));  // bigint -> number

const pool = new Pool({
  connectionString: process.env.DATABASE_URL,
  ssl: process.env.DB_SSL === 'true' ? { rejectUnauthorized: false } : false,
  max: 10
});

// Supabase SQL helpers such as auth.uid() read JWT claims from PostgreSQL
// session settings. Our API verifies the Supabase token first, then sets the
// verified user's identity locally for this transaction only.
async function setAuthContext(client, userId) {
  if (!userId) throw new TypeError('A verified user ID is required for an authenticated transaction');
  const claims = JSON.stringify({ sub: userId, role: 'authenticated' });
  await client.query(
    `select
       set_config('request.jwt.claim.sub', $1, true),
       set_config('request.jwt.claims', $2, true)`,
    [userId, claims]
  );
}

async function withTx(fn, userId = null) {
  const c = await pool.connect();
  try {
    await c.query('begin');
    if (userId) await setAuthContext(c, userId);
    const out = await fn(c);
    await c.query('commit');
    return out;
  } catch (e) {
    await c.query('rollback').catch(() => {});
    throw e;
  } finally {
    c.release();
  }
}

module.exports = { pool, withTx, setAuthContext };
