-- Academic calendar events managed by the university administration.
create table if not exists public.academic_calendar_events (
  id uuid primary key default gen_random_uuid(),
  title text not null check (length(btrim(title)) between 2 and 160),
  description text,
  event_type text not null default 'academic' check (event_type in ('academic','exam','admission','registration','holiday','other')),
  starts_on date not null,
  ends_on date not null,
  all_day boolean not null default true,
  location text,
  is_published boolean not null default true,
  is_active boolean not null default true,
  created_by uuid references public.users(id) on delete set null,
  updated_by uuid references public.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint academic_calendar_valid_dates check (ends_on >= starts_on)
);
create index if not exists academic_calendar_dates_idx on public.academic_calendar_events(starts_on, ends_on) where is_active=true and is_published=true;
alter table public.academic_calendar_events enable row level security;
