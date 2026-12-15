const router = require('express').Router();
const { pool } = require('../db');
const { ApiError } = require('../errors');
const { requireRole } = require('../auth');

const { parseCalendarEvent, parseCalendarQueryDate, isUuid } = require('../validate');

router.get('/', async (req, res) => {
  const admin = req.user.role === 'admin';
  const values = [];
  let where = 'is_active=true';
  if (!admin) where += ' and is_published=true';
  if (req.query.from) {
    if (!/^\d{4}-\d{2}-\d{2}$/.test(String(req.query.from))) throw new ApiError(400, 'Invalid from date');
    values.push(req.query.from);
    where += ' and ends_on >= $' + values.length + '::date';
  }
  if (req.query.to) {
    if (!/^\d{4}-\d{2}-\d{2}$/.test(String(req.query.to))) throw new ApiError(400, 'Invalid to date');
    values.push(req.query.to);
    where += ' and starts_on <= $' + values.length + '::date';
  }
  const { rows } = await pool.query(
    'select id,title,description,event_type,starts_on::text,ends_on::text,all_day,location,is_published ' +
    'from academic_calendar_events where ' + where + ' order by starts_on,title', values);
  res.json({ events: rows });
});

router.post('/', requireRole('admin'), async (req, res) => {
  const e = parseCalendarEvent(req.body);
  const { rows } = await pool.query(
    'insert into academic_calendar_events (title,description,event_type,starts_on,ends_on,all_day,location,is_published,created_by,updated_by) ' +
    'values ($1,$2,$3,$4,$5,$6,$7,$8,$9,$9) ' +
    'returning id,title,description,event_type,starts_on::text,ends_on::text,all_day,location,is_published',
    [e.title,e.description,e.eventType,e.startsOn,e.endsOn,e.allDay,e.location,e.isPublished,req.user.id]);
  res.status(201).json({ event: rows[0] });
});

router.put('/:id', requireRole('admin'), async (req, res) => {
  if (!isUuid(req.params.id)) throw new ApiError(400, 'Invalid calendar event id');
  const e = parseCalendarEvent(req.body);
  const { rows } = await pool.query(
    'update academic_calendar_events set title=$1,description=$2,event_type=$3,starts_on=$4,ends_on=$5,all_day=$6,location=$7,is_published=$8,updated_by=$9,updated_at=now() ' +
    'where id=$10 and is_active=true returning id,title,description,event_type,starts_on::text,ends_on::text,all_day,location,is_published',
    [e.title,e.description,e.eventType,e.startsOn,e.endsOn,e.allDay,e.location,e.isPublished,req.user.id,req.params.id]);
  if (!rows[0]) throw new ApiError(404, 'Calendar event not found');
  res.json({ event: rows[0] });
});

router.delete('/:id', requireRole('admin'), async (req, res) => {
  if (!isUuid(req.params.id)) throw new ApiError(400, 'Invalid calendar event id');
  const { rowCount } = await pool.query(
    'update academic_calendar_events set is_active=false,updated_by=$1,updated_at=now() where id=$2 and is_active=true',
    [req.user.id,req.params.id]);
  if (!rowCount) throw new ApiError(404, 'Calendar event not found');
  res.json({ ok: true });
});

module.exports = router;
