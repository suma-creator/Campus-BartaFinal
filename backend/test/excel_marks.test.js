const test = require('node:test');
const assert = require('node:assert/strict');
const { columnsFor, parseMark, createTemplate, parseWorkbook, THEORY_MAX, SESSIONAL_MAX } = require('../src/excelMarks');
const { ApiError } = require('../src/errors');

test('Theory Course Teacher receives CT columns plus the assigned Final Part A', () => {
  assert.deepEqual(
    columnsFor('theory', { role: 'course_teacher', final_part: 'A' }),
    ['ct1', 'ct2', 'ct3', 'ct4', 'part_a']
  );
});

test('Theory Course Teacher receives CT columns plus the assigned Final Part B', () => {
  assert.deepEqual(
    columnsFor('theory', { role: 'course_teacher', final_part: 'B' }),
    ['ct1', 'ct2', 'ct3', 'ct4', 'part_b']
  );
});

test('Independent final-part teacher receives only their assigned final-part column', () => {
  assert.deepEqual(
    columnsFor('theory', { role: 'final_part_teacher', final_part: 'A' }),
    ['part_a']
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


test('Generated Course Teacher template includes CT-1..CT-4 and assigned Part A and parses all marks', async () => {
  const sheet = { id: 'sheet-ct-a', course_type: 'theory', course_code: 'ICT 3201',
    course_title: 'Theory Course', batch: '2022-23' };
  const roster = [{ id: 'student-a', login_id: 'B22010001', name: 'Student One' }];
  const assignment = { role: 'course_teacher', final_part: 'A' };
  const { workbook, keys } = await createTemplate({ sheet, roster, assignment });
  assert.deepEqual(keys, ['ct1', 'ct2', 'ct3', 'ct4', 'part_a']);
  const ws = workbook.getWorksheet('Marks Upload');
  [15, 16, 17, 18, 90].forEach((mark, i) => { ws.getRow(6).getCell(i + 3).value = mark; });
  const parsed = await parseWorkbook(Buffer.from(await workbook.xlsx.writeBuffer()), { sheet, roster, assignment });
  assert.deepEqual(parsed.entries, [{ student_id: 'student-a',
    values: { ct1: 15, ct2: 16, ct3: 17, ct4: 18, part_a: 90 } }]);
});

test('Generated Course Teacher template includes CT-1..CT-4 and assigned Part B and parses all marks', async () => {
  const sheet = { id: 'sheet-ct-b', course_type: 'theory', course_code: 'ICT 3201',
    course_title: 'Theory Course', batch: '2022-23' };
  const roster = [{ id: 'student-b', login_id: 'B22010002', name: 'Student Two' }];
  const assignment = { role: 'course_teacher', final_part: 'B' };
  const { workbook, keys } = await createTemplate({ sheet, roster, assignment });
  assert.deepEqual(keys, ['ct1', 'ct2', 'ct3', 'ct4', 'part_b']);
  const ws = workbook.getWorksheet('Marks Upload');
  [12, 13, 14, 15, 88].forEach((mark, i) => { ws.getRow(6).getCell(i + 3).value = mark; });
  const parsed = await parseWorkbook(Buffer.from(await workbook.xlsx.writeBuffer()), { sheet, roster, assignment });
  assert.deepEqual(parsed.entries, [{ student_id: 'student-b',
    values: { ct1: 12, ct2: 13, ct3: 14, ct4: 15, part_b: 88 } }]);
});

test('Examiner template remains restricted to only the assigned final part', async () => {
  const sheet = { id: 'sheet-exam-b', course_type: 'theory', course_code: 'ICT 3201',
    course_title: 'Theory Course', batch: '2022-23' };
  const roster = [{ id: 'student-c', login_id: 'B22010003', name: 'Student Three' }];
  const assignment = { role: 'examiner', final_part: 'B' };
  const { workbook, keys } = await createTemplate({ sheet, roster, assignment });
  assert.deepEqual(keys, ['part_b']);
  const ws = workbook.getWorksheet('Marks Upload');
  ws.getRow(6).getCell(3).value = 77;
  const parsed = await parseWorkbook(Buffer.from(await workbook.xlsx.writeBuffer()), { sheet, roster, assignment });
  assert.deepEqual(parsed.entries, [{ student_id: 'student-c', values: { part_b: 77 } }]);
});

test('Excel parser ignores formatted empty rows added by spreadsheet apps', async () => {
  const sheet = { id: 'sheet-android', course_type: 'theory', course_code: 'ICT 3201',
    course_title: 'Theory Course', batch: '2022-23' };
  const roster = [{ id: 'student-android', login_id: 'B220102008', name: 'Student Android' }];
  const assignment = { role: 'course_teacher', final_part: 'A' };
  const { workbook } = await createTemplate({ sheet, roster, assignment });
  const ws = workbook.getWorksheet('Marks Upload');
  [15, 16, 17, 18, 90].forEach((mark, i) => { ws.getRow(6).getCell(i + 3).value = mark; });
  // Simulate Android spreadsheet apps retaining formatting far below the data.
  ws.getRow(1200).getCell(1).numFmt = '@';
  const parsed = await parseWorkbook(Buffer.from(await workbook.xlsx.writeBuffer()), { sheet, roster, assignment });
  assert.equal(parsed.count, 1);
  assert.deepEqual(parsed.entries[0].values, { ct1: 15, ct2: 16, ct3: 17, ct4: 18, part_a: 90 });
});
