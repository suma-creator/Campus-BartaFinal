# Campus Barta

Android campus application for Chandpur Science and Technology University (CSTU).

## Product direction

Build a real, deployable application using real CSTU-approved academic data. Do not use fabricated student identities or marks in production. Development fixtures must be clearly labelled and isolated from production data.

## Architecture

- Mobile: Flutter / Dart (Android first)
- API: Node.js + Express REST API
- Database: Supabase PostgreSQL
- Hosting: Render
- Mobile-to-server communication: HTTPS REST API only. Flutter must never connect directly to PostgreSQL.
- Authentication: administrator-created accounts, unique university login ID, university email, one-time password setup link, bcrypt password hashes, expiring JWT sessions.
- Roles: Student, Teacher, Administrator/Controller of Examination, Class Representative, and Club Representative (special student role).
- Branding: amber-orange #E8A835, charcoal #231F20, gray #808184, white. Bangla and English; light/dark/system themes.

## Source of truth

The approved proposal and updated screen-design PDF define product requirements and screen behavior. University-approved curriculum, course assignments, student roster, faculty, routine, notices and grading/attendance rules are the source of real data. Never invent official records.

## Result rules to implement and verify

### Theory courses
- Part A: 105
- Part B: 105
- Attendance: 30
- CT-1..CT-4: 20 each; add the best three (do not average): maximum 60
- Total: 300
- Score out of 100 = total / 3, then apply the approved grading scale.

### Sessional courses
- Assignment/Lab Report 30; Lab Test 30; Presentation 30; Attendance 30; Lab Quiz 30; Lab Final 120; Viva 30.
- Total: 300; normalized score = total / 3.
- This scheme must be checked against the official course curriculum before production use.

### Result workflow
Admin assigns course teacher and examiner, with explicit component permissions. Teachers upload only their assigned components. Excel imports require preview and row-level validation. Each side submits and locks; admin reviews, publishes, and authorizes corrections with reasons. Students see only their own published results. Every change is audited.

### Attendance source-of-truth decision
Attendance is recorded per class in the attendance module and converted using the university-approved attendance scale. Do not also accept independently entered attendance marks unless the university explicitly approves that workflow. Confirm the scale and academic rules before production.

## 30-day delivery roadmap

1. **Days 1–2 — Repository and baseline:** establish this monorepo, inspect and consolidate existing Flutter and API work, document environment variables, add CI checks, verify no secrets are committed.
2. **Days 3–4 — Real-data governance:** confirm authorized data owner, obtain approved anonymized/limited test dataset and production import files, map student IDs, batches, sections, courses, credits and semesters; define access and retention.
3. **Days 5–7 — Database foundation:** reconcile migrations with the approved proposal, add constraints/indexes/foreign keys, separate development and production Supabase projects, backup/restore test, seed only clearly labelled development fixtures.
4. **Days 8–10 — Authentication and accounts:** admin-created accounts, CSV import with validation, login by login ID or university email, invitation email and one-time password setup, disabled/invited/active states, session expiry and role checks.
5. **Days 11–14 — Results vertical slice:** course assignments and component permissions, theory/sessional rules, Excel template generation/import, preview/errors, draft/submission locks, admin preview/publish/correction, audit trail, student result and PDF marksheet.
6. **Days 15–16 — Attendance:** teacher class register for assigned courses, student read-only attendance, approved conversion scale, result integration and audit history.
7. **Days 17–19 — Student academic experience:** real personalized routine, academic calendar, notices and CR announcements, offline cache for permitted read-only content.
8. **Days 20–21 — Directory and campus information:** department/faculty/office directory, contact details and map locations from approved sources.
9. **Days 22–23 — Assignments and learning resources:** batch/section/course-targeted assignments; question papers/resources upload, moderation, search, bookmark and report workflow.
10. **Days 24–25 — Counselling and clubs:** private counselling appointment requests; club profiles/events managed by Club Representatives with admin approval.
11. **Day 26 — Notifications and bilingual UX:** push notifications without marks or sensitive data, Bangla/English localization, theme persistence and accessibility checks.
12. **Days 27–28 — Security and quality:** API authorization tests, student data isolation, upload validation, rate limits, dependency audit, Flutter analyze/tests, backend unit/integration tests, performance and backup restore.
13. **Day 29 — Staging deployment:** deploy API to Render, connect staging Supabase, configure Android production-like build, smoke-test real approved data and monitor logs.
14. **Day 30 — Controlled pilot:** release to a small authorized student/teacher group, collect feedback, fix critical issues, document known limitations and prepare signed APK/release checklist.

## Release gates

- Never upload .env, database URLs, service-role keys, JWT secrets, email credentials or personal student data to GitHub.
- Never run destructive seed scripts against production.
- Real data is imported only with university authorization and a reviewed mapping; keep an import log and backup.
- Students must never access another student's results, marksheet, attendance or private counselling request.
- Do not publish a result until required teacher/examiner submissions and admin approval are complete.
- A feature is not complete until API, database, Flutter UI, validation, authorization and tests work together.

## Current repository status

This repository was initially empty. Existing Flutter and backend code currently live in separate repositories and must be reviewed and consolidated before this roadmap can be treated as an implementation baseline.
