const router = require('express').Router();
const { pool } = require('../db');
const { ApiError } = require('../errors');

const CATEGORIES = ['academic', 'exam', 'admission', 'general'];

function requireAdmin(req) {
  if (req.user?.role !== 'admin') throw new ApiError(403, 'Only administrators can manage notices');
}

router.get('/', async (req, res) => {
  const admin = req.user.role === 'admin';
  const { rows } = await pool.query(
    `select n.id, n.title, n.body, n.category, n.target_batch,
            n.is_pinned, n.is_published, n.created_at, u.name as author_name
       from notices n
       join users u on u.id = n.created_by
      where ($1::boolean = true or
            (n.is_published = true and (n.target_batch is null or $3 = 'teacher' or n.target_batch = $2)))
      order by n.is_pinned desc, n.created_at desc`,
    [admin, req.user.batch || null, req.user.role]
  );
  res.json({ notices: rows });
});

router.post('/', async (req, res) => {
  requireAdmin(req);
  const { title, body, category, target_batch, is_pinned, is_published } = req.body || {};
  if (typeof title !== 'string' || title.trim().length < 3 || title.trim().length > 160)
    throw new ApiError(400, 'Title must be 3 to 160 characters');
  if (typeof body !== 'string' || body.trim().length < 5 || body.trim().length > 10000)
    throw new ApiError(400, 'Notice body must be 5 to 10000 characters');
  if (!CATEGORIES.includes(category)) throw new ApiError(400, 'Invalid notice category');
  if (target_batch != null && (typeof target_batch !== 'string' || !target_batch.trim() || target_batch.length > 30))
    throw new ApiError(400, 'Invalid target batch');

  const { rows } = await pool.query(
    `insert into notices (title, body, category, target_batch, is_pinned, is_published, created_by)
     values ($1,$2,$3,$4,$5,$6,$7)
     returning id, title, body, category, target_batch, is_pinned, is_published, created_at`,
    [title.trim(), body.trim(), category, target_batch?.trim() || null,
      is_pinned === true, is_published !== false, req.user.id]
  );
  res.status(201).json({ notice: rows[0] });
});

router.put('/:id', async (req, res) => {
  requireAdmin(req);
  const { title, body, category, target_batch, is_pinned, is_published } = req.body || {};
  if (typeof title !== 'string' || title.trim().length < 3 || title.trim().length > 160 ||
      typeof body !== 'string' || body.trim().length < 5 || body.trim().length > 10000 ||
      !CATEGORIES.includes(category)) throw new ApiError(400, 'Invalid notice details');
  const { rows } = await pool.query(
    `update notices
        set title=$2, body=$3, category=$4, target_batch=$5,
            is_pinned=$6, is_published=$7, updated_at=now()
      where id=$1
      returning id, title, body, category, target_batch, is_pinned, is_published, created_at`,
    [req.params.id, title.trim(), body.trim(), category,
      target_batch?.trim() || null, is_pinned === true, is_published === true]
  );
  if (!rows[0]) throw new ApiError(404, 'Notice not found');
  res.json({ notice: rows[0] });
});

module.exports = router;
