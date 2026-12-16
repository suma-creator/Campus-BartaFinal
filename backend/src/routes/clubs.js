const express = require('express');
const { pool } = require('../db');
const { requireRole } = require('../auth');
const { ApiError } = require('../errors');

const router = express.Router();
const adminOnly = requireRole('admin');
const fields = ['name','category','description','mission','logo_url','faculty_advisor','president','contact_email','contact_phone','how_to_join','is_published','is_active'];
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
       coalesce((select json_agg(json_build_object('id',e.id,'title',e.title,'description',e.description,'event_date',e.event_date,'location',e.location) order by e.event_date)
         from student_club_events e where e.club_id=c.id and (e.is_published=true or $1::boolean)), '[]'::json) as events
     from student_clubs c
     where c.is_active=true and (c.is_published=true or $1::boolean)
     order by c.name`, [admin]);
  res.json({ clubs: rows });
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

router.post('/:id/events', adminOnly, async (req, res) => {
  if (!uuid.test(req.params.id)) throw new ApiError(400, 'Invalid club ID');
  const { title, description=null, event_date=null, location=null, is_published=false } = req.body || {};
  if (typeof title !== 'string' || !title.trim()) throw new ApiError(400, 'Event title is required');
  const { rows } = await pool.query(
    'insert into student_club_events(club_id,title,description,event_date,location,is_published,created_by) values($1,$2,$3,$4,$5,$6,$7) returning *',
    [req.params.id,title.trim(),description,event_date,location,is_published,req.user.id]);
  res.status(201).json({ event: rows[0] });
});

module.exports = router;
