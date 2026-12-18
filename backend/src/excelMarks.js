const ExcelJS = require('exceljs');
const { ApiError } = require('./errors');

const THEORY_MAX = Object.freeze({ ct1: 20, ct2: 20, ct3: 20, ct4: 20, part_a: 105, part_b: 105 });
const SESSIONAL_MAX = Object.freeze({
  assignment_lab_report: 30, lab_test: 30, presentation: 30,
  attendance: 30, lab_quiz: 30, lab_final: 120, viva: 30
});
const LABELS = Object.freeze({
  ct1: 'CT-1', ct2: 'CT-2', ct3: 'CT-3', ct4: 'CT-4',
  part_a: 'Final Part A', part_b: 'Final Part B',
  assignment_lab_report: 'Assignment / Lab Report', lab_test: 'Lab Test',
  presentation: 'Presentation', attendance: 'Attendance', lab_quiz: 'Lab Quiz',
  lab_final: 'Lab Final', viva: 'Viva'
});

function columnsFor(courseType, assignment) {
  if (courseType === 'sessional') {
    if (assignment.component_key === 'attendance') {
      throw new ApiError(400, 'Attendance is calculated from attendance records and cannot be uploaded from Excel');
    }
    return [assignment.component_key];
  }
  if (courseType !== 'theory') throw new ApiError(400, 'Unsupported course type');
  // A Course Teacher without a final-part duty still enters CT-1..CT-4.
  if (assignment.ct_only || !assignment.final_part) {
    if (assignment.role !== 'course_teacher') throw new ApiError(403, 'Only the Course Teacher can upload CT marks');
    return ['ct1', 'ct2', 'ct3', 'ct4'];
  }
  const finalField = `part_${String(assignment.final_part).toLowerCase()}`;
  if (!['part_a', 'part_b'].includes(finalField)) throw new ApiError(400, 'Invalid final-part assignment');
  // Once CT marks are submitted, the Course Teacher can upload only their remaining final part.
  return assignment.role === 'course_teacher' && !assignment.ct_locked
    ? ['ct1', 'ct2', 'ct3', 'ct4', finalField]
    : [finalField];
}

function plainCellValue(cell) {
  const value = cell.value;
  if (value === null || value === undefined) return '';
  if (typeof value === 'object') {
    if (Object.prototype.hasOwnProperty.call(value, 'formula') ||
        Object.prototype.hasOwnProperty.call(value, 'sharedFormula') ||
        Object.prototype.hasOwnProperty.call(value, 'hyperlink') ||
        Object.prototype.hasOwnProperty.call(value, 'richText')) {
      throw new ApiError(400, 'Formulas, links and rich-text cells are not allowed in marks files');
    }
    if (Object.prototype.hasOwnProperty.call(value, 'text')) return String(value.text).trim();
    throw new ApiError(400, 'Unsupported cell value in marks file');
  }
  return typeof value === 'string' ? value.trim() : value;
}

function parseMark(value, max, rowNumber, label) {
  if (value === '' || value === null || value === undefined) {
    throw new ApiError(400, `Row ${rowNumber}: ${label} is missing`);
  }
  if (typeof value !== 'number' && (typeof value !== 'string' || value.trim() === '')) {
    throw new ApiError(400, `Row ${rowNumber}: ${label} must be a number`);
  }
  const number = Number(value);
  if (!Number.isFinite(number) || number < 0 || number > max ||
      Math.round(number * 100) !== number * 100) {
    throw new ApiError(400, `Row ${rowNumber}: ${label} must be between 0 and ${max}, with at most 2 decimal places`);
  }
  return number;
}

async function createTemplate({ sheet, roster, assignment }) {
  const keys = columnsFor(sheet.course_type, assignment);
  const workbook = new ExcelJS.Workbook();
  workbook.creator = 'Campus Barta';
  workbook.subject = 'Teacher marks upload template';
  workbook.created = new Date();
  const ws = workbook.addWorksheet('Marks Upload');
  ws.getCell('A1').value = 'CAMPUS BARTA — MARKS UPLOAD';
  ws.getCell('A2').value = `Course: ${sheet.course_code} — ${sheet.course_title} | Batch: ${sheet.batch}`;
  ws.getCell('A3').value = 'Do not change Student ID or headers. Enter marks only in the assigned columns. Attendance is not uploaded here.';
  const headers = ['Student ID', 'Student Name', ...keys.map((key) => LABELS[key] || key)];
  const headerRow = ws.getRow(5);
  headerRow.values = headers;
  headerRow.font = { bold: true, color: { argb: 'FFFFFFFF' } };
  headerRow.fill = { type: 'pattern', pattern: 'solid', fgColor: { argb: 'FF231F20' } };
  headerRow.alignment = { vertical: 'middle', horizontal: 'center' };
  headerRow.height = 24;
  ws.columns = [
    { key: 'login_id', width: 22 },
    { key: 'name', width: 30 },
    ...keys.map((key) => ({ key, width: 20 }))
  ];
  for (const student of roster) {
    const row = ws.addRow([String(student.login_id), student.name, ...keys.map(() => null)]);
    row.getCell(1).numFmt = '@';
    row.getCell(1).protection = { locked: true };
    row.getCell(2).protection = { locked: true };
    for (let i = 3; i <= keys.length + 2; i++) {
      const key = keys[i - 3];
      row.getCell(i).protection = { locked: false };
      row.getCell(i).dataValidation = {
        type: 'decimal', operator: 'between', formulae: [0, sheet.course_type === 'sessional' ? SESSIONAL_MAX[key] : THEORY_MAX[key]],
        allowBlank: false, showErrorMessage: true, errorTitle: 'Invalid mark',
        error: `Enter a number from 0 to ${sheet.course_type === 'sessional' ? SESSIONAL_MAX[key] : THEORY_MAX[key]}.`
      };
      row.getCell(i).numFmt = '0.##';
    }
  }
  ws.views = [{ state: 'frozen', ySplit: 5 }];
  ws.autoFilter = { from: { row: 5, column: 1 }, to: { row: 5, column: headers.length } };
  await ws.protect('CampusBartaTemplate', { selectLockedCells: true, selectUnlockedCells: true, formatCells: false, insertRows: false, deleteRows: false });
  return { workbook, keys };
}

