const router = require('express').Router();
const multer = require('multer');
const crypto = require('node:crypto');
const path = require('node:path');
const { pool } = require('../db');
const { ApiError } = require('../errors');
const { validateResourceUpload, ALLOWED_TYPES } = require('../resourceValidation');

const upload = multer({
  storage: multer.memoryStorage(),
  limits: { fileSize: 10 * 1024 * 1024, files: 1 },
  fileFilter: (req, file, cb) => cb(null, ALLOWED_TYPES.has(file.mimetype))
});

function storageConfig() {
  const base = process.env.SUPABASE_URL?.replace(/\/+$/, '');
  const key = process.env.SUPABASE_SERVICE_ROLE_KEY;
  if (!base || !key) throw new ApiError(503, 'Resource storage is not configured');
  return { base, key };
}

async function teacherCanReview(userId, courseId, batch) {
  const { rows } = await pool.query(
    `select exists (
       select 1 from course_assignments
        where teacher_id=$1 and course_id=$2 and role='course_teacher'
          and ($3::text is null or batch=$3)
       union all
       select 1 from course_final_part_assignments
        where teacher_id=$1 and course_id=$2 and ($3::text is null or batch=$3)
       union all
       select 1 from course_component_assignments
        where teacher_id=$1 and course_id=$2 and ($3::text is null or batch=$3)
     ) as allowed`,
    [userId, courseId, batch || null]
  );
  return rows[0]?.allowed === true;
}

router.get('/courses', async (req, res) => {
  let query;
  if (req.user.role === 'admin') {
    query = pool.query(
      `select id, code, title, semester_no, course_type
         from courses where is_active=true order by semester_no, code`
    );
  } else if (req.user.role === 'student') {
    query = pool.query(
      `select distinct c.id, c.code, c.title, c.semester_no, c.course_type
         from enrollments e join courses c on c.id=e.course_id
        where e.student_id=$1 and c.is_active=true order by c.semester_no, c.code`,
      [req.user.id]
    );
  } else {
    query = pool.query(
      `select distinct c.id, c.code, c.title, c.semester_no, c.course_type
         from courses c
        where c.is_active=true and (
          exists(select 1 from course_assignments a where a.course_id=c.id and a.teacher_id=$1)
          or exists(select 1 from course_final_part_assignments a where a.course_id=c.id and a.teacher_id=$1)
          or exists(select 1 from course_component_assignments a where a.course_id=c.id and a.teacher_id=$1)
        ) order by c.semester_no, c.code`,
      [req.user.id]
    );
  }
  res.json({ courses: query.rows });
});

router.get('/', async (req, res) => {
  const values = [req.user.id, req.user.role, req.user.batch || null];
  const clauses = [
    `($2='admin' or (r.status='approved') or
      (r.uploaded_by=$1 and r.status='pending') or
      ($2='teacher' and r.status='pending' and (
        exists(select 1 from course_assignments a where a.teacher_id=$1 and a.course_id=r.course_id and a.role='course_teacher' and (r.batch is null or a.batch=r.batch))
        or exists(select 1 from course_final_part_assignments a where a.teacher_id=$1 and a.course_id=r.course_id and (r.batch is null or a.batch=r.batch))
        or exists(select 1 from course_component_assignments a where a.teacher_id=$1 and a.course_id=r.course_id and (r.batch is null or a.batch=r.batch))
      )))`
  ];
  if (req.user.role === 'student') clauses.push('(r.batch is null or r.batch=$3)');
  if (req.query.course_id) { values.push(req.query.course_id); clauses.push(`r.course_id=$${values.length}`); }
  if (req.query.type) { values.push(req.query.type); clauses.push(`r.resource_type=$${values.length}`); }
  if (req.query.q) { values.push(`%${String(req.query.q).slice(0,80)}%`); clauses.push(`(r.title ilike $${values.length} or c.code ilike $${values.length} or c.title ilike $${values.length})`); }
  const { rows } = await pool.query(
    `select r.id, r.title, r.course_id, c.code as course_code, c.title as course_title,
            c.semester_no, r.batch, r.academic_year, r.resource_type, r.original_filename,
            r.mime_type, r.file_size, r.status, r.created_at, u.name as uploader_name
       from study_resources r join courses c on c.id=r.course_id
       join users u on u.id=r.uploaded_by
      where ${clauses.join(' and ')}
      order by case when r.status='pending' then 0 else 1 end, r.created_at desc
      limit 100`,
    values
  );
  res.json({ resources: rows });
});

