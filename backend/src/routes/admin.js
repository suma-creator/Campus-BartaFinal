const crypto = require('node:crypto');
const { createAccount, deleteSupabaseUser } = require('../services/accountService');
// Administrator / Controller of Examination. Mounted at /api/admin for role = admin.
// There is deliberately NO route that lets an admin edit marks: they review, publish,
// or authorise a correction (which reopens the sheet for the teacher/examiner).
const router = require('express').Router();
const { pool, withTx } = require('../db');
const { ApiError } = require('../errors');
const { audit } = require('../audit');
const { computeSheetResults, publishSheet } = require('../publish');
const { correctionStatusColumns } = require('../correction');
const S = require('../sheets');


// Admin assigns the Course Teacher's final part; the Examiner receives the opposite part.
router.get('/assignments', async (req, res) => {
  const { rows } = await pool.query(
    `select ct.course_id, ct.batch, c.code, c.title,
            ct.teacher_id as course_teacher_id, uct.name as course_teacher_name,
            ct.final_part as course_teacher_final_part,
            ex.teacher_id as examiner_id, uex.name as examiner_name,
            case when ct.final_part='A' then 'B' else 'A' end as examiner_final_part
       from course_assignments ct
       join courses c on c.id=ct.course_id
       left join course_assignments ex on ex.course_id=ct.course_id and ex.batch=ct.batch and ex.role='examiner'
       left join users uct on uct.id=ct.teacher_id
       left join users uex on uex.id=ex.teacher_id
      where ct.role='course_teacher'
      order by c.code, ct.batch`);
  res.json({ assignments: rows });
});

router.post('/assignments', async (req, res) => {
  const { course_id, batch, course_teacher_id, course_teacher_final_part, examiner_id } = req.body || {};
  const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
  if (![course_id, course_teacher_id, examiner_id].every((v) => typeof v === 'string' && uuid.test(v))) {
    throw new ApiError(400, 'course_id, course_teacher_id and examiner_id must be valid UUIDs');
  }
  if (typeof batch !== 'string' || !batch.trim() || batch.trim().length > 30) throw new ApiError(400, 'A valid batch is required');
  if (!['A', 'B'].includes(course_teacher_final_part)) throw new ApiError(400, 'course_teacher_final_part must be A or B');
  if (course_teacher_id === examiner_id) throw new ApiError(400, 'Course Teacher and Examiner must be two different teachers');

  const result = await withTx(async (c) => {
    const course = await c.query("select c.id, c.department_id from courses c where c.id=$1", [course_id]);
    if (!course.rows[0]) throw new ApiError(404, 'Course not found');
    const teachers = await c.query("select id from users where id = any($1::uuid[]) and role='teacher' and status='active' and department_id=$2", [[course_teacher_id, examiner_id], course.rows[0]?.department_id]);
    if (teachers.rows.length !== 2) throw new ApiError(400, 'Both assigned users must be active teachers');

    const existing = await c.query('select id, status, teacher_status, examiner_status from result_sheets where course_id=$1 and batch=$2 for update', [course_id, batch.trim()]);
    if (existing.rows[0]) {
      const sheet = existing.rows[0];
      const activity = await c.query(
        `select exists(select 1 from marks where sheet_id=$1) as has_marks,
                exists(select 1 from attendance_records where sheet_id=$1) as has_attendance`, [sheet.id]);
      if (sheet.status !== 'draft' || sheet.teacher_status !== 'draft' || sheet.examiner_status !== 'draft' ||
          activity.rows[0].has_marks || activity.rows[0].has_attendance) {
        throw new ApiError(409, 'এই কোর্সের ফলাফলে কাজ শুরু হয়েছে; assignment এখন পরিবর্তন করা যাবে না');
      }
    }

    await c.query('delete from course_assignments where course_id=$1 and batch=$2', [course_id, batch.trim()]);
    const examinerPart = course_teacher_final_part === 'A' ? 'B' : 'A';

    await c.query(
      `insert into course_assignments
        (course_id, batch, teacher_id, role, final_part)
       values
        ($1, $2, $3, 'course_teacher', $4),
        ($1, $2, $5, 'examiner', $6)`,
      [course_id, batch.trim(), course_teacher_id, course_teacher_final_part, examiner_id, examinerPart]);
    await c.query(
      `insert into result_sheets (course_id, batch) values ($1,$2)
       on conflict (course_id, batch) do nothing`, [course_id, batch.trim()]);
    await audit(c, req.user.id, 'course.assignment.update', 'course_assignment', `${course_id}:${batch.trim()}`,
      null, { course_teacher_id, course_teacher_final_part, examiner_id, examiner_final_part: examinerPart });
    return { course_id, batch: batch.trim(), course_teacher_id, course_teacher_final_part,
      examiner_id, examiner_final_part: examinerPart };
  });
  res.json({ ok: true, assignment: result });
});


/**
 * Independent theory final-part assignment.
 * Course Teacher remains responsible for CT marks/attendance; Part A and B
 * ownership is stored separately and can point to the same teacher.
 */
// Distinct academic batches used by active students or existing result sheets.
router.get('/batches', async (req, res) => {
  const { rows } = await pool.query(
    `select batch
       from (
         select batch from users
          where role='student' and status='active' and deleted_at is null
            and batch is not null and btrim(batch) <> ''
         union
         select batch from result_sheets
          where batch is not null and btrim(batch) <> ''
       ) available_batches
      order by batch desc`
  );
  res.json({ batches: rows.map((row) => row.batch) });
});

