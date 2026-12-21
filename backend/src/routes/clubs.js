const express = require('express');
const { pool } = require('../db');
const { requireRole } = require('../auth');
const { ApiError } = require('../errors');

const router = express.Router();
const adminOnly = requireRole('admin');
const fields = ['name','category','description','mission','logo_url','contact_email','contact_phone','how_to_join','is_published','is_active'];
const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

function payload(body = {}) {
  const out = {};
  for (const key of fields) if (body[key] !== undefined) out[key] = body[key];
  if (out.name !== undefined && (typeof out.name !== 'string' || !out.name.trim())) throw new ApiError(400, 'Club name is required');
  if (out.category !== undefined && (typeof out.category !== 'string' || !out.category.trim())) throw new ApiError(400, 'Category is required');
  for (const key of ['is_published','is_active']) if (out[key] !== undefined && typeof out[key] !== 'boolean') throw new ApiError(400, key + ' must be boolean');
  return out;
}

router.get('/', async (req, res) => {
  const admin = req.user.role === 'admin';
  const { rows } = await pool.query(
    `select c.*,
       coalesce((select json_agg(json_build_object('id',e.id,'title',e.title,'description',e.description,'event_date',e.event_date,'location',e.location,'is_published',e.is_published) order by e.event_date asc nulls last)
         from student_club_events e where e.club_id=c.id and (e.is_published=true or $1::boolean)), '[]'::json) as events,
       exists(select 1 from student_club_memberships m where m.club_id=c.id and m.user_id=$2 and m.status='active') as is_member,
       (select count(*)::int from student_club_memberships m where m.club_id=c.id and m.status='active') as member_count
     from student_clubs c
     where c.is_active=true and (c.is_published=true or $1::boolean)
     order by c.name`, [admin, req.user.id]);
  res.json({ clubs: rows });
});

router.get('/:id/members', adminOnly, async (req, res) => {
  if (!uuid.test(req.params.id)) throw new ApiError(400, 'Invalid club ID');
  const club = await pool.query('select id,name from student_clubs where id=$1 and is_active=true', [req.params.id]);
  if (!club.rowCount) throw new ApiError(404, 'Club not found');
  const { rows } = await pool.query(
    `select u.id,u.name,u.login_id,u.batch,u.section,m.joined_at
       from student_club_memberships m
       join users u on u.id=m.user_id
      where m.club_id=$1 and m.status='active'
      order by u.batch,u.section,u.name`,
    [req.params.id]
  );
  res.json({ club: club.rows[0], members: rows });
});

router.post('/', adminOnly, async (req, res) => {
  const data = payload(req.body);
  if (!data.name || !data.category) throw new ApiError(400, 'Club name and category are required');
  const cols = Object.keys(data);
  const vals = cols.map(k => data[k]);
  const placeholders = cols.map((_, i) => '$' + (i + 1));
  const { rows } = await pool.query(
    `insert into student_clubs (${cols.join(',')},created_by,updated_by) values (${placeholders.join(',')},${cols.length+1},${cols.length+2}) returning *`,
    [...vals, req.user.id, req.user.id]);
  res.status(201).json({ club: rows[0] });
});

router.put('/:id', adminOnly, async (req, res) => {
  if (!uuid.test(req.params.id)) throw new ApiError(400, 'Invalid club ID');
  const data = payload(req.body);
  const cols = Object.keys(data);
  if (!cols.length) throw new ApiError(400, 'No club fields supplied');
  const vals = cols.map(k => data[k]);
  const sets = cols.map((k, i) => `${k}=$${i+1}`);
  const { rows } = await pool.query(
    `update student_clubs set ${sets.join(',')},updated_by=$${cols.length+1},updated_at=now() where id=$${cols.length+2} returning *`,
    [...vals, req.user.id, req.params.id]);
  if (!rows[0]) throw new ApiError(404, 'Club not found');
  res.json({ club: rows[0] });
});

router.delete('/:id', adminOnly, async (req, res) => {
  if (!uuid.test(req.params.id)) throw new ApiError(400, 'Invalid club ID');
  const { rows } = await pool.query(
    'update student_clubs set is_active=false,updated_by=$1,updated_at=now() where id=$2 returning id',
    [req.user.id, req.params.id]);
  if (!rows[0]) throw new ApiError(404, 'Club not found');
  res.json({ ok: true });
});

router.post('/:id/join', requireRole('student'), async (req, res) => {
  if (!uuid.test(req.params.id)) throw new ApiError(400, 'Invalid club ID');
  const club = await pool.query('select id from student_clubs where id=$1 and is_active=true and is_published=true', [req.params.id]);
  if (!club.rowCount) throw new ApiError(404, 'Club not found');
  const { rows } = await pool.query(
    `insert into student_club_memberships(club_id,user_id,status)
     values($1,$2,'active')
     on conflict(club_id,user_id) do update set status='active',joined_at=now(),updated_at=now()
     returning id,club_id,status,joined_at`,
    [req.params.id, req.user.id]
  );
  res.status(201).json({ membership: rows[0] });
});

router.delete('/:id/membership', requireRole('student'), async (req, res) => {
  if (!uuid.test(req.params.id)) throw new ApiError(400, 'Invalid club ID');
  const result = await pool.query(
    `update student_club_memberships set status='left',updated_at=now()
      where club_id=$1 and user_id=$2 and status='active'`,
    [req.params.id, req.user.id]
  );
  if (!result.rowCount) throw new ApiError(404, 'Active membership not found');
  res.json({ ok: true });
});

router.post('/:id/events', adminOnly, async (req, res) => {
  if (!uuid.test(req.params.id)) throw new ApiError(400, 'Invalid club ID');
  const { title, description=null, event_date=null, location=null, is_published=false } = req.body || {};
  if (typeof title !== 'string' || !title.trim()) throw new ApiError(400, 'Event title is required');
  if (event_date && Number.isNaN(Date.parse(event_date))) throw new ApiError(400, 'Invalid event date/time');
  const { rows } = await pool.query(
    'insert into student_club_events(club_id,title,description,event_date,location,is_published,created_by) values($1,$2,$3,$4,$5,$6,$7) returning *',
    [req.params.id,title.trim(),description, event_date,location,is_published===true,req.user.id]);
  res.status(201).json({ event: rows[0] });
});

router.put('/:id/events/:eventId', adminOnly, async (req, res) => {
  if (!uuid.test(req.params.id) || !uuid.test(req.params.eventId)) throw new ApiError(400, 'Invalid event ID');
  const { title, description=null, event_date=null, location=null, is_published=true } = req.body || {};
  if (typeof title !== 'string' || !title.trim()) throw new ApiError(400, 'Event title is required');
  if (event_date && Number.isNaN(Date.parse(event_date))) throw new ApiError(400, 'Invalid event date/time');
  const { rows } = await pool.query(
    'update student_club_events set title=$1,description=$2,event_date=$3,location=$4,is_published=$5 where id=$6 and club_id=$7 returning *',
    [title.trim(),description,event_date,location,is_published===true,req.params.eventId,req.params.id]);
  if (!rows[0]) throw new ApiError(404, 'Event not found');
  res.json({ event: rows[0] });
});

router.delete('/:id/events/:eventId', adminOnly, async (req, res) => {
  if (!uuid.test(req.params.id) || !uuid.test(req.params.eventId)) throw new ApiError(400, 'Invalid event ID');
  const result = await pool.query('delete from student_club_events where id=$1 and club_id=$2 returning id', [req.params.eventId,req.params.id]);
  if (!result.rowCount) throw new ApiError(404, 'Event not found');
  res.json({ ok: true });
});

module.exports = router;