router.post('/upload', upload.single('file'), async (req, res) => {
  const file = req.file;
  if (!file) throw new ApiError(400, 'Choose a PDF, JPG, or PNG file');
  const { title, resource_type: resourceType, course_id: courseId, batch, academic_year: year, share_permission: sharePermission } = req.body || {};
  const validation = validateResourceUpload({
    title, resourceType, mimeType: file.mimetype, size: file.size, sharePermission, buffer: file.buffer
  });
  if (validation) throw new ApiError(400, validation);
  if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(courseId || '')) {
    throw new ApiError(400, 'Select a valid course');
  }
  const course = (await pool.query(
    'select id, department_id from courses where id=$1 and is_active=true', [courseId]
  )).rows[0];
  if (!course) throw new ApiError(404, 'Course not found');
  if (req.user.role === 'student') {
    const enrolled = await pool.query(
      'select 1 from enrollments where student_id=$1 and course_id=$2 limit 1',
      [req.user.id, courseId]
    );
    if (!enrolled.rows[0]) throw new ApiError(403, 'You can only upload resources for courses you are enrolled in');
  }
  if (req.user.departmentId && course.department_id !== req.user.departmentId) {
    throw new ApiError(403, 'You can only upload resources for your department');
  }
  const targetBatch = req.user.role === 'student' ? req.user.batch : (batch?.trim() || null);
  if (req.user.role === 'teacher' && !(await teacherCanReview(req.user.id, courseId, targetBatch))) {
    throw new ApiError(403, 'You are not assigned to this course and batch');
  }
  const parsedYear = year ? Number(year) : null;
  if (parsedYear != null && (!Number.isInteger(parsedYear) || parsedYear < 2000 || parsedYear > 2100)) {
    throw new ApiError(400, 'Invalid academic year');
  }

  const { base, key } = storageConfig();
  const ext = path.extname(file.originalname).toLowerCase() || (file.mimetype === 'application/pdf' ? '.pdf' : file.mimetype === 'image/png' ? '.png' : '.jpg');
  const storagePath = `${courseId}/${crypto.randomUUID()}${ext}`;
  const uploadResponse = await fetch(`${base}/storage/v1/object/campus-resources/${storagePath}`, {
    method: 'POST',
    headers: { apikey: key, Authorization: `Bearer ${key}`, 'Content-Type': file.mimetype, 'x-upsert': 'false' },
    body: file.buffer
  });
  if (!uploadResponse.ok) {
    console.error('Supabase resource upload failed:', uploadResponse.status, await uploadResponse.text());
    throw new ApiError(502, 'Could not store the resource file');
  }

  try {
    const { rows } = await pool.query(
      `insert into study_resources
        (title,course_id,batch,academic_year,resource_type,storage_path,original_filename,mime_type,file_size,uploaded_by)
       values ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10)
       returning id,title,course_id,batch,academic_year,resource_type,status,created_at`,
      [title.trim(), courseId, targetBatch, parsedYear, resourceType, storagePath,
        path.basename(file.originalname).slice(0,180), file.mimetype, file.size, req.user.id]
    );
    res.status(201).json({ resource: rows[0], message: 'Uploaded for review' });
  } catch (error) {
    await fetch(`${base}/storage/v1/object/campus-resources/${storagePath}`, {
      method: 'DELETE', headers: { apikey: key, Authorization: `Bearer ${key}` }
    }).catch(() => {});
    throw error;
  }
});

router.patch('/:id/review', async (req, res) => {
  const { status, review_note: note } = req.body || {};
  if (!['approved', 'rejected'].includes(status)) throw new ApiError(400, 'Choose approve or reject');
  const resource = (await pool.query(
    'select id, course_id, batch, status from study_resources where id=$1', [req.params.id]
  )).rows[0];
  if (!resource) throw new ApiError(404, 'Resource not found');
  if (resource.status !== 'pending') throw new ApiError(409, 'Only pending resources can be reviewed');
  if (req.user.role !== 'admin' &&
      !(req.user.role === 'teacher' && await teacherCanReview(req.user.id, resource.course_id, resource.batch))) {
    throw new ApiError(403, 'You are not allowed to review this resource');
  }
  const { rows } = await pool.query(
    `update study_resources set status=$2, reviewed_by=$3, review_note=$4, reviewed_at=now()
      where id=$1 and status='pending'
      returning id,status,review_note,reviewed_at`,
    [req.params.id, status, req.user.id, typeof note === 'string' ? note.trim().slice(0,500) : null]
  );
  if (!rows[0]) throw new ApiError(409, 'Resource was already reviewed');
  res.json({ resource: rows[0] });
});

router.get('/:id/file', async (req, res) => {
  const resource = (await pool.query(
    'select id,storage_path,original_filename,mime_type,status,course_id,batch from study_resources where id=$1',
    [req.params.id]
  )).rows[0];
  if (!resource) throw new ApiError(404, 'Resource not found');
  if (resource.status !== 'approved') {
    const canReview = req.user.role === 'admin' ||
      (req.user.role === 'teacher' && resource.status === 'pending' &&
       await teacherCanReview(req.user.id, resource.course_id, resource.batch)) ||
      resource.uploaded_by === req.user.id;
    if (!canReview) throw new ApiError(403, 'Resource is not available');
  }
  if (req.user.role === 'student' && resource.batch && resource.batch !== req.user.batch) {
    throw new ApiError(404, 'Resource not found');
  }
  const { base, key } = storageConfig();
  const response = await fetch(`${base}/storage/v1/object/campus-resources/${resource.storage_path}`, {
    headers: { apikey: key, Authorization: `Bearer ${key}` }
  });
  if (!response.ok) throw new ApiError(502, 'Could not retrieve the resource file');
  res.setHeader('Content-Type', resource.mime_type);
  res.setHeader('Content-Disposition', `attachment; filename="${resource.original_filename.replace(/["\\\\]/g, '')}"`);
  res.setHeader('Cache-Control', 'private, no-store');
  res.send(Buffer.from(await response.arrayBuffer()));
});

module.exports = router;
