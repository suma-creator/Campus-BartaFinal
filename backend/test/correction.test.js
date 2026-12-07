const test = require('node:test');
const assert = require('node:assert/strict');
const { ApiError } = require('../src/errors');
const { validateCorrectionRequest, correctionSheetUpdate } = require('../src/correction');

const sheet = (overrides = {}) => ({
  id: 'sheet-123', status: 'published', course_type: 'theory',
  course_id: 'course-123', batch: '2022-23', ...overrides
});

test('correction request accepts only teacher, examiner or both', () => {
  for (const component of ['teacher', 'examiner', 'both']) {
    assert.deepEqual(validateCorrectionRequest({ component, reason: 'Correcting a verified error' }),
      { component, reason: 'Correcting a verified error' });
  }
  assert.throws(() => validateCorrectionRequest({ component: 'student', reason: 'valid reason here' }),
    (err) => err instanceof ApiError && err.status === 400);
});

test('correction reason must contain at least ten non-whitespace characters', () => {
  assert.throws(() => validateCorrectionRequest({ component: 'both', reason: '  too short  ' }),
    (err) => err instanceof ApiError && err.status === 400);
  assert.deepEqual(validateCorrectionRequest({ component: 'both', reason: '  Verified correction required  ' }),
    { component: 'both', reason: 'Verified correction required' });
});

test('only submitted or published sheets can enter correction status', () => {
  for (const status of ['draft', 'correction']) {
    assert.throws(() => correctionSheetUpdate(sheet({ status }), 'both'),
      (err) => err instanceof ApiError && err.status === 409);
  }
  assert.doesNotThrow(() => correctionSheetUpdate(sheet({ status: 'submitted' }), 'both'));
  assert.doesNotThrow(() => correctionSheetUpdate(sheet({ status: 'published' }), 'both'));
});

test('teacher-only correction reopens teacher side and preserves examiner side', () => {
  const update = correctionSheetUpdate(sheet(), 'teacher');
  assert.match(update.sql, /status='correction'/);
  assert.match(update.sql, /teacher_status='draft'/);
  assert.doesNotMatch(update.sql, /examiner_status='draft'/);
  assert.equal(update.reopensTeacher, true);
  assert.equal(update.reopensExaminer, false);
});

test('examiner-only correction reopens examiner side and preserves teacher side', () => {
  const update = correctionSheetUpdate(sheet(), 'examiner');
  assert.doesNotMatch(update.sql, /teacher_status='draft'/);
  assert.match(update.sql, /examiner_status='draft'/);
  assert.equal(update.reopensTeacher, false);
  assert.equal(update.reopensExaminer, true);
});

test('both-side correction reopens teacher and examiner submissions', () => {
  const update = correctionSheetUpdate(sheet(), 'both');
  assert.match(update.sql, /teacher_status='draft'/);
  assert.match(update.sql, /examiner_status='draft'/);
  assert.equal(update.reopensTeacher, true);
  assert.equal(update.reopensExaminer, true);
});

test('correction SQL retains the reason and author parameter slots for auditability', () => {
  const update = correctionSheetUpdate(sheet(), 'both');
  assert.match(update.sql, /correction_reason=\$2/);
  assert.match(update.sql, /correction_by=\$3/);
});
