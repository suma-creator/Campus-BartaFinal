const express = require('express');
const multer = require('multer');
const crypto = require('crypto');
const { pool } = require('../db');
const { ApiError } = require('../errors');
const { requireRole } = require('../auth');

const router = express.Router();
const upload = multer({ storage: multer.memoryStorage(), limits: { fileSize: 50 * 1024 * 1024, files: 1 } });
const types = ['question_paper','lecture_note','slide','lab_manual','assignment','reference'];
const clean = (v,n=200) => typeof v === 'string' ? v.trim().slice(0,n) : '';
const isUuid = v => /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(String(v));
const detectedMime = file => {
 if (!file?.buffer?.length) return null;
 const b = file.buffer, name = String(file.originalname || '').toLowerCase();
 // PDF readers permit the header to appear within the first 1024 bytes.
 const pdfHeader = b.subarray(0, Math.min(b.length, 1024)).toString('latin1').match(/%PDF-[0-9]\.[0-9]/);
 if (pdfHeader) return name.endsWith('.pdf') ? 'application/pdf' : null;
 if (b.length >= 3 && b[0]===0xff && b[1]===0xd8 && b[2]===0xff) return /\.jpe?g$/.test(name) ? 'image/jpeg' : null;
 if (b.subarray(0,8).equals(Buffer.from([137,80,78,71,13,10,26,10]))) return name.endsWith('.png') ? 'image/png' : null;
 if (b.subarray(0,4).toString('ascii')==='RIFF' && b.subarray(8,12).toString('ascii')==='WEBP') return name.endsWith('.webp') ? 'image/webp' : null;
 return null;
};

router.get('/', async (req,res) => {
 const admin=req.user.role==='admin', teacher=req.user.role==='teacher';
 const search=clean(req.query.search,100), type=clean(req.query.type,30), semester=Number(req.query.semester)||null, year=Number(req.query.year)||null;
 if(type && type!=='all' && !types.includes(type)) throw new ApiError(400,'Invalid resource type');
 const {rows}=await pool.query(
  `select id,title,description,resource_type,department_id,semester,course_code,course_title,academic_year,exam_type,file_name,mime_type,file_size,external_url,status,uploaded_by,created_at
   from question_resources
   where (status='approved' or $1::boolean or ($2::boolean and (uploaded_by=$3 or exists (select 1 from courses c join course_assignments a on a.course_id=c.id where upper(c.code)=upper(question_resources.course_code) and a.teacher_id=$3))))
   and ($4::text='' or resource_type=$4) and ($5::int is null or semester=$5) and ($6::int is null or academic_year=$6)
   and ($7::text='' or title ilike '%'||$7||'%' or course_code ilike '%'||$7||'%' or course_title ilike '%'||$7||'%' or description ilike '%'||$7||'%')
   order by case when status='pending' then 0 else 1 end,created_at desc limit 200`,
  [admin,teacher,req.user.id,type==='all'?'':type,semester,year,search]);
 res.json({resources:rows});
});

