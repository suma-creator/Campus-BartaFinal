const router = require('express').Router();
const { pool, withTx } = require('../db');
const { ApiError } = require('../errors');
const { requireRole } = require('../auth');
const { isUuid, parseCalendarQueryDate } = require('../validate');

const DAY_NAMES = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday'];
const text = (v, max) => typeof v === 'string' ? v.trim().slice(0, max) : '';

async function departmentFor(user, requested) {
  if (user.department_id) return user.department_id;
  if (requested) return requested;
  const { rows } = await pool.query("select id from departments where upper(code)='ICT' limit 1");
  if (!rows[0]) throw new ApiError(400, 'ICT department is not configured');
  return rows[0].id;
}

function validate(body) {
  const batch = text(body.batch, 30);
  const courseCode = text(body.course_code, 40).toUpperCase();
  const teacherInitials = text(body.teacher_initials, 30) || null;
  const room = text(body.room, 30) || null;
  const day = Number(body.day_of_week);
  const startsAt = text(body.starts_at, 8);
  const endsAt = text(body.ends_at, 8);
  const teacherId = body.teacher_id || null;
  const effectiveFrom = body.effective_from === undefined ? new Date().toISOString().slice(0, 10) : parseCalendarQueryDate(body.effective_from, 'effective_from');
  const effectiveUntil = body.effective_until == null || body.effective_until === '' ? null : parseCalendarQueryDate(body.effective_until, 'effective_until');
  if (!batch || !courseCode || !Number.isInteger(day) || day < 0 || day > 4 ||
      (teacherId !== null && !isUuid(teacherId)) ||
      (effectiveUntil !== null && effectiveUntil < effectiveFrom) ||
      !/^([01]\d|2[0-3]):[0-5]\d$/.test(startsAt) ||
      !/^([01]\d|2[0-3]):[0-5]\d$/.test(endsAt) || startsAt >= endsAt) {
    throw new ApiError(400, 'Batch, course, weekday and valid start/end times are required');
  }
  return { batch, courseCode, teacherInitials, room, day, startsAt, endsAt, teacherId, effectiveFrom, effectiveUntil };
}

async function checkConflicts(client, item, departmentId, ignoreId) {
  const { rows } = await client.query(
    `select id, batch, course_code, teacher_initials, room
       from class_routine_entries
      where department_id=$1 and is_active=true
        and day_of_week=$2 and starts_at < $4::time and ends_at > $3::time
        and effective_from <= COALESCE($11::date, 'infinity'::date)
        and (effective_until is null or effective_until >= $5::date)
        and ($6::uuid is null or id <> $6)
        and (batch=$10 or room is not null and room=$7 or
             teacher_id is not null and teacher_id=$8::uuid or
             teacher_id is null and $9::text is not null and upper(teacher_initials)=upper($9))`,
    [departmentId, item.day, item.startsAt, item.endsAt, item.effectiveFrom, ignoreId || null,
      item.room, item.teacherId, item.teacherInitials, item.batch, item.effectiveUntil]
  );
  if (rows.length) {
    const conflict = rows[0];
    throw new ApiError(409, `Schedule conflict with ${conflict.course_code} (${conflict.batch}); check teacher or room overlap`);
  }
}

router.get('/teachers', requireRole('admin'), async (req, res) => {
  const departmentId = await departmentFor(req.user);
  const { rows } = await pool.query(
    `select id, name, email
       from public.users
      where role='teacher' and deleted_at is null
        and (department_id=$1 or department_id is null)
      order by name`, [departmentId]);
  res.json({ teachers: rows });
});

