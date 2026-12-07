const test = require('node:test');
const assert = require('node:assert/strict');
const { columnsFor, parseMark, createTemplate, parseWorkbook, THEORY_MAX, SESSIONAL_MAX } = require('../src/excelMarks');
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

test('Sessional template contains only the assigned component, including either elective', () => {
  assert.deepEqual(columnsFor('sessional', { component_key: 'lab_final' }), ['lab_final']);
  assert.deepEqual(columnsFor('sessional', { component_key: 'assignment' }), ['assignment']);
  assert.deepEqual(columnsFor('sessional', { component_key: 'lab_report' }), ['lab_report']);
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

test('Generated Sessional template can be parsed into roster-linked draft entries', async () => {
  const sheet = {
    id: 'sheet-1',
    course_type: 'sessional',
    course_code: 'ICT 3202',
    course_title: 'Software Engineering Sessional',
    batch: '2022-23'
  };
  const roster = [
    { id: 'student-uuid-1', login_id: 'B22010001', name: 'Student One' },
    { id: 'student-uuid-2', login_id: 'B22010002', name: 'Student Two' }
  ];
  const assignment = { component_key: 'lab_final' };
  const { workbook } = await createTemplate({ sheet, roster, assignment });
  const ws = workbook.getWorksheet('Marks Upload');
  ws.getRow(6).getCell(3).value = 110;
  ws.getRow(7).getCell(3).value = 105.5;
  const buffer = Buffer.from(await workbook.xlsx.writeBuffer());
  const parsed = await parseWorkbook(buffer, { sheet, roster, assignment });
  assert.deepEqual(parsed.entries, [
    { student_id: 'student-uuid-1', mark: 110 },
    { student_id: 'student-uuid-2', mark: 105.5 }
  ]);
  assert.equal(parsed.count, 2);
});
