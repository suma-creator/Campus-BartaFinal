const test = require('node:test');
const assert = require('node:assert/strict');
const { columnsFor, parseMark, THEORY_MAX, SESSIONAL_MAX } = require('../src/excelMarks');
const { ApiError } = require('../src/errors');

test('Theory Course Teacher receives CT and only assigned final-part columns', () => {
  assert.deepEqual(
    columnsFor('theory', { role: 'course_teacher', final_part: 'A' }),
    ['ct1', 'ct2', 'ct3', 'ct4', 'part_a']
  );
});

test('Theory Examiner receives only the assigned final-part column', () => {
  assert.deepEqual(
    columnsFor('theory', { role: 'examiner', final_part: 'B' }),
    ['part_b']
  );
});

test('Sessional template contains only the assigned component', () => {
  assert.deepEqual(
    columnsFor('sessional', { component_key: 'lab_final' }),
    ['lab_final']
  );
});

test('Attendance cannot be uploaded through an Excel template', () => {
  assert.throws(
    () => columnsFor('sessional', { component_key: 'attendance' }),
    (error) => error instanceof ApiError && error.status === 400
  );
});

test('Excel marks accept valid decimal values within the maximum', () => {
  assert.equal(parseMark(19.75, THEORY_MAX.ct1, 6, 'CT-1'), 19.75);
  assert.equal(parseMark('119.5', SESSIONAL_MAX.lab_final, 8, 'Lab Final'), 119.5);
});

test('Excel marks reject blank, negative, over-maximum and excessive precision', () => {
  for (const value of ['', -1, 21, 10.123, 'not-a-number']) {
    assert.throws(() => parseMark(value, THEORY_MAX.ct1, 6, 'CT-1'));
  }
});
