const test = require('node:test');
const assert = require('node:assert/strict');
const { publishSheet } = require('../src/publish');
const { ApiError } = require('../src/errors');

test('theory sheet cannot publish until CT, Part A, and Part B are all submitted', async (t) => {
  const cases = [
    { teacher_status: 'draft', part_a_status: 'submitted', part_b_status: 'submitted' },
    { teacher_status: 'submitted', part_a_status: 'draft', part_b_status: 'submitted' },
    { teacher_status: 'submitted', part_a_status: 'submitted', part_b_status: 'draft' },
    { teacher_status: 'submitted', part_a_status: 'submitted', part_b_status: 'submitted', status: 'draft' },
  ];

  for (const [index, sheet] of cases.entries()) {
    await t.test(`case ${index + 1}: rejects incomplete or not-yet-submitted sheet`, async () => {
      let queried = false;
      const client = {
        query: async () => {
          queried = true;
          throw new Error('publish gate should reject before database writes');
        },
      };
      await assert.rejects(
        publishSheet(client, { course_type: 'theory', status: 'draft', ...sheet }, 'admin-id'),
        (error) => error instanceof ApiError && error.status === 409 &&
          /Course Teacher, Part A and Part B/.test(error.message)
      );
      assert.equal(queried, false, 'no database query/write should run before the publish gate');
    });
  }
});
