const router = require('express').Router();
const { pool } = require('../db');
const { ApiError } = require('../errors');

const clean = (value, max) => {
  if (value === undefined) return undefined;
  if (value === null) return null;
  if (typeof value !== 'string') throw new ApiError(400, 'Profile fields must be text');
  const valueTrimmed = value.trim();
  if (valueTrimmed.length > max) throw new ApiError(400, 'One or more profile fields are too long');
  return valueTrimmed || null;
};

router.get('/me', async (req, res) => {
  const { rows } = await pool.query(
    `select u.id, u.name, u.email, u.department_id,
            p.phone, p.designation, p.office_room, p.education,
            p.research_interests, p.office_hours
       from public.users u
       left join public.teacher_profiles p on p.user_id = u.id
      where u.id = $1 and u.role = 'teacher' and u.deleted_at is null`,
    [req.user.id]
  );
  if (!rows[0]) throw new ApiError(404, 'Teacher profile not found');
  res.json({ profile: rows[0] });
});

router.put('/me', async (req, res) => {
  const body = req.body || {};
  const name = clean(body.name, 120);
  const phone = clean(body.phone, 40);
  const designation = clean(body.designation, 120);
  const officeRoom = clean(body.office_room, 80);
  const education = clean(body.education, 1000);
  const research = clean(body.research_interests, 2000);
  const officeHours = clean(body.office_hours, 300);
  if (name === null || name === '') throw new ApiError(400, 'Name cannot be empty');

  const client = await pool.connect();
  try {
    await client.query('begin');
    if (name !== undefined) {
      await client.query(
        `update public.users set name = $1
          where id = $2 and role = 'teacher' and deleted_at is null`,
        [name, req.user.id]
      );
    }
    await client.query(
      `insert into public.teacher_profiles
         (user_id, phone, designation, office_room, education, research_interests, office_hours, updated_at)
       values ($1,$2,$3,$4,$5,$6,$7,now())
       on conflict (user_id) do update set
         phone = coalesce($2, teacher_profiles.phone),
         designation = coalesce($3, teacher_profiles.designation),
         office_room = coalesce($4, teacher_profiles.office_room),
         education = coalesce($5, teacher_profiles.education),
         research_interests = coalesce($6, teacher_profiles.research_interests),
         office_hours = coalesce($7, teacher_profiles.office_hours),
         updated_at = now()`,
      [req.user.id, phone ?? null, designation ?? null, officeRoom ?? null, education ?? null, research ?? null, officeHours ?? null]
    );
    await client.query('commit');
  } catch (error) {
    await client.query('rollback');
    throw error;
  } finally {
    client.release();
  }
  const { rows } = await pool.query(
    `select u.id, u.name, u.email, u.department_id,
            p.phone, p.designation, p.office_room, p.education,
            p.research_interests, p.office_hours
       from public.users u left join public.teacher_profiles p on p.user_id=u.id
      where u.id=$1`,
    [req.user.id]
  );
  res.json({ ok: true, profile: rows[0] });
});

router.get('/my-classes', async (req, res) => {
  const { rows } = await pool.query(
    `select distinct c.id as course_id, c.code, c.title, c.course_type,
            c.credit, c.semester_no, ca.batch, ca.role, ca.final_part,
            d.name as department_name
       from public.course_assignments ca
       join public.courses c on c.id = ca.course_id
       join public.departments d on d.id = c.department_id
      where ca.teacher_id = $1 and c.is_active = true
      order by c.semester_no, c.code, ca.batch`,
    [req.user.id]
  );
  res.json({ classes: rows });
});

module.exports = router;