router.post('/', upload.single('file'), async(req,res)=>{
 const title=clean(req.body.title), resourceType=clean(req.body.resource_type,30), externalUrl=clean(req.body.external_url,1500);
 const permission=req.body.permission_confirmed==='true';
 if(title.length<3 || !types.includes(resourceType) || !permission) throw new ApiError(400,'Title, resource type and sharing permission confirmation are required');
 if(!req.file && !/^https?:\/\//i.test(externalUrl)) throw new ApiError(400,'Upload a PDF/image or provide a valid reference link');
 const mimeType = req.file ? detectedMime(req.file) : null;
 if(req.file && !mimeType) throw new ApiError(400,'File content does not match a supported PDF, JPG, PNG or WEBP file. Please choose the original file.');

 const data=req.file?.buffer||null, hash=data?crypto.createHash('sha256').update(data).digest('hex'):null;
 if(hash){const dup=await pool.query('select id,title from question_resources where sha256=$1 and status <> $2 limit 1',[hash,'rejected']);if(dup.rows.length)throw new ApiError(409,'Duplicate file already exists. Please check the existing resource.');}
 const {rows}=await pool.query(
  `insert into question_resources(title,description,resource_type,department_id,semester,course_code,course_title,academic_year,exam_type,file_name,mime_type,file_size,file_data,external_url,sha256,uploaded_by,permission_confirmed,status,reviewed_by,reviewed_at)
   values($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,true,$17,$18,case when $17='approved' then now() else null end)
   returning id,title,status,created_at`,
  [title,clean(req.body.description,3000)||null,resourceType,isUuid(req.body.department_id)?req.body.department_id:null,Number(req.body.semester)||null,clean(req.body.course_code,30)||null,clean(req.body.course_title,200)||null,Number(req.body.academic_year)||null,clean(req.body.exam_type,50)||null,req.file?.originalname||null,mimeType||null,req.file?.size||null,data,req.file?null:externalUrl,hash,req.user.id,req.user.role==='admin'?'approved':'pending',req.user.role==='admin'?req.user.id:null]);
 await pool.query('insert into audit_logs(actor_id,action,entity,entity_id,new_value) values($1,$2,$3,$4,$5)',[req.user.id,req.user.role==='admin'?'question_resource.admin_publish':'question_resource.upload','question_resource',rows[0].id,JSON.stringify({title:rows[0].title,status:rows[0].status})]);
 res.status(201).json({resource:rows[0]});
});

router.get('/:id/file',async(req,res)=>{
 if(!isUuid(req.params.id))throw new ApiError(400,'Invalid resource ID');
 const admin=req.user.role==='admin',teacher=req.user.role==='teacher';
 const {rows}=await pool.query('select file_name,mime_type,file_data,status,uploaded_by from question_resources where id=$1',[req.params.id]);
 const f=rows[0]; if(!f || (!admin && f.status!=='approved' && !(teacher && f.uploaded_by===req.user.id)))throw new ApiError(404,'Resource not found');
 if(!f.file_data)throw new ApiError(404,'This resource is an external link');
 res.setHeader('Content-Type',f.mime_type||'application/octet-stream');
 res.setHeader('Content-Disposition',`inline; filename="${String(f.file_name||'resource').replace(/["\\r\\n]/g,'_')}"`);
 res.send(f.file_data);
});

router.post('/:id/review',requireRole('teacher','admin'),async(req,res)=>{
 if(!isUuid(req.params.id))throw new ApiError(400,'Invalid resource ID');
 const status=req.body.status, note=clean(req.body.review_note,1000);
 if(!['approved','rejected'].includes(status))throw new ApiError(400,'Review status must be approved or rejected');
 if(req.user.role==='teacher'){
  const check=await pool.query(`select 1 from question_resources r join courses c on upper(c.code)=upper(r.course_code)
    join course_assignments a on a.course_id=c.id and a.teacher_id=$1 where r.id=$2 limit 1`,[req.user.id,req.params.id]);
  if(!check.rows.length)throw new ApiError(403,'Teachers can review resources only for their assigned courses');
 }
 const previous=await pool.query('select id,title,status from question_resources where id=$1',[req.params.id]);
 if(!previous.rows.length)throw new ApiError(404,'Resource not found');
 const {rows}=await pool.query('update question_resources set status=$1,reviewed_by=$2,reviewed_at=now(),review_note=$3,updated_at=now() where id=$4 returning id,status',[status,req.user.id,note||null,req.params.id]);
 await pool.query('insert into audit_logs(actor_id,action,entity,entity_id,old_value,new_value) values($1,$2,$3,$4,$5,$6)',[req.user.id,'question_resource.review','question_resource',req.params.id,JSON.stringify(previous.rows[0]),JSON.stringify({status,review_note:note||null})]);
 res.json({resource:rows[0]});
});

router.post('/:id/report',async(req,res)=>{
 if(!isUuid(req.params.id))throw new ApiError(400,'Invalid resource ID');
 const reason=clean(req.body.reason,500); if(reason.length<4)throw new ApiError(400,'Please provide a report reason');
 await pool.query('insert into question_resource_reports(resource_id,reported_by,reason) values($1,$2,$3) on conflict(resource_id,reported_by) do update set reason=excluded.reason,created_at=now()',[req.params.id,req.user.id,reason]);
 res.status(201).json({ok:true});
});
module.exports=router;
