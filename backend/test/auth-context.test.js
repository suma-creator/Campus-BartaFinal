const test = require('node:test');
const assert = require('node:assert/strict');
const { setAuthContext } = require('../src/db');

test('sets the verified Supabase user identity as transaction-local JWT claims', async () => {
  const calls = [];
  const client = {
    async query(sql, params) {
      calls.push({ sql, params });
      return { rows: [] };
    }
  };
  const userId = '3481834c-c1b6-4fe4-98cd-1a06ce79e112';

  await setAuthContext(client, userId);

  assert.equal(calls.length, 1);
  assert.match(calls[0].sql, /set_config\('request\.jwt\.claim\.sub', \$1, true\)/);
  assert.match(calls[0].sql, /set_config\('request\.jwt\.claims', \$2, true\)/);
  assert.deepEqual(calls[0].params, [
    userId,
    JSON.stringify({ sub: userId, role: 'authenticated' })
  ]);
});

test('does not create an anonymous authenticated transaction context', async () => {
  let called = false;
  const client = { async query() { called = true; } };

  await assert.rejects(() => setAuthContext(client, null), {
    name: 'TypeError',
    message: 'A verified user ID is required for an authenticated transaction'
  });
  assert.equal(called, false);
});