router.get('/', async (req, res) => {
  const departmentId = await departmentFor(req.user);
  const values = [departmentId];
  let where = 'department_id=$1 and is_active=true and effective_from <= (now() at time zone 'Asia/Dhaka')::date and (effective_until is null or effective_until >= (now() at time zone 'Asia/Dhaka')::date)';
  if (req.user.role === 'student') {
    const semester = Number(req.user.current_semester);
    if (!Number.isInteger(semester) || semester < 1 || semester > 8) throw new ApiError(400, 'Student current semester is not set in profile');
    const routineBatch = `${Math.ceil(semester / 2)}Y${semester % 2 === 0 ? 2 : 1}S`;
    values.push(routineBatch);
    where += ' and batch=$2';
  } else if (req.user.role === 'teacher') {
    values.push(req.user.id);
    where += ` and (
      teacher_id=$2
      or exists (
        select 1
          from courses c
          join course_assignments ca
            on ca.course_id=c.id
           and ca.batch=class_routine_entries.batch
           and ca.teacher_id=$2
         where upper(c.code)=upper(class_routine_entries.course_code)
      )
    )`;
  } else if (req.query.batch) {
    values.push(text(req.query.batch, 30));
    where += ' and batch=$2';
  }
  if (req.query.day !== undefined) {
    const day = Number(req.query.day);
    if (!Number.isInteger(day) || day < 0 || day > 4) throw new ApiError(400, 'Invalid weekday');
    values.push(day);
    where += ` and day_of_week=$${values.length}`;
  }
  const { rows } = await pool.query(
    `select id,batch,day_of_week,starts_at::text,ends_at::text,course_code,
            teacher_initials,teacher_id,room,effective_from,effective_until
       from class_routine_entries where ${where}
      order by day_of_week,starts_at,batch`, values);
  res.json({ entries: rows, days: DAY_NAMES });
});

router.get('/batches', async (req, res) => {
  const departmentId = await departmentFor(req.user);
  const { rows } = await pool.query(
    `select batch from (
       values ('4Y2S'),('4Y1S'),('3Y2S'),('3Y1S'),('2Y2S'),('2Y1S'),('1Y2S'),('1Y1S')
       union
       select distinct batch from class_routine_entries where department_id=$1 and is_active=true
     ) b(batch) order by batch`, [departmentId]);
  res.json({ batches: rows.map(r => r.batch) });
});

router.post('/', requireRole('admin'), async (req, res) => {
  const item = validate(req.body || {});
  const departmentId = await departmentFor(req.user, req.body?.department_id);
  const result = await withTx(async client => {
    await checkConflicts(client, item, departmentId);
    const { rows } = await client.query(
      `insert into class_routine_entries
       (department_id,batch,day_of_week,starts_at,ends_at,course_code,teacher_initials,teacher_id,room,effective_from,effective_until,created_by,updated_by)
       values($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$12) returning *`,
      [departmentId,item.batch,item.day,item.startsAt,item.endsAt,item.courseCode,item.teacherInitials,item.teacherId,item.room,item.effectiveFrom,item.effectiveUntil,req.user.id]);
    return rows[0];
  });
  res.status(201).json({ entry: result });
});

router.put('/:id', requireRole('admin'), async (req, res) => {
  const item = validate(req.body || {});
  const departmentId = await departmentFor(req.user, req.body.department_id);
  const result = await withTx(async client => {
    const existing = await client.query('select id from class_routine_entries where id=$1 and department_id=$2 for update',[req.params.id,departmentId]);
    if (!existing.rows.length) throw new ApiError(404, 'Routine entry not found');
    await checkConflicts(client,item,departmentId,req.params.id);
    const { rows } = await client.query(
      `update class_routine_entries set batch=$1,day_of_week=$2,starts_at=$3,ends_at=$4,course_code=$5,
       teacher_initials=$6,teacher_id=$7,room=$8,effective_from=$9,effective_until=$10,
       updated_by=$11,updated_at=now() where id=$12 and department_id=$13 returning *`,
      [item.batch,item.day,item.startsAt,item.endsAt,item.courseCode,item.teacherInitials,item.teacherId,item.room,item.effectiveFrom,item.effectiveUntil,req.user.id,req.params.id,departmentId]);
    return rows[0];
  });
  res.json({ entry: result });
});

router.delete('/:id', requireRole('admin'), async (req, res) => {
  const departmentId = await departmentFor(req.user);
  const { rowCount } = await pool.query(
    'update class_routine_entries set is_active=false,updated_by=$1,updated_at=now() where id=$2 and department_id=$3 and is_active=true',
    [req.user.id,req.params.id,departmentId]);
  if (!rowCount) throw new ApiError(404, 'Routine entry not found');
  res.json({ ok: true });
});

module.exports = router;
module.exports.validateRoutineEntry = validate;
