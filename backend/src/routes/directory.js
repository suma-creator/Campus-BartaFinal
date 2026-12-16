const router = require('express').Router();
const { pool } = require('../db');
const { ApiError } = require('../errors');

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
const text = (value, max, required = false) => {
  if (typeof value !== 'string') {
    if (required) throw new ApiError(400, 'Required text field is missing');
    return null;
  }
  const v = value.trim();
  if (required && !v) throw new ApiError(400, 'Required text field is missing');
  if (v.length > max) throw new ApiError(400, 'A field is too long');
  return v || null;
};

router.get('/departments', async (req, res) => {
  const { rows } = await pool.query('select id, name, code from public.departments order by name');
  res.json(rows);
});

router.get('/faculty', async (req, res) => {
  const { department_id, search } = req.query;
  const params = [];
  let where = '';
  if (department_id) {
    if (!UUID.test(String(department_id))) throw new ApiError(400, 'Invalid department');
    params.push(department_id);
    where += \` and f.department_id = $\${params.length}\`;
  }
  if (search) {
    params.push(\`%\${String(search).trim().slice(0, 100)}%\`);
    where += \` and (f.name ilike $\${params.length} or f.designation ilike $\${params.length})\`;
  }
  const { rows } = await pool.query(
    \`select f.id, f.name, f.designation, f.email, f.phone, f.room,
            d.name as department_name, d.code as department_code
       from public.faculty f join public.departments d on d.id = f.department_id
      where true \${where} order by f.name\`,
    params
  );
  res.json(rows);
});

router.post('/faculty', async (req, res) => {
  if (req.user.role !== 'admin') throw new ApiError(403, 'Forbidden');
  const name = text(req.body.name, 150, true);
  const designation = text(req.body.designation, 120, true);
  const email = text(req.body.email, 254);
  const phone = text(req.body.phone, 40);
  const room = text(req.body.room, 80);
  const departmentId = String(req.body.department_id || '');
  if (!UUID.test(departmentId)) throw new ApiError(400, 'Invalid department');
  const { rows } = await pool.query(
    \`insert into public.faculty (name, designation, email, phone, room, department_id)
     values ($1,$2,$3,$4,$5,$6) returning id\`,
    [name, designation, email, phone, room, departmentId]
  );
  res.status(201).json({ id: rows[0].id });
});

router.put('/faculty/:id', async (req, res) => {
  if (req.user.role !== 'admin') throw new ApiError(403, 'Forbidden');
  if (!UUID.test(req.params.id)) throw new ApiError(400, 'Invalid faculty id');
  const name = text(req.body.name, 150, true);
  const designation = text(req.body.designation, 120, true);
  const email = text(req.body.email, 254);
  const phone = text(req.body.phone, 40);
  const room = text(req.body.room, 80);
  const departmentId = String(req.body.department_id || '');
  if (!UUID.test(departmentId)) throw new ApiError(400, 'Invalid department');
  const result = await pool.query(
    \`update public.faculty set name=$1, designation=$2, email=$3, phone=$4, room=$5, department_id=$6 where id=$7\`,
    [name, designation, email, phone, room, departmentId, req.params.id]
  );
  if (!result.rowCount) throw new ApiError(404, 'Faculty not found');
  res.json({ ok: true });
});

router.delete('/faculty/:id', async (req, res) => {
  if (req.user.role !== 'admin') throw new ApiError(403, 'Forbidden');
  if (!UUID.test(req.params.id)) throw new ApiError(400, 'Invalid faculty id');
  const result = await pool.query('delete from public.faculty where id=$1', [req.params.id]);
  if (!result.rowCount) throw new ApiError(404, 'Faculty not found');
  res.json({ ok: true });
});

module.exports = router;