router.get('/final-part-assignments', async (req, res) => {
  const { rows } = await pool.query(
    `select s.course_id, s.batch, c.code, c.title,
            ct.teacher_id as course_teacher_id, ct_user.name as course_teacher_name,
            ex.teacher_id as examiner_id, ex_user.name as examiner_name,
            coalesce(pa.teacher_id,
              case when ct.final_part='A' then ct.teacher_id
                   when ex.final_part='A' then ex.teacher_id end) as part_a_teacher_id,
            coalesce(pa_user.name,
              case when ct.final_part='A' then ct_user.name
                   when ex.final_part='A' then ex_user.name end) as part_a_teacher_name,
            coalesce(pb.teacher_id,
              case when ct.final_part='B' then ct.teacher_id
                   when ex.final_part='B' then ex.teacher_id end) as part_b_teacher_id,
            coalesce(pb_user.name,
              case when ct.final_part='B' then ct_user.name
                   when ex.final_part='B' then ex_user.name end) as part_b_teacher_name,
            case
              when coalesce(pa.teacher_id,
                case when ct.final_part='A' then ct.teacher_id
                     when ex.final_part='A' then ex.teacher_id end)=ct.teacher_id
                then 'course_teacher'
              when coalesce(pa.teacher_id,
                case when ct.final_part='A' then ct.teacher_id
                     when ex.final_part='A' then ex.teacher_id end)=ex.teacher_id
                then 'examiner'
              else null end as part_a_assignee,
            case
              when coalesce(pb.teacher_id,
                case when ct.final_part='B' then ct.teacher_id
                     when ex.final_part='B' then ex.teacher_id end)=ct.teacher_id
                then 'course_teacher'
              when coalesce(pb.teacher_id,
                case when ct.final_part='B' then ct.teacher_id
                     when ex.final_part='B' then ex.teacher_id end)=ex.teacher_id
                then 'examiner'
              else null end as part_b_assignee
       from result_sheets s
       join courses c on c.id=s.course_id
       left join course_assignments ct
         on ct.course_id=s.course_id and ct.batch=s.batch and ct.role='course_teacher'
       left join users ct_user on ct_user.id=ct.teacher_id
       left join course_assignments ex
         on ex.course_id=s.course_id and ex.batch=s.batch and ex.role='examiner'
       left join users ex_user on ex_user.id=ex.teacher_id
       left join course_final_part_assignments pa
         on pa.course_id=s.course_id and pa.batch=s.batch and pa.part='A'
       left join users pa_user on pa_user.id=pa.teacher_id
       left join course_final_part_assignments pb
         on pb.course_id=s.course_id and pb.batch=s.batch and pb.part='B'
       left join users pb_user on pb_user.id=pb.teacher_id
      where c.course_type='theory'
      order by c.code, s.batch`
  );
  res.json({ assignments: rows });
});

router.post('/final-part-assignments', async (req, res) => {
  const { course_id, batch, course_teacher_id, examiner_id, part_a_assignee, part_b_assignee } = req.body || {};
  const ids = [course_teacher_id, examiner_id];
  if (!COURSE_UUID.test(course_id || '') || ids.some((id) => typeof id !== 'string' || !COURSE_UUID.test(id))) {
    throw new ApiError(400, 'Select a valid Course Teacher and Examiner from the teacher list');
  }
  if (course_teacher_id === examiner_id) {
    throw new ApiError(400, 'Course Teacher and Examiner must be two different teachers');
  }
  if (!['course_teacher', 'examiner'].includes(part_a_assignee) ||
      !['course_teacher', 'examiner'].includes(part_b_assignee)) {
    throw new ApiError(400, 'Choose who is responsible for Final Part A and Final Part B');
  }
  if (typeof batch !== 'string' || !batch.trim() || batch.trim().length > 30) {
    throw new ApiError(400, 'A valid batch is required');
  }

  const partATeacherId = part_a_assignee === 'course_teacher' ? course_teacher_id : examiner_id;
  const partBTeacherId = part_b_assignee === 'course_teacher' ? course_teacher_id : examiner_id;
  const saved = await withTx(async (c) => {
    const course = await c.query(
      "select id, department_id from courses where id=$1 and course_type='theory' and is_active=true",
      [course_id]
    );
    if (!course.rows[0]) throw new ApiError(404, 'Active theory course not found');
    const teachers = await c.query(
      "select id from users where id=any($1::uuid[]) and role='teacher' and status='active' and deleted_at is null and department_id=$2",
      [ids, course.rows[0].department_id]
    );
    if (teachers.rows.length !== 2) {
      throw new ApiError(400, 'Choose two active teachers from the course department');
    }

    const sheetResult = await c.query(
      'select id, status, teacher_status, examiner_status from result_sheets where course_id=$1 and batch=$2 for update',
      [course_id, batch.trim()]
    );
    const sheet = sheetResult.rows[0];
    if (sheet) {
      const activity = await c.query(
        `select exists(select 1 from marks where sheet_id=$1) as has_marks,
                exists(select 1 from attendance_records where sheet_id=$1) as has_attendance`,
        [sheet.id]
      );
      if (sheet.status !== 'draft' || sheet.teacher_status !== 'draft' ||
          sheet.examiner_status !== 'draft' || activity.rows[0].has_marks ||
          activity.rows[0].has_attendance) {
        throw new ApiError(409, 'Marks/attendance কাজ শুরু হয়েছে; আগে marks সংরক্ষিত না করে assignment পরিবর্তন করুন');
      }
    }

    // Keep the two duty roles in course_assignments; configure A/B owners independently.
    await c.query(
      'delete from course_assignments where course_id=$1 and batch=$2',
      [course_id, batch.trim()]
    );
    await c.query(
      `insert into course_assignments (course_id,batch,teacher_id,role,final_part)
       values ($1,$2,$3,'course_teacher','A'),($1,$2,$4,'examiner','B')`,
      [course_id, batch.trim(), course_teacher_id, examiner_id]
    );
    await c.query(
      'delete from course_final_part_assignments where course_id=$1 and batch=$2',
      [course_id, batch.trim()]
    );
    await c.query(
      `insert into course_final_part_assignments
         (course_id,batch,part,teacher_id,assigned_by)
       values ($1,$2,'A',$3,$5),($1,$2,'B',$4,$5)`,
      [course_id, batch.trim(), partATeacherId, partBTeacherId, req.user.id]
    );
    await c.query(
      'insert into result_sheets (course_id,batch) values ($1,$2) on conflict (course_id,batch) do nothing',
      [course_id, batch.trim()]
    );
    await audit(c, req.user.id, 'course.final_part_assignments.update',
      'course_final_part_assignment', `${course_id}:${batch.trim()}`, null,
      { course_teacher_id, examiner_id, part_a_assignee, part_b_assignee });
    return { course_id, batch: batch.trim(), course_teacher_id, examiner_id,
      part_a_assignee, part_b_assignee, part_a_teacher_id: partATeacherId, part_b_teacher_id: partBTeacherId };
  });
  res.json({ ok: true, assignment: saved });
});

