const router=require('express').Router();
const {pool}=require('../db');
const {ApiError}=require('../errors');
const {validateAcademicEvent}=require('../calendarValidation');
function admin(req){if(req.user?.role!=='admin')throw new ApiError(403,'Only administrators can manage calendar events');}
router.get('/',async(req,res)=>{
 const isAdmin=req.user.role==='admin';
 const from=req.query.from&&Number.isFinite(Date.parse(req.query.from))?req.query.from:new Date().toISOString();
 const to=req.query.to&&Number.isFinite(Date.parse(req.query.to))?req.query.to:null;
 const {rows}=await pool.query(`select id,title,description,category,starts_at,ends_at,is_all_day,venue,target_batch,is_published,created_at
 from academic_events where ($1::boolean or (is_published=true and (target_batch is null or $2='teacher' or target_batch=$3)))
 and starts_at >= $4::timestamptz and ($5::timestamptz is null or starts_at<$5::timestamptz)
 order by starts_at asc limit 300`,[isAdmin,req.user.role,req.user.batch||null,from,to]);
 res.json({events:rows});
});
router.post('/',async(req,res)=>{
 admin(req);const v=req.body||{};const error=validateAcademicEvent(v);if(error)throw new ApiError(400,error);
 const {title,description,category,starts_at,ends_at,is_all_day,venue,target_batch,is_published}=v;
 const {rows}=await pool.query(`insert into academic_events(title,description,category,starts_at,ends_at,is_all_day,venue,target_batch,is_published,created_by)
 values($1,$2,$3,$4,$5,$6,$7,$8,$9,$10) returning id,title,description,category,starts_at,ends_at,is_all_day,venue,target_batch,is_published,created_at`,
 [title.trim(),description?.trim()||null,category,starts_at,ends_at||null,is_all_day===true,venue?.trim()||null,target_batch?.trim()||null,is_published!==false,req.user.id]);
 res.status(201).json({event:rows[0]});
});
router.put('/:id',async(req,res)=>{
 admin(req);const v=req.body||{};const error=validateAcademicEvent(v);if(error)throw new ApiError(400,error);
 const {title,description,category,starts_at,ends_at,is_all_day,venue,target_batch,is_published}=v;
 const {rows}=await pool.query(`update academic_events set title=$2,description=$3,category=$4,starts_at=$5,ends_at=$6,is_all_day=$7,venue=$8,target_batch=$9,is_published=$10,updated_at=now()
 where id=$1 returning id,title,description,category,starts_at,ends_at,is_all_day,venue,target_batch,is_published,created_at`,
 [req.params.id,title.trim(),description?.trim()||null,category,starts_at,ends_at||null,is_all_day===true,venue?.trim()||null,target_batch?.trim()||null,is_published===true]);
 if(!rows[0])throw new ApiError(404,'Calendar event not found');res.json({event:rows[0]});
});
router.delete('/:id',async(req,res)=>{admin(req);const {rowCount}=await pool.query('delete from academic_events where id=$1',[req.params.id]);if(!rowCount)throw new ApiError(404,'Calendar event not found');res.json({deleted:true});});
module.exports=router;