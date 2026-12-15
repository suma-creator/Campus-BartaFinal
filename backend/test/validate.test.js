const test = require('node:test');
const assert = require('node:assert/strict');
const { parseMark, parseEntries, parseAttendance, parseAttendanceSession, parseCalendarEvent, parseCrAnnouncement } = require('../src/validate');

const id = '123e4567-e89b-42d3-a456-426614174000';
test('marks validation rejects blank, text, negative, above max, too many decimals', () => {
  assert.equal(parseMark('12.5', 20, 'ct1'), 12.5);
  for (const bad of ['', '  ', 'abc', '1e3', '0x10', -1, 21, 12.345, null, undefined, true, NaN])
    assert.throws(() => parseMark(bad, 20, 'ct1'), (e) => e.status === 400, String(bad));
});
test('dynamic final-part permissions: either assigned part is accepted, the opposite is rejected', () => {
  const teacherA = ['ct1', 'ct2', 'ct3', 'ct4', 'part_a'];
  const teacherB = ['ct1', 'ct2', 'ct3', 'ct4', 'part_b'];
  const examinerA = ['part_a'];
  const examinerB = ['part_b'];
  assert.deepEqual(parseEntries([{ student_id: id, part_a: '50' }], teacherA)[0].values, { part_a: 50 });
  assert.deepEqual(parseEntries([{ student_id: id, part_b: '50' }], teacherB)[0].values, { part_b: 50 });
  assert.deepEqual(parseEntries([{ student_id: id, part_b: '60' }], examinerB)[0].values, { part_b: 60 });
  assert.deepEqual(parseEntries([{ student_id: id, part_a: '60' }], examinerA)[0].values, { part_a: 60 });
  assert.throws(() => parseEntries([{ student_id: id, part_b: 50 }], teacherA), (e) => e.status === 403);
  assert.throws(() => parseEntries([{ student_id: id, part_a: 50 }], examinerB), (e) => e.status === 403);
  assert.throws(() => parseEntries([{ student_id: id, bogus: 1 }], teacherA), (e) => e.status === 400);
  assert.throws(() => parseEntries([{ student_id: id, part_a: 106 }], teacherA), (e) => e.status === 400);
});
test('attendance body validation', () => {
  const ok = { class_date: '2026-08-01', records: [{ student_id: id, present: true }] };
  assert.equal(parseAttendance(ok).classNo, 1);
  assert.throws(() => parseAttendance({ ...ok, class_date: '2026-02-30' }), (e) => e.status === 400);
  assert.throws(() => parseAttendance({ ...ok, class_date: '2999-01-01' }), (e) => e.status === 400);
  assert.throws(() => parseAttendance({ ...ok, records: [{ student_id: id, present: 'yes' }] }), (e) => e.status === 400);
});

test('attendance session query validation', () => {
  assert.deepEqual(parseAttendanceSession('2026-08-01', '2'), {
    classDate: '2026-08-01', classNo: 2
  });
  assert.throws(() => parseAttendanceSession('2026-02-30', '1'), (e) => e.status === 400);
  assert.throws(() => parseAttendanceSession('2026-08-01', '5'), (e) => e.status === 400);
});

test('academic calendar validates event dates, types and title', () => {
  const event = parseCalendarEvent({
    title: 'Semester Final Examination', event_type: 'exam',
    starts_on: '2027-01-10', ends_on: '2027-01-18',
    all_day: true, is_published: true
  });
  assert.equal(event.title, 'Semester Final Examination');
  assert.equal(event.eventType, 'exam');
  assert.throws(() => parseCalendarEvent({ title: 'x', starts_on: '2027-02-30', ends_on: '2027-03-01' }), (e) => e.status === 400);
  assert.throws(() => parseCalendarEvent({ title: 'Test', event_type: 'unknown', starts_on: '2027-01-01', ends_on: '2027-01-01' }), (e) => e.status === 400);
  assert.throws(() => parseCalendarEvent({ title: 'Test', starts_on: '2027-01-02', ends_on: '2027-01-01' }), (e) => e.status === 400);
});

test('CR announcement validation requires a title and body and enforces limits', () => {
  const result = parseCrAnnouncement({ title: 'Class meeting', body: 'Meeting will be held tomorrow.' });
  assert.equal(result.title, 'Class meeting');
  assert.equal(result.body, 'Meeting will be held tomorrow.');
  assert.throws(() => parseCrAnnouncement({ title: 'ab', body: 'Details' }), (e) => e.status === 400);
  assert.throws(() => parseCrAnnouncement({ title: 'Valid title', body: '   ' }), (e) => e.status === 400);
  assert.equal(parseCrAnnouncement({ title: '  A title  ', body: '  Body  ' }).body, 'Body');
});


test('academic calendar date filters reject impossible dates', () => {
  const { parseCalendarQueryDate } = require('../src/validate');
  assert.equal(parseCalendarQueryDate('2027-02-28', 'from'), '2027-02-28');
  assert.throws(() => parseCalendarQueryDate('2027-02-30', 'from'), (e) => e.status === 400);
  assert.throws(() => parseCalendarQueryDate('2027-13-01', 'to'), (e) => e.status === 400);
  assert.throws(() => parseCalendarQueryDate('not-a-date', 'from'), (e) => e.status === 400);
});


test('routine validation checks time ranges, teacher IDs and effective dates', () => {
  const { validateRoutineEntry } = require('../src/routes/routine');
  const valid = {
    batch: '2Y1S', course_code: 'ICT 2101', day_of_week: 1,
    starts_at: '09:25', ends_at: '10:40',
    effective_from: '2026-12-01', effective_until: '2027-01-31'
  };
  const parsed = validateRoutineEntry(valid);
  assert.equal(parsed.batch, '2Y1S');
  assert.equal(parsed.effectiveFrom, '2026-12-01');
  assert.equal(parsed.effectiveUntil, '2027-01-31');
  assert.throws(() => validateRoutineEntry({ ...valid, effective_from: '2027-02-30' }), (e) => e.status === 400);
  assert.throws(() => validateRoutineEntry({ ...valid, effective_until: '2026-11-30' }), (e) => e.status === 400);
  assert.throws(() => validateRoutineEntry({ ...valid, teacher_id: 'not-a-uuid' }), (e) => e.status === 400);
  assert.throws(() => validateRoutineEntry({ ...valid, starts_at: '10:40', ends_at: '09:25' }), (e) => e.status === 400);
});