router.delete('/final-part-assignments', async (req, res) => {
  const { course_id, batch } = req.body || {};
  if (!COURSE_UUID.test(course_id || '') || typeof batch !== 'string' || !batch.trim()) {
    throw new ApiError(400, 'A valid course and batch are required');
  }
  await withTx(async (c) => {
    const sheetResult = await c.query(
      'select id,status,teacher_status,examiner_status from result_sheets where course_id=$1 and batch=$2 for update',
      [course_id, batch.trim()]
    );
    const sheet = sheetResult.rows[0];
    if (sheet) {
      const activity = await c.query(
        `select exists(select 1 from marks where sheet_id=$1) as has_marks,
                exists(select 1 from attendance_records where sheet_id=$1) as has_attendance`,
        [sheet.id]
      );
      if (sheet.status !== 'draft' || sheet.teacher_status !== 'draft' ||
          sheet.examiner_status !== 'draft' || activity.rows[0].has_marks ||
          activity.rows[0].has_attendance) {
        throw new ApiError(409, 'এই কোর্সে marks/attendance শুরু হয়েছে; নিরাপত্তার জন্য assignment delete করা যাবে না');
      }
    }
    await c.query('delete from course_final_part_assignments where course_id=$1 and batch=$2',
      [course_id, batch.trim()]);
    await c.query('delete from course_assignments where course_id=$1 and batch=$2',
      [course_id, batch.trim()]);
    if (sheet) {
      await c.query('delete from result_sheets where id=$1', [sheet.id]);
    }
    await audit(c, req.user.id, 'course.final_part_assignments.delete',
      'course_assignment', `${course_id}:${batch.trim()}`, null, null);
  });
  res.json({ ok: true });
});

// Sessional courses: Admin assigns each raw-mark component to its responsible teacher.
const SESSIONAL_COMPONENTS = [
  'assignment_lab_report', 'lab_test', 'presentation',
  'attendance', 'lab_quiz', 'lab_final', 'viva'
];

router.get('/component-assignments', async (req, res) => {
  const { rows } = await pool.query(
    `select a.course_id, a.batch, c.code, c.title, a.component_key,
            a.teacher_id, u.name as teacher_name, u.login_id
       from course_component_assignments a
       join courses c on c.id = a.course_id
       join users u on u.id = a.teacher_id
      order by c.code, a.batch, a.component_key`
  );
  res.json({ assignments: rows });
});

