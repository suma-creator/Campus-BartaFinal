require('dotenv').config();
const fs = require('fs'), path = require('path');
const { pool, withTx } = require('../src/db');

(async () => {
  await pool.query('create table if not exists schema_migrations (name text primary key, applied_at timestamptz default now())');
  const done = new Set((await pool.query('select name from schema_migrations')).rows.map((r) => r.name));
  const dir = path.join(__dirname, '..', 'migrations');
  const requested = process.argv[2];
  const available = fs.readdirSync(dir).filter((x) => x.endsWith('.sql')).sort();
  if (requested && (!/^[0-9]{3}_[a-z0-9_]+\\.sql$/.test(requested) || !available.includes(requested))) {
    throw new Error(`Unknown migration: ${requested}`);
  }
  const migrations = requested ? [requested] : available;
  for (const f of migrations) {
    if (done.has(f)) { console.log('skip', f); continue; }
    await withTx(async (c) => {
      await c.query(fs.readFileSync(path.join(dir, f), 'utf8'));
      await c.query('insert into schema_migrations (name) values ($1)', [f]);
    });
    console.log('applied', f);
  }
  await pool.end();
})().catch((e) => { console.error(e); process.exit(1); });
