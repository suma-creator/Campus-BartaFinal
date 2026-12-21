-- Teacher-created assignments and private student submissions.
create table if not exists public.course_assignments_work (
  id uuid primary key default gen_random_uuid(),
  course_id uuid not null references public.courses(id),
  batch text not null,
  teacher_id uuid not null references public.users(id),
  title text not null check (char_length(title) between 3 and 160),
  instructions text not null default '',
  file_name text,
  mime_type text,
  file_data bytea,
  deadline timestamptz not null,
  reminder_sent_at timestamptz,
  published_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  check (file_data is null or octet_length(file_data) <= 10485760)
);
create index if not exists course_assignments_work_course_idx
  on public.course_assignments_work(course_id,batch,deadline desc);
create table if not exists public.assignment_submissions (
  id uuid primary key default gen_random_uuid(),
  assignment_id uuid not null references public.course_assignments_work(id) on delete cascade,
  student_id uuid not null references public.users(id),
  file_name text not null,
  mime_type text not null,
  file_data bytea not null,
  submitted_at timestamptz not null default now(),
  unique (assignment_id,student_id),
  check (octet_length(file_data) <= 10485760)
);
create index if not exists assignment_submissions_student_idx
  on public.assignment_submissions(student_id,submitted_at desc);