router.post('/component-assignments', async (req, res) => {
  const { course_id, batch, assignments } = req.body || {};
  if (!COURSE_UUID.test(course_id || '')) throw new ApiError(400, 'A valid course_id is required');
  if (typeof batch !== 'string' || !batch.trim() || batch.trim().length > 30) {
    throw new ApiError(400, 'A valid batch is required');
  }
  if (!Array.isArray(assignments) || assignments.length !== SESSIONAL_COMPONENTS.length) {
    throw new ApiError(400, 'All seven sessional components must be assigned');
  }
  const keys = assignments.map((a) => a?.component_key);
  if (new Set(keys).size !== SESSIONAL_COMPONENTS.length ||
      SESSIONAL_COMPONENTS.some((key) => !keys.includes(key)) ||
      assignments.some((a) => !COURSE_UUID.test(a?.teacher_id || ''))) {
    throw new ApiError(400, 'Assign the same active Course Teacher to all seven sessional components');
  }

  const saved = await withTx(async (c) => {
    const course = await c.query(
      "select id, department_id from courses where id=$1 and course_type='sessional' and is_active=true",
      [course_id]
    );
    if (!course.rows[0]) throw new ApiError(404, 'Active sessional course not found');
    const teacherIds = [...new Set(assignments.map((a) => a.teacher_id))];
    if (teacherIds.length !== 1) throw new ApiError(400, 'A sessional course must have exactly one Course Teacher for all components');
    const teachers = await c.query(
      "select id from users where id=any($1::uuid[]) and role='teacher' and status='active' and department_id=$2",
      [teacherIds, course.rows[0].department_id]
    );
    if (teachers.rows.length !== teacherIds.length) {
      throw new ApiError(400, 'Every assigned user must be an active teacher in the course department');
    }

    const existing = await c.query(
      'select id, status from result_sheets where course_id=$1 and batch=$2 for update',
      [course_id, batch.trim()]
    );
    if (existing.rows[0]) {
      const activity = await c.query(
        `select exists(select 1 from sessional_marks where sheet_id=$1) as has_marks,
                exists(select 1 from attendance_records where sheet_id=$1) as has_attendance,
                exists(select 1 from course_component_assignments
                        where course_id=$2 and batch=$3 and submitted_at is not null) as has_submitted_component`,
        [existing.rows[0].id, course_id, batch.trim()]
      );
      if (existing.rows[0].status !== 'draft' || activity.rows[0].has_marks ||
          activity.rows[0].has_attendance || activity.rows[0].has_submitted_component) {
        throw new ApiError(409, 'এই কোর্সের নম্বর/attendance কাজ শুরু হয়েছে বা component submit হয়েছে; assignment পরিবর্তন করা যাবে না');
      }
    }

    await c.query(
      'delete from course_component_assignments where course_id=$1 and batch=$2',
      [course_id, batch.trim()]
    );
    for (const item of assignments) {
      await c.query(
        `insert into course_component_assignments
          (course_id, batch, teacher_id, component_key, created_by)
         values ($1,$2,$3,$4,$5)`,
        [course_id, batch.trim(), item.teacher_id, item.component_key, req.user.id]
      );
    }
    await c.query(
      'insert into result_sheets (course_id, batch) values ($1,$2) on conflict (course_id,batch) do nothing',
      [course_id, batch.trim()]
    );
    await audit(c, req.user.id, 'sessional.component_assignments.update',
      'course_component_assignment', `${course_id}:${batch.trim()}`, null, { assignments });
    return assignments.length;
  });
  res.json({ ok: true, assigned_components: saved });
});

router.delete('/component-assignments', async (req, res) => {
  const { course_id, batch } = req.body || {};
  if (!COURSE_UUID.test(course_id || '') || typeof batch !== 'string' || !batch.trim()) {
    throw new ApiError(400, 'A valid course and batch are required');
  }
  await withTx(async (c) => {
    const sheetResult = await c.query(
      'select id,status from result_sheets where course_id=$1 and batch=$2 for update',
      [course_id, batch.trim()]
    );
    const sheet = sheetResult.rows[0];
    if (sheet) {
      const activity = await c.query(
        `select exists(select 1 from sessional_marks where sheet_id=$1) as has_marks,
                exists(select 1 from attendance_records where sheet_id=$1) as has_attendance,
                exists(select 1 from course_component_assignments
                        where course_id=$2 and batch=$3 and submitted_at is not null) as has_submitted_component`,
        [sheet.id, course_id, batch.trim()]
      );
      if (sheet.status !== 'draft' || activity.rows[0].has_marks ||
          activity.rows[0].has_attendance || activity.rows[0].has_submitted_component) {
        throw new ApiError(409, 'এই Sessional course-এ marks/attendance শুরু হয়েছে; assignment delete করা যাবে না');
      }
    }
    await c.query('delete from course_component_assignments where course_id=$1 and batch=$2',
      [course_id, batch.trim()]);
    if (sheet) await c.query('delete from result_sheets where id=$1', [sheet.id]);
    await audit(c, req.user.id, 'sessional.component_assignments.delete',
      'course_component_assignment', `${course_id}:${batch.trim()}`, null, null);
  });
  res.json({ ok: true });
});

router.get('/sheets', async (req, res) => {
  const allowed = ['draft', 'submitted', 'published', 'correction'];
  const status = req.query.status;
  if (status !== undefined && !allowed.includes(status)) throw new ApiError(400, 'Invalid status');
  const { rows } = await pool.query(
    `select s.id, s.batch, s.status, s.teacher_status, s.examiner_status,
            s.part_a_status, s.part_b_status, s.published_at,
            c.code, c.title, c.semester_no, c.course_type
       from result_sheets s join courses c on c.id = s.course_id
      where ($1::sheet_status is null or s.status = $1::sheet_status) order by c.semester_no, c.code`, [status || null]);
  res.json({ sheets: rows });
});

