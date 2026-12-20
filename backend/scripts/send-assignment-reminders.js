const { pool } = require('../src/db');
const { sendToUsers } = require('../src/services/push-notifications');

async function main() {
 const { rows } = await pool.query(
  `select w.id,w.title,w.course_id,w.batch
     from public.course_assignments_work w
    where w.reminder_sent_at is null
      and w.deadline > now() + interval '23 hours 45 minutes'
      and w.deadline <= now() + interval '24 hours'
    order by w.deadline`);
 for (const item of rows) {
  const students=await pool.query(
   `select u.id from public.users u join public.enrollments e on e.student_id=u.id
     where e.course_id=$1 and u.batch=$2 and u.role='student' and u.status='active'
       and u.deleted_at is null
       and not exists(select 1 from public.assignment_submissions s
                      where s.assignment_id=$3 and s.student_id=u.id)`,
   [item.course_id,item.batch,item.id]);
  const result=await sendToUsers(students.rows.map(x=>x.id),{
   title:'Assignment deadline in 24 hours',
   body:item.title+' is due within 24 hours. Submit your work in Campus Barta.'
  },{type:'assignment_reminder',id:item.id,screen:'assignments'});
  // Mark only after the send attempt; if FCM is not configured, the helper reports skipped.
  if(result.sent>0 || students.rows.length===0) {
   await pool.query('update public.course_assignments_work set reminder_sent_at=now() where id=$1 and reminder_sent_at is null',[item.id]);
  }
 }
}
main().then(()=>pool.end()).catch(async error=>{console.error(error);await pool.end();process.exitCode=1;});
