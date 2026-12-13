const test = require('node:test');
const assert = require('node:assert/strict');
const { correctionStatusColumns } = require('../src/correction');

test('admin correction reopens only the selected component', () => {
  assert.deepEqual(correctionStatusColumns('teacher'), ['teacher_status']);
  assert.deepEqual(correctionStatusColumns('part_a'), ['part_a_status']);
  assert.deepEqual(correctionStatusColumns('part_b'), ['part_b_status']);
  assert.deepEqual(correctionStatusColumns('both'), ['part_a_status', 'part_b_status']);
  assert.deepEqual(correctionStatusColumns('all'), ['teacher_status', 'part_a_status', 'part_b_status']);
});

test('invalid correction component is rejected by the mapping helper', () => {
  assert.equal(correctionStatusColumns('examiner'), null);
  assert.equal(correctionStatusColumns(undefined), null);
});
