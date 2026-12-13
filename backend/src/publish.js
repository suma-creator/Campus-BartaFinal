const { ApiError } = require('./errors');
const { computeResult, computeSessionalResult, attendanceResult } = require('./calc');
const { audit } = require('./audit');
const S = require('./sheets');

/** Calculates every student's result for a sheet (nothing is written). */
async function computeSheetResults(c, sheet) {
  if (sheet.course_type === 'sessional') return computeSessionalSheetResults(c, sheet);
  const scales = await S.loadScales(c);
  const roster = await S.loadRoster(c, sheet);
  const att = await S.attendanceCounts(c, sheet.id);
  const marks = new Map((await c.query('select * from marks where sheet_id=$1', [sheet.id])).rows.map((r) => [r.student_id, r]));
  const results = [], issues = [];
  for (const s of roster) {
    const m = marks.get(s.id);
    const a = att.get(s.id) || { held: 0, present: 0 };
    try {
      if (!m) throw new RangeError('No marks entered');
      if (a.held === 0) throw new RangeError('No attendance records');
      results.push({ student: s, ...computeResult(
        { ct: [m.ct1, m.ct2, m.ct3, m.ct4], present: a.present, held: a.held, partA: m.part_a, partB: m.part_b }, scales) });
    } catch (e) {
      if (!(e instanceof RangeError)) throw e;
      issues.push({ student_id: s.id, login_id: s.login_id, problem: e.message });
    }
  }
  if (!roster.length) issues.push({ problem: 'No enrolled students' });
  return { results, issues };
}

async function computeSessionalSheetResults(c, sheet) {
  const scales = await S.loadScales(c);
  const roster = await S.loadRoster(c, sheet);
  const { rows } = await c.query(
    'select student_id, component_key, mark from sessional_marks where sheet_id=$1',
    [sheet.id]
  );
  const attendance = await S.attendanceCounts(c, sheet.id);
  const byStudent = new Map();
  for (const row of rows) {
    if (!byStudent.has(row.student_id)) byStudent.set(row.student_id, {});
    byStudent.get(row.student_id)[row.component_key] = row.mark;
  }
  const results = [], issues = [];
  for (const student of roster) {
    try {
      const components = { ...(byStudent.get(student.id) || {}) };
      const att = attendance.get(student.id) || { held: 0, present: 0 };
      if (att.held === 0) throw new RangeError('No attendance records');
      const attendanceScore = attendanceResult(att.present, att.held, scales.attendanceScale);
      components.attendance = attendanceScore.marks;
      results.push({ student, ...computeSessionalResult(components, scales),
        attendanceHeld: att.held, attendancePresent: att.present, attendancePercent: attendanceScore.percent });
    } catch (error) {
      if (!(error instanceof RangeError)) throw error;
      issues.push({ student_id: student.id, login_id: student.login_id, problem: error.message });
    }
  }
  if (!roster.length) issues.push({ problem: 'No enrolled students' });
  return { results, issues };
}

/** Freezes the calculated results into `results` and marks the sheet published. */
async function publishSheet(c, sheet, adminId) {
  // Sessional courses keep their existing component-submission workflow.
  // Only theory sheets use the independent Course Teacher / Part A / Part B gate.
  const fullySubmitted = sheet.course_type === 'sessional'
    ? sheet.status === 'submitted' && sheet.teacher_status === 'submitted' && sheet.examiner_status === 'submitted'
    : sheet.status === 'submitted' && sheet.teacher_status === 'submitted' &&
      sheet.part_a_status === 'submitted' && sheet.part_b_status === 'submitted';
  if (!fullySubmitted) {
    const message = sheet.course_type === 'sessional'
      ? 'Only a fully submitted sheet can be published'
      : 'Course Teacher, Part A and Part B must all submit before publishing';
    throw new ApiError(409, message);
  }
  const { results, issues } = await computeSheetResults(c, sheet);
  if (issues.length) throw new ApiError(422, 'Sheet has incomplete data', issues.slice(0, 50));

  const before = new Map((await c.query('select student_id, total_300 from results where sheet_id=$1', [sheet.id]))
    .rows.map((r) => [r.student_id, r.total_300]));
  const changes = [];
  for (const r of results) {
    if (sheet.course_type === 'sessional') {
      await c.query(
        `insert into results (sheet_id, student_id, course_id, attendance_held, attendance_present,
           attendance_percent, attendance_marks, ct_best3, part_a, part_b, total_300, score_100,
           grade, grade_point, published_at, course_type, sessional_components)
         values ($1,$2,$3,$4,$5,$6,$7,0,0,0,$8,$9,$10,$11,now(),'sessional',$12::jsonb)
         on conflict (sheet_id, student_id) do update set
           attendance_held=excluded.attendance_held, attendance_present=excluded.attendance_present,
           attendance_percent=excluded.attendance_percent, attendance_marks=excluded.attendance_marks,
           total_300=excluded.total_300,
           score_100=excluded.score_100, grade=excluded.grade, grade_point=excluded.grade_point,
           course_type='sessional', sessional_components=excluded.sessional_components, published_at=now()`,
        [sheet.id, r.student.id, sheet.course_id, r.attendanceHeld, r.attendancePresent, r.attendancePercent,
          r.components.attendance, r.total, r.score, r.grade, r.gradePoint, JSON.stringify(r.components)]
      );
    } else {
      await c.query(
      `insert into results (sheet_id, student_id, course_id, attendance_held, attendance_present, attendance_percent,
         attendance_marks, ct_best3, part_a, part_b, total_300, score_100, grade, grade_point, published_at)
       values ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14, now())
       on conflict (sheet_id, student_id) do update set
         attendance_held=excluded.attendance_held, attendance_present=excluded.attendance_present,
         attendance_percent=excluded.attendance_percent, attendance_marks=excluded.attendance_marks,
         ct_best3=excluded.ct_best3, part_a=excluded.part_a, part_b=excluded.part_b,
         total_300=excluded.total_300, score_100=excluded.score_100, grade=excluded.grade,
         grade_point=excluded.grade_point, published_at=now()`,
      [sheet.id, r.student.id, sheet.course_id, r.attendanceHeld, r.attendancePresent, r.attendancePercent,
        r.attendanceMarks, r.ctBest3, r.partA, r.partB, r.total, r.score, r.grade, r.gradePoint]);
    }
    const old = before.get(r.student.id);
    if (old !== undefined && old !== r.total) changes.push({ student_id: r.student.id, total_300_from: old, total_300_to: r.total });
  }
  await c.query(`update result_sheets set status='published', published_at=now(), published_by=$2,
                  correction_reason=null where id=$1`, [sheet.id, adminId]);
  await audit(c, adminId, changes.length ? 'sheet.republish' : 'sheet.publish', 'result_sheet', sheet.id,
    null, { students: results.length, changed_totals: changes });
  return { published: results.length };
}

module.exports = { computeSheetResults, publishSheet };
