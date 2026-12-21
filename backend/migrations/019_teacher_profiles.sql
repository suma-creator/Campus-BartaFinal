-- Teacher profile details are separate from protected account/role fields.
create table if not exists public.teacher_profiles (
  user_id uuid primary key references public.users(id) on delete cascade,
  phone text,
  designation text,
  office_room text,
  education text,
  research_interests text,
  office_hours text,
  updated_at timestamptz not null default now()
);
