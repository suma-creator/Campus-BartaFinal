const express = require('express');
const multer = require('multer');
const { pool, withTx } = require('../db');
const { ApiError } = require('../errors');
const { requireRole } = require('../auth');
const { notifyAssignmentAudience } = require('../services/push-notifications');

const router = express.Router();
const upload = multer({ storage: multer.memoryStorage(), limits: { fileSize: 10 * 1024 * 1024, files: 1 } });
const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
const clean = (v, n=3000) => typeof v === 'string' ? v.trim().slice(0,n) : '';
const allowed = new Map([
 ['.pdf','application/pdf'], ['.doc','application/msword'],
 ['.docx','application/vnd.openxmlformats-officedocument.wordprocessingml.document'],
 ['.jpg','image/jpeg'], ['.jpeg','image/jpeg'], ['.png','image/png']
]);
function validateFile(file) {
 if (!file) throw new ApiError(400,'Please attach a PDF, DOC, DOCX, JPG or PNG file');
 const name = String(file.originalname || '').replace(/[\\/\r\n"]/g,'_').slice(0,180);
 const ext = name.toLowerCase().match(/\.[^.]+$/)?.[0];
 const mime = allowed.get(ext);
 if (!mime) throw new ApiError(400,'Supported files: PDF, DOC, DOCX, JPG and PNG');
 const b=file.buffer;
 const valid = mime==='application/pdf' ? b.subarray(0,5).toString()==='%PDF-' :
   mime==='image/jpeg' ? b[0]===0xff && b[1]===0xd8 && b[2]===0xff :
   mime==='image/png' ? b.subarray(0,8).equals(Buffer.from([137,80,78,71,13,10,26,10])) :
   mime==='application/msword' ? b.subarray(0,8).toString('hex')==='d0cf11e0a1b11ae1' :
   b.subarray(0,2).toString()==='PK';
 if (!valid) throw new ApiError(400,'File content does not match its extension');
 return { name, mime };
}
router.get('/teacher/courses', requireRole('teacher'), async (req,res) => {
 const {rows}=await pool.query(
  `select c.id as course_id,c.code,c.title,a.batch
     from course_assignments a join courses c on c.id=a.course_id
    where a.teacher_id=$1 and a.role='course_teacher' and c.is_active=true
    order by c.semester_no,c.code`,[req.user.id]);
 res.json({courses:rows});
});
router.post('/', requireRole('teacher'), upload.single('file'), async(req,res) => {
 const courseId=clean(req.body.course_id,50), batch=clean(req.body.batch,30);
 const title=clean(req.body.title,160), instructions=clean(req.body.instructions,3000);
 const deadline=new Date(req.body.deadline);
 if(!uuid.test(courseId)||!batch||title.length<3||!Number.isFinite(deadline.getTime())||deadline<=new Date())
  throw new ApiError(400,'Course, batch, title and a future deadline are required');
 const f=req.file?validateFile(req.file):null;
 const auth=await pool.query(
  `select 1 from course_assignments where course_id=$1 and batch=$2
    and teacher_id=$3 and role='course_teacher' limit 1`,[courseId,batch,req.user.id]);
 if(!auth.rowCount) throw new ApiError(403,'You can publish assignments only for your assigned courses');
 const {rows}=await pool.query(
  `insert into course_assignments_work(course_id,batch,teacher_id,title,instructions,file_name,mime_type,file_data,deadline)
   values($1,$2,$3,$4,$5,$6,$7,$8,$9)
   returning id,title,instructions,file_name,deadline,published_at`,
  [courseId,batch,req.user.id,title,instructions,f?.name||null,f?.mime||null,req.file?.buffer||null,deadline]);
 void notifyAssignmentAudience(rows[0].id);
 res.status(201).json({assignment:rows[0]});
});
router.get('/teacher', requireRole('teacher'), async(req,res)=>{
 const {rows}=await pool.query(
  `select w.id,w.title,w.instructions,w.file_name,w.deadline,w.published_at,c.code,c.title as course_title,w.batch,
          count(s.id)::int as submissions
     from course_assignments_work w join courses c on c.id=w.course_id
     left join assignment_submissions s on s.assignment_id=w.id
    where w.teacher_id=$1 group by w.id,c.code,c.title order by w.created_at desc`,[req.user.id]);
 res.json({assignments:rows});
});
router.delete('/:id', requireRole('teacher'), async(req,res)=>{
 if(!uuid.test(req.params.id)) throw new ApiError(400,'Invalid assignment ID');
 await withTx(async client=>{
  const owned=await client.query(
   'select id from course_assignments_work where id=$1 and teacher_id=$2 for update',
   [req.params.id,req.user.id]);
  if(!owned.rowCount) throw new ApiError(404,'Assignment not found');
  // assignment_submissions.assignment_id uses ON DELETE CASCADE, so student files are removed atomically too.
  await client.query('delete from course_assignments_work where id=$1 and teacher_id=$2',[req.params.id,req.user.id]);
 });
 res.json({ok:true,message:'Assignment and all student submissions were permanently deleted'});
});
router.get('/student', requireRole('student'), async(req,res)=>{
 const {rows}=await pool.query(
  `select w.id,w.title,w.instructions,w.file_name,w.mime_type,w.deadline,w.published_at,c.code,c.title as course_title,
          s.id as submission_id,s.file_name as submitted_file,s.submitted_at
     from public.users u join enrollments e on e.student_id=u.id
     join course_assignments_work w on w.course_id=e.course_id and w.batch=u.batch
     join courses c on c.id=w.course_id
     left join assignment_submissions s on s.assignment_id=w.id and s.student_id=u.id
    where u.id=$1 and w.published_at<=now()
    order by w.deadline asc`,[req.user.id]);
 res.json({assignments:rows});
});
router.post('/:id/submit', requireRole('student'), upload.single('file'), async(req,res)=>{
 if(!uuid.test(req.params.id)) throw new ApiError(400,'Invalid assignment ID');
 const f=validateFile(req.file);
 const {rows}=await pool.query(
  `select w.id,w.deadline from course_assignments_work w
     join enrollments e on e.course_id=w.course_id
    where w.id=$1 and e.student_id=$2 and w.batch=(select batch from users where id=$2)
      and w.deadline>now()`,[req.params.id,req.user.id]);
 if(!rows.length) throw new ApiError(404,'Assignment unavailable or submission deadline has passed');
 const result=await pool.query(
  `insert into assignment_submissions(assignment_id,student_id,file_name,mime_type,file_data)
   values($1,$2,$3,$4,$5)
   on conflict(assignment_id,student_id) do update set file_name=excluded.file_name,
     mime_type=excluded.mime_type,file_data=excluded.file_data,submitted_at=now()
   returning id,assignment_id,file_name,submitted_at`,
  [req.params.id,req.user.id,f.name,f.mime,req.file.buffer]);
 res.status(201).json({submission:result.rows[0]});
});
router.get('/:id/file', async(req,res)=>{
 if(!uuid.test(req.params.id)) throw new ApiError(400,'Invalid assignment ID');
 const {rows}=await pool.query(
  `select w.file_name,w.mime_type,w.file_data from course_assignments_work w
    where w.id=$1 and (w.teacher_id=$2 or exists(
      select 1 from enrollments e join users u on u.id=e.student_id
       where e.course_id=w.course_id and e.student_id=$2 and u.batch=w.batch))`,
  [req.params.id,req.user.id]);
 if(!rows.length||!rows[0].file_data) throw new ApiError(404,'Assignment file not found');
 res.setHeader('Content-Type',rows[0].mime_type);
 res.setHeader('Content-Disposition',`attachment; filename="${String(rows[0].file_name).replace(/["\\r\\n]/g,'_')}"`);
 res.setHeader('Cache-Control','private, no-store'); res.send(rows[0].file_data);
});
router.get('/:id/submissions', requireRole('teacher'), async(req,res)=>{
 if(!uuid.test(req.params.id)) throw new ApiError(400,'Invalid assignment ID');
 const auth=await pool.query('select 1 from course_assignments_work where id=$1 and teacher_id=$2',[req.params.id,req.user.id]);
 if(!auth.rowCount) throw new ApiError(404,'Assignment not found');
 const {rows}=await pool.query(
  `select s.id,s.student_id,u.name,u.login_id,s.file_name,s.submitted_at
     from assignment_submissions s join users u on u.id=s.student_id
    where s.assignment_id=$1 order by s.submitted_at`,[req.params.id]);
 res.json({submissions:rows});
});
router.get('/submission/:submissionId/file', requireRole('teacher'), async(req,res)=>{
 if(!uuid.test(req.params.submissionId)) throw new ApiError(400,'Invalid submission ID');
 const {rows}=await pool.query(
  `select s.file_name,s.mime_type,s.file_data from assignment_submissions s
     join course_assignments_work w on w.id=s.assignment_id
    where s.id=$1 and w.teacher_id=$2`,[req.params.submissionId,req.user.id]);
 if(!rows.length) throw new ApiError(404,'Submission not found');
 res.setHeader('Content-Type',rows[0].mime_type);
 res.setHeader('Content-Disposition',`attachment; filename="${String(rows[0].file_name).replace(/["\\r\\n]/g,'_')}"`);
 res.setHeader('Cache-Control','private, no-store'); res.send(rows[0].file_data);
});
module.exports=router;
