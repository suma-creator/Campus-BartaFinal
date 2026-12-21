const { pool } = require('../db');

let messaging = null;
let initializationAttempted = false;

function getMessaging() {
  if (messaging) return messaging;
  if (initializationAttempted) return null;
  initializationAttempted = true;

  const raw = process.env.FIREBASE_SERVICE_ACCOUNT_JSON;
  if (!raw) {
    console.warn('FCM is disabled: FIREBASE_SERVICE_ACCOUNT_JSON is not configured.');
    return null;
  }

  try {
    const serviceAccount = JSON.parse(raw);
    if (serviceAccount.private_key) {
      serviceAccount.private_key = serviceAccount.private_key.replace(/\\n/g, '\n');
    }
    const { initializeApp, cert, getApps } = require('firebase-admin/app');
    const { getMessaging } = require('firebase-admin/messaging');
    const app = getApps().length
      ? getApps()[0]
      : initializeApp({ credential: cert(serviceAccount) });
    messaging = getMessaging(app);
    return messaging;
  } catch (error) {
    console.error('Firebase Admin initialization failed:', error.message);
    return null;
  }
}

async function sendToUsers(userIds, notification, data = {}) {
  const uniqueIds = [...new Set((userIds || []).filter(Boolean))];
  if (!uniqueIds.length) return { sent: 0, skipped: 0 };

  const client = getMessaging();
  if (!client) return { sent: 0, skipped: uniqueIds.length };

  try {
    const { rows } = await pool.query(
      'select token from public.push_device_tokens where user_id = any($1::uuid[])',
      [uniqueIds]
    );
    const tokens = [...new Set(rows.map((row) => row.token).filter(Boolean))];
    if (!tokens.length) return { sent: 0, skipped: uniqueIds.length };

    let sent = 0;
    const invalidTokens = [];
    for (let i = 0; i < tokens.length; i += 500) {
      const batch = tokens.slice(i, i + 500);
      const result = await client.sendEachForMulticast({
        tokens: batch,
        notification: {
          title: String(notification.title || 'Campus Barta').slice(0, 120),
          body: String(notification.body || '').slice(0, 240),
        },
        data: Object.fromEntries(
          Object.entries(data).map(([key, value]) => [key, String(value)]),
        ),
        android: { priority: 'high', notification: { channelId: 'campus_barta_updates' } },
      });
      sent += result.successCount;
      result.responses.forEach((response, index) => {
        const code = response.error?.code;
        if (code === 'messaging/registration-token-not-registered' ||
            code === 'messaging/invalid-registration-token') {
          invalidTokens.push(batch[index]);
        }
      });
    }

    if (invalidTokens.length) {
      await pool.query(
        'delete from public.push_device_tokens where token = any($1::text[])',
        [invalidTokens]
      );
    }
    return { sent, skipped: tokens.length - sent };
  } catch (error) {
    console.error('FCM send failed:', error.message);
    return { sent: 0, skipped: uniqueIds.length };
  }
}

async function notifyNoticeAudience(notice) {
  try {
    const conditions = {
      university: `u.status='active'`,
      department: `u.status='active' and u.department_id=$1`,
      batch: `u.status='active' and u.department_id=$1 and u.batch=$2`,
      section: `u.status='active' and u.department_id=$1 and u.batch=$2 and coalesce(u.section,'')=coalesce($3,'')`,
    };
    const where = conditions[notice.audience];
    if (!where) return;
    const params = notice.audience === 'university'
      ? []
      : notice.audience === 'department'
        ? [notice.department_id]
        : notice.audience === 'batch'
          ? [notice.department_id, notice.batch]
          : [notice.department_id, notice.batch, notice.section];
    const { rows } = await pool.query(
      `select u.id from public.users u where ${where} and u.deleted_at is null`,
      params
    );
    await sendToUsers(rows.map((row) => row.id), {
      title: 'New official notice',
      body: 'A new official notice is available. Open Campus Barta to read it.',
    }, { type: 'notice', id: notice.id, screen: 'notices' });
  } catch (error) {
    console.error('Notice push targeting failed:', error.message);
  }
}

async function notifyCrBatch({ departmentId, batch, section, title, body, id }) {
  try {
    const { rows } = await pool.query(
      `select id from public.users
        where role='student' and status='active' and deleted_at is null
          and department_id=$1 and batch=$2
          and coalesce(section,'')=coalesce($3,'')`,
      [departmentId, batch, section || null]
    );
    await sendToUsers(rows.map((row) => row.id), {
      title: 'New class update',
      body: 'A new class update is available. Open Campus Barta to read it.',
    }, {
      type: 'cr_announcement', id, screen: 'class_updates',
    });
  } catch (error) {
    console.error('CR announcement push targeting failed:', error.message);
  }
}


async function notifyAssignmentAudience(assignmentId) {
  try {
    const { rows } = await pool.query(
      `select w.id,w.title,w.course_id,w.batch,c.code
         from public.course_assignments_work w
         join public.courses c on c.id=w.course_id
        where w.id=$1`, [assignmentId]
    );
    const assignment=rows[0];
    if (!assignment) return;
    const students=await pool.query(
      `select u.id from public.users u
         join public.enrollments e on e.student_id=u.id
        where e.course_id=$1 and u.batch=$2 and u.role='student'
          and u.status='active' and u.deleted_at is null`,
      [assignment.course_id,assignment.batch]
    );
    await sendToUsers(students.rows.map(row=>row.id),{
      title:'New assignment: '+assignment.code,
      body:assignment.title+' has been published. Open Campus Barta to view and submit.'
    },{type:'assignment',id:assignment.id,screen:'assignments'});
  } catch(error) {
    console.error('Assignment push targeting failed:',error.message);
  }
}

module.exports = { notifyNoticeAudience, notifyCrBatch, notifyAssignmentAudience, sendToUsers };