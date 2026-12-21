const router = require('express').Router();
const { pool } = require('../db');
const { ApiError } = require('../errors');
const { requireRole } = require('../auth');
const { parseCrAnnouncement, isUuid } = require('../validate');
const { notifyCrBatch } = require('../services/push-notifications');

const clean = (v, max) => typeof v === 'string' ? v.trim().slice(0, max) : '';

router.get('/', async (req, res) => {
  const isAdmin = req.user.role === 'admin';
  const isTeacher = req.user.role === 'teacher';
  const rep = req.user.role === 'student'
    ? await pool.query('select 1 from cr_representatives where user_id=$1 and is_active=true', [req.user.id])
    : { rowCount: 0 };
  const { rows } = await pool.query(
    `select a.id,a.title,a.body,a.status,a.created_at,a.updated_at,
            u.id as author_id,u.name as author_name,u.batch,u.section,(a.created_by=$4) as can_edit
       from cr_announcements a join users u on u.id=a.created_by
      where (
        $1::boolean
        or ($2::boolean and u.department_id=$3)
        or ($4::uuid is not null and u.department_id=$3 and u.batch=$5
            and coalesce(u.section,'')=coalesce($6,'')
            and (a.status='published' or a.created_by=$4))
      )
      and ($1::boolean or ($2::boolean and a.status='published')
           or ($4::uuid is not null and (a.status='published' or a.created_by=$4)))
      order by case when $1::boolean then (a.status='pending') else false end desc,
               a.created_at desc`,
    [isAdmin, isTeacher, req.user.department_id || null,
      req.user.role === 'student' ? req.user.id : null,
      req.user.batch || null, req.user.section || null]
  );
  res.json({ can_post: rep.rowCount > 0, announcements: rows });
});

router.post('/', requireRole('student'), async (req, res) => {
  const { title, body } = parseCrAnnouncement(req.body || {});
  const rep = await pool.query('select 1 from cr_representatives where user_id=$1 and is_active=true', [req.user.id]);
  if (!rep.rowCount) throw new ApiError(403, 'Only an appointed CR representative can submit announcements');
  const { rows } = await pool.query(
    'insert into cr_announcements(created_by,title,body,status) values($1,$2,$3,$4) returning id,title,body,status,created_at',
    [req.user.id, title, body, 'published']
  );
  void notifyCrBatch({ departmentId: req.user.department_id, batch: req.user.batch, section: req.user.section, title, body, id: rows[0].id });
  res.status(201).json({ announcement: rows[0] });
});

router.put('/:id', requireRole('student'), async (req, res) => {
  if (!isUuid(req.params.id)) throw new ApiError(400, 'Invalid announcement ID');
  const { title, body } = parseCrAnnouncement(req.body || {});
  const rep = await pool.query('select 1 from cr_representatives where user_id=$1 and is_active=true', [req.user.id]);
  if (!rep.rowCount) throw new ApiError(403, 'Only an appointed CR representative can edit class updates');
  const { rows } = await pool.query(
    `update cr_announcements set title=$1,body=$2,updated_at=now()
      where id=$3 and created_by=$4 and status='published'
      returning id,title,body,status,created_at,updated_at`,
    [title, body, req.params.id, req.user.id]
  );
  if (!rows.length) throw new ApiError(404, 'Class update not found or cannot be edited');
  res.json({ announcement: rows[0] });
});

router.put('/:id/review', requireRole('admin'), async (req, res) => {
  if (!isUuid(req.params.id)) throw new ApiError(400, 'Invalid announcement ID');
  const status = req.body?.status;
  if (!['published','rejected'].includes(status)) throw new ApiError(400, 'Status must be published or rejected');
  const { rows } = await pool.query(
    `update cr_announcements set status=$1, reviewed_by=$2, reviewed_at=now(), updated_at=now()
      where id=$3 returning id,title,body,status,reviewed_at,created_by`,
    [status, req.user.id, req.params.id]
  );
  if (!rows.length) throw new ApiError(404, 'Announcement not found');
  if (rows[0].status === 'published') {
    const author = await pool.query('select department_id,batch,section from users where id=$1', [rows[0].created_by]);
    if (author.rows[0]) {
      void notifyCrBatch({ departmentId: author.rows[0].department_id, batch: author.rows[0].batch, section: author.rows[0].section, title: rows[0].title, body: rows[0].body, id: rows[0].id });
    }
  }
  res.json({ announcement: rows[0] });
});

router.delete('/:id', async (req, res) => {
  if (!isUuid(req.params.id)) throw new ApiError(400, 'Invalid announcement ID');
  const admin = req.user.role === 'admin';
  const { rows } = await pool.query(
    `delete from cr_announcements
      where id=$1 and ($2::boolean or (created_by=$3 and status='published' and exists (select 1 from cr_representatives r where r.user_id=$3 and r.is_active=true)))
      returning id`,
    [req.params.id, admin, req.user.id]
  );
  if (!rows.length) throw new ApiError(404, 'Announcement not found or cannot be deleted');
  res.json({ ok: true });
});

router.get('/representatives', requireRole('admin'), async (req, res) => {
  const { rows } = await pool.query(
    `select u.id,u.login_id,u.name,u.department_id,d.name as department_name,u.batch,u.section,
            r.is_active,r.created_at
       from cr_representatives r join users u on u.id=r.user_id
       left join departments d on d.id=u.department_id
      where r.is_active=true
      order by u.batch,u.section,u.name`
  );
  res.json({ representatives: rows });
});

router.post('/representatives', requireRole('admin'), async (req, res) => {
  const loginId = clean(req.body?.login_id, 80);
  if (!loginId) throw new ApiError(400, 'Student ID is required');
  const found = await pool.query(
    `select id from users where login_id=$1 and role='student' and status='active'
      and deleted_at is null and department_id is not null and batch is not null`,
    [loginId]
  );
  if (!found.rows.length) throw new ApiError(404, 'Active student with this ID was not found');
  const { rows } = await pool.query(
    `insert into cr_representatives(user_id,approved_by,is_active)
     values($1,$2,true) on conflict(user_id) do update set approved_by=excluded.approved_by,is_active=true
     returning user_id,is_active`,
    [found.rows[0].id, req.user.id]
  );
  res.status(201).json({ representative: rows[0] });
});

router.delete('/representatives/:userId', requireRole('admin'), async (req, res) => {
  if (!isUuid(req.params.userId)) throw new ApiError(400, 'Invalid student ID');
  const result = await pool.query('update cr_representatives set is_active=false where user_id=$1', [req.params.userId]);
  if (!result.rowCount) throw new ApiError(404, 'CR representative not found');
  res.json({ ok: true });
});

module.exports = router;
