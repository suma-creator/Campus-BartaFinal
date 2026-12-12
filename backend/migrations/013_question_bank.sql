-- Question Bank and Study Resource Library.
-- Files are stored in a private Supabase Storage bucket; only the API service role accesses it.
create table if not exists study_resources (
  id uuid primary key default gen_random_uuid(),
  title text not null check (char_length(btrim(title)) between 3 and 180),
  course_id uuid not null references courses(id),
  batch text,
  academic_year integer check (academic_year between 2000 and 2100),
  resource_type text not null check (resource_type in
    ('previous_question','lecture_note','slides','lab_manual','assignment','reference')),
  storage_path text not null unique,
  original_filename text not null,
  mime_type text not null check (mime_type in ('application/pdf','image/jpeg','image/png')),
  file_size integer not null check (file_size between 1 and 10485760),
  status text not null default 'pending' check (status in ('pending','approved','rejected')),
  uploaded_by uuid not null references users(id),
  reviewed_by uuid references users(id),
  review_note text,
  created_at timestamptz not null default now(),
  reviewed_at timestamptz
);
create index if not exists study_resources_feed_idx
  on study_resources (status, course_id, resource_type, created_at desc);
create index if not exists study_resources_uploader_idx
  on study_resources (uploaded_by, created_at desc);

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('campus-resources', 'campus-resources', false, 10485760,
        array['application/pdf','image/jpeg','image/png'])
on conflict (id) do update
set public = false, file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;
