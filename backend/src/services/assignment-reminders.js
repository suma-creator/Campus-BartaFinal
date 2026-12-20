const { pool } = require('../db');
const { sendToUsers } = require('./push-notifications');

let running=false;
async function sendAssignmentReminders(){
 if(running)return;
 running=true;
 let client;
 try{
  client=await pool.connect();
  const lock=await client.query('select pg_try_advisory_lock(726341920) as locked');
  if(!lock.rows[0].locked)return;
  try{
   const {rows}=await client.query(
    `select id,title,course_id,batch from public.course_assignments_work
      where reminder_sent_at is null
        and deadline>now()+interval '23 hours 45 minutes'
        and deadline<=now()+interval '24 hours'
      order by deadline`);
   for(const assignment of rows){
    const students=await client.query(
     `select u.id from public.users u join public.enrollments e on e.student_id=u.id
       where e.course_id=$1 and u.batch=$2 and u.role='student' and u.status='active'
         and u.deleted_at is null
         and not exists(select 1 from public.assignment_submissions s
                        where s.assignment_id=$3 and s.student_id=u.id)`,
     [assignment.course_id,assignment.batch,assignment.id]);
    const result=await sendToUsers(students.rows.map(x=>x.id),{
     title:'Assignment deadline in 24 hours',
     body:assignment.title+' is due within 24 hours. Submit your work in Campus Barta.'
    },{type:'assignment_reminder',id:assignment.id,screen:'assignments'});
    if(result.sent>0||students.rows.length===0){
     await client.query('update public.course_assignments_work set reminder_sent_at=now() where id=$1 and reminder_sent_at is null',[assignment.id]);
    }
   }
  }finally{await client.query('select pg_advisory_unlock(726341920)');}
 }catch(error){console.error('Assignment reminder job failed:',error.message);}
 finally{if(client)client.release();running=false;}
}
module.exports={sendAssignmentReminders};
