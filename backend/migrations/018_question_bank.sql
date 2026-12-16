-- Question Bank and study resource sharing
create extension if not exists pgcrypto;
create table if not exists public.question_resources (
 id uuid primary key default gen_random_uuid(), title text not null, description text,
 resource_type text not null check(resource_type in ('question_paper','lecture_note','slide','lab_manual','assignment','reference')),
 department_id uuid references public.departments(id), semester integer check(semester between 1 and 8),
 course_code text, course_title text, academic_year integer, exam_type text,
 file_name text, mime_type text, file_size bigint, file_data bytea, external_url text, sha256 text,
 status text not null default 'pending' check(status in ('pending','approved','rejected')),
 uploaded_by uuid not null references public.users(id), reviewed_by uuid references public.users(id),
 reviewed_at timestamptz, review_note text, permission_confirmed boolean not null default false,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
 constraint question_resources_file_or_link check ((file_data is not null and external_url is null) or (file_data is null and external_url is not null))
);
create index if not exists question_resources_search_idx on public.question_resources(status,resource_type,department_id,semester,academic_year);
create index if not exists question_resources_course_idx on public.question_resources(course_code);
create index if not exists question_resources_sha_idx on public.question_resources(sha256);
create table if not exists public.question_resource_reports (
 id uuid primary key default gen_random_uuid(), resource_id uuid not null references public.question_resources(id) on delete cascade,
 reported_by uuid not null references public.users(id), reason text not null, created_at timestamptz not null default now(),
 unique(resource_id,reported_by)
);
alter table public.question_resources enable row level security;
alter table public.question_resource_reports enable row level security;
revoke all on public.question_resources,public.question_resource_reports from anon,authenticated;