// Calculated preview of every student's result. Nothing is stored or shown to students.
router.get('/sheets/:id/preview', async (req, res) => {
  const sheet = await S.getSheet(pool, req.params.id);
  if (sheet.course_type === 'sessional') {
    if (sheet.status !== 'submitted' || sheet.teacher_status !== 'submitted' || sheet.examiner_status !== 'submitted') {
      throw new ApiError(409, 'Sessional components must all submit first');
    }
  } else if (sheet.teacher_status !== 'submitted' ||
             sheet.part_a_status !== 'submitted' || sheet.part_b_status !== 'submitted') {
    throw new ApiError(409, 'Course Teacher, Part A and Part B must all submit first');
  }
  const { results, issues } = await computeSheetResults(pool, sheet);
  res.json({
    sheet: { id: sheet.id, status: sheet.status, course: `${sheet.course_code} ${sheet.course_title}`, batch: sheet.batch },
    results: results.map((r) => sheet.course_type === 'sessional'
      ? ({ login_id: r.student.login_id, name: r.student.name, components: r.components,
          total_300: r.total, score_100: r.score, grade: r.grade, grade_point: r.gradePoint })
      : ({ login_id: r.student.login_id, name: r.student.name, ct_best3: r.ctBest3,
          attendance_percent: r.attendancePercent, attendance_marks: r.attendanceMarks,
          part_a: r.partA, part_b: r.partB, total_300: r.total, score_100: r.score,
          grade: r.grade, grade_point: r.gradePoint })),
    issues
  });
});

router.post('/sheets/:id/publish', async (req, res) => {
  const out = await withTx(async (c) => {
    const sheet = await S.getSheet(c, req.params.id, { lock: true });
    return publishSheet(c, sheet, req.user.id);
  });
  res.json({ ok: true, ...out });
});

// Admin authorisation for a correction. Reopens the chosen side(s) and hides the results
// from students until the sheet is submitted again and republished.
router.post('/sheets/:id/correction', async (req, res) => {
  const { component, reason } = req.body || {};
  if (!['teacher', 'part_a', 'part_b', 'both', 'all'].includes(component)) throw new ApiError(400, 'component must be teacher, part_a, part_b, both or all');
  if (typeof reason !== 'string' || reason.trim().length < 10) throw new ApiError(400, 'A reason of at least 10 characters is required');
  await withTx(async (c) => {
    const sheet = await S.getSheet(c, req.params.id, { lock: true });
    if (!['submitted', 'published'].includes(sheet.status)) throw new ApiError(409, 'Only a submitted or published sheet can be reopened');
    const sets = [`status='correction'`, 'correction_reason=$2', 'correction_by=$3', 'correction_at=now()'];
    for (const column of correctionStatusColumns(component)) sets.push(`${column}='draft'`);
    await c.query(`update result_sheets set ${sets.join(', ')} where id=$1`, [sheet.id, reason.trim(), req.user.id]);
    if (sheet.course_type === 'sessional') {
      await c.query(
        'update course_component_assignments set submitted_at=null where course_id=$1 and batch=$2',
        [sheet.course_id, sheet.batch]
      );
    }
    await audit(c, req.user.id, 'sheet.correction_authorised', 'result_sheet', sheet.id,
      { status: sheet.status }, { component, reason: reason.trim() });
  });
  res.json({ ok: true });
});

// Read-only setup data for the Admin account-creation form.
router.get('/departments', async (req, res) => {
  const { rows } = await pool.query("select id, code, name from departments order by name, code");
  res.json({ departments: rows });
});

router.get('/users/teachers', async (req, res) => {
  const departmentId = req.query.department_id;
  if (departmentId !== undefined && !COURSE_UUID.test(departmentId)) {
    throw new ApiError(400, 'A valid department_id is required');
  }
  const { rows } = await pool.query(
    `select id, login_id, name, email
       from users
      where role='teacher' and status='active' and deleted_at is null
        and ($1::uuid is null or department_id=$1)
      order by name, login_id`,
    [departmentId || null]
  );
  res.json({ teachers: rows });
});

router.get('/users/students', async (req, res) => {
  const batch = req.query.batch;
  if (typeof batch !== 'string' || !batch.trim() || batch.trim().length > 30) {
    throw new ApiError(400, 'A valid batch query parameter is required');
  }
  const { rows } = await pool.query(
    `select id, login_id, name, email, batch
       from users
      where role='student' and status='active' and deleted_at is null and batch=$1
      order by login_id`,
    [batch.trim()]
  );
  res.json({ students: rows });
});

router.get('/courses', async (req, res) => {
  const departmentId = req.query.department_id;
  if (typeof departmentId !== 'string' || !/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(departmentId)) {
    throw new ApiError(400, 'A valid department_id is required');
  }
  const semester = req.query.semester_no == null ? null : Number(req.query.semester_no);
  if (semester !== null && (!Number.isInteger(semester) || semester < 1 || semester > 8)) {
    throw new ApiError(400, 'semester_no must be between 1 and 8');
  }
  const includeInactive = req.query.include_inactive === 'true';
  const { rows } = await pool.query(
    `select id, code, title, course_type, credit, semester_no, is_active
       from courses
      where department_id=$1 and ($2::int is null or semester_no=$2)
        and ($3::boolean or is_active=true)
      order by semester_no, code`,
    [departmentId, semester, includeInactive]
  );
  res.json({ courses: rows });
});

