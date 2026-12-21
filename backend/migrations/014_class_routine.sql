-- Class timetable storage. API access is mediated by the authenticated Express backend.
create table if not exists public.class_routine_entries (
  id uuid primary key default gen_random_uuid(),
  department_id uuid not null references public.departments(id) on delete cascade,
  batch text not null check (length(btrim(batch)) between 2 and 30),
  day_of_week smallint not null check (day_of_week between 0 and 4),
  starts_at time not null,
  ends_at time not null,
  course_code text not null check (length(btrim(course_code)) between 2 and 40),
  teacher_initials text,
  teacher_id uuid references public.users(id) on delete set null,
  room text,
  effective_from date not null default date '2026-11-30',
  effective_until date,
  is_active boolean not null default true,
  created_by uuid references public.users(id) on delete set null,
  updated_by uuid references public.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint class_routine_valid_time check (ends_at > starts_at),
  constraint class_routine_valid_dates check (effective_until is null or effective_until >= effective_from)
);
create index if not exists class_routine_batch_day_idx
  on public.class_routine_entries(department_id, batch, day_of_week, starts_at)
  where is_active = true;
create index if not exists class_routine_teacher_idx
  on public.class_routine_entries(teacher_id, day_of_week, starts_at)
  where is_active = true and teacher_id is not null;
alter table public.class_routine_entries enable row level security;
