const router = require('express').Router();
const { pool } = require('../db');
const { ApiError } = require('../errors');
const { requireRole } = require('../auth');
const { notifyNoticeAudience } = require('../services/push-notifications');

const categories = ['academic', 'exam', 'admission', 'general'];
const audiences = ['university', 'department', 'batch', 'section'];
const clean = (value, max) => typeof value === 'string' ? value.trim().slice(0, max) : '';

function validate(body) {
  const title = clean(body.title, 200);
  const text = clean(body.body, 12000);
  const category = clean(body.category, 20);
  const audience = clean(body.audience || 'university', 20);
  const departmentId = body.department_id || null;
  const batch = clean(body.batch, 40) || null;
  const section = clean(body.section, 40) || null;

  if (title.length < 3 || !text || !categories.includes(category) || !audiences.includes(audience)) {
    throw new ApiError(400, 'Valid title, body, category and audience are required');
  }
  if ((audience !== 'university' && !departmentId) ||
      (['batch', 'section'].includes(audience) && !batch) ||
      (audience === 'section' && !section) ||
      (audience === 'university' && (departmentId || batch || section)) ||
      (audience === 'department' && (batch || section)) ||
      (audience === 'batch' && section)) {
    throw new ApiError(400, 'Invalid audience targeting fields');
  }
  return {
    title, body: text, category, audience, departmentId, batch, section,
    pin: body.is_pinned === true,
    status: body.status === 'draft' ? 'draft' : 'published',
  };
}

router.get('/', async (req, res) => {
  const category = req.query.category ? String(req.query.category) : null;
  const search = clean(req.query.search, 100);
  const admin = req.user.role === 'admin';
  if (category && category !== 'all' && !categories.includes(category)) {
    throw new ApiError(400, 'Invalid category');
  }

  const { rows } = await pool.query(
    `select n.id,n.title,n.body,n.category,n.audience,n.department_id,n.batch,n.section,
            n.is_pinned,n.status,n.published_at,n.created_at,u.name author_name
       from notices n join users u on u.id=n.created_by
      where ($1::boolean or n.status='published')
        and ($2::text is null or n.category=$2)
        and ($3::text='' or n.title ilike '%'||$3||'%' or n.body ilike '%'||$3||'%')
        and (n.audience='university'
          or ($4::uuid is not null and n.department_id=$4 and n.audience='department')
          or ($4::uuid is not null and n.department_id=$4 and n.batch=$5 and n.audience='batch')
          or ($4::uuid is not null and n.department_id=$4 and n.batch=$5
              and n.section=$6 and n.audience='section')
          or $1::boolean)
      order by n.is_pinned desc,coalesce(n.published_at,n.created_at) desc`,
    [admin, category && category !== 'all' ? category : null, search,
      req.user.department_id || null, req.user.batch || null, req.user.section || null]
  );
  res.json({ notices: rows });
});

router.post('/', requireRole('admin'), async (req, res) => {
  const notice = validate(req.body || {});
  const { rows } = await pool.query(
    `insert into notices(title,body,category,audience,department_id,batch,section,
        is_pinned,status,published_at,created_by,updated_by)
     values($1,$2,$3,$4,$5,$6,$7,$8,$9,
        case when $9='published' then now() end,$10,$10) returning *`,
    [notice.title, notice.body, notice.category, notice.audience, notice.departmentId,
      notice.batch, notice.section, notice.pin, notice.status, req.user.id]
  );
  if (rows[0].status === 'published') void notifyNoticeAudience(rows[0]);
  res.status(201).json({ notice: rows[0] });
});

router.put('/:id', requireRole('admin'), async (req, res) => {
  const notice = validate(req.body || {});
  const { rows } = await pool.query(
    `update notices set title=$1,body=$2,category=$3,audience=$4,department_id=$5,
        batch=$6,section=$7,is_pinned=$8,status=$9,
        published_at=case when $9='published' then coalesce(published_at,now()) else null end,
        updated_by=$10,updated_at=now()
      where id=$11 returning *`,
    [notice.title, notice.body, notice.category, notice.audience, notice.departmentId,
      notice.batch, notice.section, notice.pin, notice.status, req.user.id, req.params.id]
  );
  if (!rows.length) throw new ApiError(404, 'Notice not found');
  if (rows[0].status === 'published') void notifyNoticeAudience(rows[0]);
  res.json({ notice: rows[0] });
});

router.delete('/:id', requireRole('admin'), async (req, res) => {
  const result = await pool.query('delete from notices where id=$1', [req.params.id]);
  if (!result.rowCount) throw new ApiError(404, 'Notice not found');
  res.json({ ok: true });
});

module.exports = router;