const COURSE_UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
function validateCourse(body) {
  const department_id = typeof body.department_id === 'string' ? body.department_id.trim() : '';
  const code = typeof body.code === 'string' ? body.code.trim().toUpperCase() : '';
  const title = typeof body.title === 'string' ? body.title.trim() : '';
  const course_type = body.course_type;
  const credit = Number(body.credit);
  const semester_no = Number(body.semester_no);
  if (!COURSE_UUID.test(department_id)) throw new ApiError(400, 'A valid department_id is required');
  if (!code || code.length > 30) throw new ApiError(400, 'Course code is required (maximum 30 characters)');
  if (!title || title.length > 200) throw new ApiError(400, 'Course title is required (maximum 200 characters)');
  if (!['theory', 'sessional'].includes(course_type)) throw new ApiError(400, 'course_type must be theory or sessional');
  if (!Number.isFinite(credit) || credit <= 0 || credit > 10) throw new ApiError(400, 'credit must be greater than 0 and at most 10');
  if (!Number.isInteger(semester_no) || semester_no < 1 || semester_no > 8) throw new ApiError(400, 'semester_no must be between 1 and 8');
  return { department_id, code, title, course_type, credit, semester_no };
}

router.post('/courses', async (req, res) => {
  const course = validateCourse(req.body || {});
  const dept = await pool.query("select id from departments where id=$1", [course.department_id]);
  if (!dept.rows[0]) throw new ApiError(400, 'Department not found');
  const created = await withTx(async (c) => {
    const { rows } = await c.query(
      `insert into courses (department_id, code, title, course_type, credit, semester_no)
       values ($1,$2,$3,$4,$5,$6)
       returning id, department_id, code, title, course_type, credit, semester_no, is_active`,
      [course.department_id, course.code, course.title, course.course_type, course.credit, course.semester_no]
    );
    await audit(c, req.user.id, 'course.create', 'course', rows[0].id, null, rows[0]);
    return rows[0];
  });
  res.status(201).json({ ok: true, course: created });
});

router.post('/courses/:id/update', async (req, res) => {
  if (!COURSE_UUID.test(req.params.id)) throw new ApiError(400, 'Invalid course ID');
  const course = validateCourse(req.body || {});
  const dept = await pool.query("select id from departments where id=$1", [course.department_id]);
  if (!dept.rows[0]) throw new ApiError(400, 'Department not found');
  const updated = await withTx(async (c) => {
    const previous = await c.query('select * from courses where id=$1 for update', [req.params.id]);
    if (!previous.rows[0]) throw new ApiError(404, 'Course not found');
    const { rows } = await c.query(
      `update courses set department_id=$2, code=$3, title=$4, course_type=$5, credit=$6, semester_no=$7
        where id=$1
        returning id, department_id, code, title, course_type, credit, semester_no, is_active`,
      [req.params.id, course.department_id, course.code, course.title, course.course_type, course.credit, course.semester_no]
    );
    await audit(c, req.user.id, 'course.update', 'course', req.params.id, previous.rows[0], rows[0]);
    return rows[0];
  });
  res.json({ ok: true, course: updated });
});

router.post('/courses/:id/deactivate', async (req, res) => {
  if (!COURSE_UUID.test(req.params.id)) throw new ApiError(400, 'Invalid course ID');
  const changed = await withTx(async (c) => {
    const previous = await c.query('select * from courses where id=$1 for update', [req.params.id]);
    if (!previous.rows[0]) throw new ApiError(404, 'Course not found');
    const { rows } = await c.query(
      'update courses set is_active=false where id=$1 returning id, code, is_active', [req.params.id]
    );
    await audit(c, req.user.id, 'course.deactivate', 'course', req.params.id, previous.rows[0], rows[0]);
    return rows[0];
  });
  res.json({ ok: true, course: changed });
});

// Account management. Login identities are permanently deleted while academic identities remain.
router.get('/users', async (req, res) => {
  const role = req.query.role;
  const includeDeleted = req.query.include_deleted === 'true';
  if (role !== undefined && !['student', 'teacher'].includes(role)) {
    throw new ApiError(400, 'role must be student or teacher');
  }
  const { rows } = await pool.query(
    `select id, login_id, name, email, role, status, batch, department_id,
            deleted_at, deleted_by, created_at,
            (deleted_at is not null and auth_user_id is null and email is null) as permanently_deleted
       from users
      where role in ('student', 'teacher')
        and ($1::user_role is null or role=$1::user_role)
        and ($2::boolean or deleted_at is null)
      order by role, name, login_id`,
    [role || null, includeDeleted]
  );
  res.json({ users: rows });
});