async function parseWorkbook(buffer, { sheet, roster, assignment }) {
  const keys = columnsFor(sheet.course_type, assignment);
  const workbook = new ExcelJS.Workbook();
  try {
    await workbook.xlsx.load(buffer, { ignoreNodes: ['extLst'] });
  } catch (_) {
    throw new ApiError(400, 'Could not read this Excel file. Download a fresh Campus Barta template and try again.');
  }
  if (workbook.worksheets.length !== 1) throw new ApiError(400, 'The upload must contain exactly one worksheet');
  const ws = workbook.worksheets[0];
  // Some Android spreadsheet apps preserve formatting far below the actual
  // student list, inflating ExcelJS rowCount. Count rows that contain values
  // instead of trusting the worksheet's formatted dimension.
  const dataRowNumbers = [];
  ws.eachRow({ includeEmpty: false }, (row, rowNumber) => {
    if (rowNumber >= 6) dataRowNumbers.push(rowNumber);
  });
  if (dataRowNumbers.length < 1 || dataRowNumbers.length > 500) {
    throw new ApiError(400, 'The worksheet must contain 1 to 500 student rows');
  }
  const expected = ['Student ID', 'Student Name', ...keys.map((key) => LABELS[key] || key)];
  const header = ws.getRow(5);
  const actual = expected.map((_, i) => plainCellValue(header.getCell(i + 1)));
  if (actual.length !== expected.length || actual.some((value, i) => value !== expected[i]) ||
      header.cellCount !== expected.length) {
    throw new ApiError(400, 'Excel headers do not match your assigned marks template. Download a fresh template.');
  }
  const byLogin = new Map(roster.map((student) => [String(student.login_id).trim().toLowerCase(), student]));
  const seen = new Set();
  const entries = [];
  const errors = [];
  for (const rowNo of dataRowNumbers) {
    const row = ws.getRow(rowNo);
    const loginId = plainCellValue(row.getCell(1));
    const name = plainCellValue(row.getCell(2));
    if (loginId === '' && name === '' && keys.every((_, i) => plainCellValue(row.getCell(i + 3)) === '')) continue;
    if (typeof loginId !== 'string' && typeof loginId !== 'number') {
      errors.push(`Row ${rowNo}: Student ID is missing`); continue;
    }
    const normalized = String(loginId).trim().toLowerCase();
    if (seen.has(normalized)) { errors.push(`Row ${rowNo}: duplicate Student ID ${loginId}`); continue; }
    seen.add(normalized);
    const student = byLogin.get(normalized);
    if (!student) { errors.push(`Row ${rowNo}: Student ID ${loginId} is not in this course roster`); continue; }
    if (String(name).trim() !== String(student.name).trim()) {
      errors.push(`Row ${rowNo}: Student Name does not match Student ID ${loginId}`);
      continue;
    }
    const values = {};
    let valid = true;
    for (let i = 0; i < keys.length; i++) {
      const key = keys[i];
      try {
        const max = sheet.course_type === 'sessional' ? SESSIONAL_MAX[key] : THEORY_MAX[key];
        values[key] = parseMark(plainCellValue(row.getCell(i + 3)), max, rowNo, LABELS[key]);
      } catch (error) {
        if (error instanceof ApiError) errors.push(error.message);
        else errors.push(`Row ${rowNo}: Invalid ${LABELS[key]} value`);
        valid = false;
      }
    }
    if (valid) entries.push(sheet.course_type === 'sessional'
      ? { student_id: student.id, mark: values[keys[0]] }
      : { student_id: student.id, values });
  }
  if (errors.length) throw new ApiError(422, 'Excel validation failed. No marks were saved.', errors.slice(0, 100));
  if (entries.length !== roster.length) {
    throw new ApiError(422, `Excel must contain every enrolled student exactly once. Expected ${roster.length}, found ${entries.length}.`);
  }
  return { entries, keys, count: entries.length };
}

module.exports = { createTemplate, parseWorkbook, columnsFor, parseMark, THEORY_MAX, SESSIONAL_MAX, LABELS };