router.post('/users/:id/permanent-delete', async (req, res) => {
  const userId = req.params.id;
  if (!COURSE_UUID.test(userId)) throw new ApiError(400, 'Invalid user ID');

  // Disable first; retry is safe if Supabase Auth is temporarily unavailable.
  const account = await withTx(async (client) => {
    const found = await client.query(
      `select id, login_id, role, status, deleted_at, auth_user_id
         from users where id=$1 for update`,
      [userId]
    );
    const row = found.rows[0];
    if (!row || !['student', 'teacher'].includes(row.role)) {
      throw new ApiError(404, 'Student or teacher account not found');
    }
    if (!row.deleted_at) {
      await client.query(
        `update users
            set deleted_at=now(), deleted_by=$2, status='disabled',
                token_version=token_version+1
          where id=$1`,
        [userId, req.user.id]
      );
    }
    return row;
  });

  if (account.auth_user_id) {
    const removed = await deleteSupabaseUser(account.auth_user_id);
    if (!removed) {
      throw new ApiError(502, 'Login is disabled, but Supabase account deletion is pending. Retry permanent deletion.');
    }
  }

  const finalized = await withTx(async (client) => {
    const locked = await client.query(
      `select id, login_id, role, deleted_at, auth_user_id
         from users where id=$1 for update`,
      [userId]
    );
    const row = locked.rows[0];
    if (!row || !row.deleted_at) throw new ApiError(409, 'Account deletion was not initialized');

    // Preserve the stable academic identity and its foreign keys.
    await client.query('delete from public.faculty where id=$1', [userId]);
    await client.query('delete from public.teacher_profiles where user_id=$1', [userId]);
    await client.query('delete from public.push_device_tokens where user_id=$1', [userId]);

    await client.query("select set_config('app.allow_audit_redaction', 'on', true)");
    await client.query(
      `update public.audit_logs
          set old_value = case when jsonb_typeof(old_value)='object'
                               then old_value - 'email' - 'phone' - 'room' - 'education' - 'research_interests' - 'office_hours'
                               else old_value end,
              new_value = case when jsonb_typeof(new_value)='object'
                               then new_value - 'email' - 'phone' - 'room' - 'education' - 'research_interests' - 'office_hours'
                               else new_value end
        where entity_id=$1`,
      [userId]
    );

    const updated = await client.query(
      `update public.users
          set auth_user_id=null, email=null, password_hash=null, status='disabled',
              must_change_password=false, token_version=token_version+1
        where id=$1
        returning id, login_id, name, role, status, deleted_at, deleted_by`,
      [userId]
    );
    await audit(client, req.user.id, `account.${row.role}.permanent_delete`,
      'user', userId, null,
      { login_id: row.login_id, academic_identity_preserved: true, auth_identity_deleted: true });
    return updated.rows[0];
  });

  res.json({ ok: true, user: finalized, permanent: true });
});

// Account lifecycle controls. Disabled accounts are rejected by requireAuth on every API request.
router.post('/users/:id/status', async (req, res) => {
  const userId = req.params.id;
  const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
  const status = req.body?.status;
  if (!uuid.test(userId)) throw new ApiError(400, 'Invalid user ID');
  if (!['active', 'disabled'].includes(status)) {
    throw new ApiError(400, 'status must be active or disabled');
  }

  const updated = await withTx(async (client) => {
    const previous = await client.query(
      "select id, login_id, name, role, status, deleted_at from users where id=$1 for update",
      [userId]
    );
    const account = previous.rows[0];
    if (!account || !['student', 'teacher'].includes(account.role)) {
      throw new ApiError(404, 'Student or teacher account not found');
    }
    if (account.deleted_at) throw new ApiError(409, 'Permanently deleted accounts cannot change status; create a new login for the same academic identity');
    if (account.status === status) {
      return { ...account, unchanged: true };
    }
    const result = await client.query(
      'update users set status=$2, token_version=token_version+1 where id=$1 returning id, login_id, name, role, status',
      [userId, status]
    );
    await audit(
      client,
      req.user.id,
      `account.${account.role}.${status === 'disabled' ? 'disable' : 'enable'}`,
      'user',
      userId,
      account,
      result.rows[0]
    );
    return result.rows[0];
  });

  res.json({ ok: true, user: updated });
});

// Admin-assisted password reset. The temporary password is returned once and never stored in plaintext.
router.post('/users/:id/reset-password', async (req, res) => {
  const userId = req.params.id;
  const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
  if (!uuid.test(userId)) throw new ApiError(400, 'Invalid user ID');

  const { rows } = await pool.query(
    "select id, auth_user_id, role, login_id from users where id=$1 and auth_user_id is not null and status='active' and deleted_at is null and role in ('student', 'teacher')",
    [userId]
  );
  const account = rows[0];
  if (!account) throw new ApiError(404, 'Active student or teacher account not found');

  const temporaryPassword = crypto.randomBytes(18).toString('base64url');
  const supabaseUrl = process.env.SUPABASE_URL?.replace(/\/+$/, '');
  const serviceKey = process.env.SUPABASE_SERVICE_ROLE_KEY;
  if (!supabaseUrl || !serviceKey) throw new ApiError(500, 'Password service is not configured');

  // Lock normal app access before changing the Supabase password. If the
  // external update fails, the existing password can only enter password-change flow.
  await pool.query('update users set must_change_password=true where id=$1', [userId]);

  const response = await fetch(`${supabaseUrl}/auth/v1/admin/users/${encodeURIComponent(account.auth_user_id)}`, {
    method: 'PUT',
    headers: { apikey: serviceKey, Authorization: `Bearer ${serviceKey}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({ password: temporaryPassword })
  });
  if (!response.ok) {
    console.error('Supabase admin password reset failed:', response.status);
    throw new ApiError(502, 'Could not reset the account password. The account is locked to the password-change flow; retry the reset if needed.');
  }

  await withTx(async (client) => {
    await audit(client, req.user.id, `account.${account.role}.password_reset`, 'user', userId,
      null, { login_id: account.login_id });
  });

  res.json({ ok: true, role: account.role, login_id: account.login_id, temporary_password: temporaryPassword });
});

// Enroll a student in selected courses. Only an administrator can change enrollment.
router.post('/users/:id/enrollments', async (req, res) => {
  const studentId = req.params.id;
  const courseIds = req.body && req.body.course_ids;
  const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
  if (!uuid.test(studentId)) throw new ApiError(400, 'Invalid student ID');
  if (!Array.isArray(courseIds) || courseIds.some((id) => typeof id !== 'string' || !uuid.test(id)) || new Set(courseIds).size !== courseIds.length) {
    throw new ApiError(400, 'course_ids must be an array of unique course UUIDs');
  }
  const student = await pool.query("select id, department_id from users where id=$1 and role='student' and status='active' and deleted_at is null and deleted_at is null", [studentId]);
  if (!student.rows[0]) throw new ApiError(404, 'Active student not found');
  if (courseIds.length) {
    const courses = await pool.query(
      "select id from courses where id = any($1::uuid[]) and department_id=$2 and is_active=true", 
      [courseIds, student.rows[0].department_id]
    );
    if (courses.rows.length !== courseIds.length) throw new ApiError(400, 'One or more courses do not belong to the student department');
    await withTx(async (c) => {
      for (const courseId of courseIds) {
        await c.query('insert into enrollments (student_id, course_id) values ($1,$2) on conflict do nothing', [studentId, courseId]);
      }
      await audit(c, req.user.id, 'student.enrollments.update', 'user', studentId, null, { course_ids: courseIds });
    });
  }
  res.json({ ok: true, enrolled_courses: courseIds.length });
});

// Create a student account
router.post('/users/students', async (req, res) => {
  const user = await createAccount(req.body || {}, 'student', req.user.id);
  res.status(201).json({ ok: true, user });
});

// Create a teacher account
router.post('/users/teachers', async (req, res) => {
  const user = await createAccount(req.body || {}, 'teacher', req.user.id);
  res.status(201).json({ ok: true, user });
});


/** Admin overview: actionable queue counts for the dashboard. */
router.get('/needs-attention', async (req, res) => {
  const [sheets, pendingResources, reports] = await Promise.all([
    pool.query("select count(*)::int as count from result_sheets where status in ('submitted','correction')"),
    pool.query("select count(*)::int as count from question_resources where status='pending'"),
    pool.query("select count(*)::int as count from question_resource_reports")
  ]);
  res.json({
    pending_results: sheets.rows[0].count,
    pending_resources: pendingResources.rows[0].count,
    resource_reports: reports.rows[0].count
  });
});

/** Append-only audit history, visible only to administrators. */
router.get('/audit-logs', async (req, res) => {
  const search = typeof req.query.search === 'string' ? req.query.search.trim().slice(0, 100) : '';
  const limit = Math.min(Math.max(Number.parseInt(req.query.limit, 10) || 50, 1), 100);
  const offset = Math.max(Number.parseInt(req.query.offset, 10) || 0, 0);
  const { rows } = await pool.query(
    `select l.id, l.actor_id, coalesce(u.name, u.login_id, 'System') as actor_name,
            l.action, l.entity, l.entity_id, l.old_value, l.new_value, l.created_at
       from audit_logs l
       left join users u on u.id=l.actor_id
      where ($1::text='' or l.action ilike '%'||$1||'%' or l.entity ilike '%'||$1||'%'
             or l.entity_id ilike '%'||$1||'%' or coalesce(u.name,u.login_id,'System') ilike '%'||$1||'%')
      order by l.created_at desc, l.id desc
      limit $2 offset $3`,
    [search, limit, offset]
  );
  res.json({ logs: rows, limit, offset });
});

/** Moderation queue combines pending uploads and community reports. */
router.get('/moderation', async (req, res) => {
  const [pending, reports] = await Promise.all([
    pool.query(`select id,title,resource_type,course_code,academic_year,file_name,file_size,uploaded_by,created_at
                  from question_resources where status='pending' order by created_at asc limit 100`),
    pool.query(`select rp.id,rp.resource_id,rp.reason,rp.created_at,
                       r.title,r.resource_type,r.status as resource_status,
                       coalesce(u.name,u.login_id,'Unknown') as reporter_name
                  from question_resource_reports rp
                  join question_resources r on r.id=rp.resource_id
                  left join users u on u.id=rp.reported_by
                 order by rp.created_at asc limit 100`)
  ]);
  res.json({ pending_resources: pending.rows, reports: reports.rows });
});

/** Resolve a report after the administrator has reviewed it. */
router.post('/moderation/reports/:id/dismiss', async (req, res) => {
  const reportId = req.params.id;
  if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(reportId)) throw new ApiError(400, 'Invalid report ID');
  await withTx(async (client) => {
    const found = await client.query(
      'delete from question_resource_reports where id=$1 returning id,resource_id,reason,reported_by',
      [reportId]
    );
    if (!found.rows[0]) throw new ApiError(404, 'Report not found');
    await audit(client, req.user.id, 'question_resource.report.dismiss', 'question_resource_report',
      reportId, found.rows[0], { dismissed: true });
  });
  res.json({ ok: true });
});

module.exports = router;
