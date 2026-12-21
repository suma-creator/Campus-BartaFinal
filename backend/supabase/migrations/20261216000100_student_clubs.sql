create table if not exists public.student_clubs (
 id uuid primary key default gen_random_uuid(), name text not null unique, category text not null default 'Other',
 description text, mission text, logo_url text, faculty_advisor text, president text, contact_email text, contact_phone text,
 how_to_join text, is_published boolean not null default false, is_active boolean not null default true,
 created_by uuid references public.users(id), updated_by uuid references public.users(id),
 created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table if not exists public.student_club_events (
 id uuid primary key default gen_random_uuid(), club_id uuid not null references public.student_clubs(id) on delete cascade,
 title text not null, description text, event_date timestamptz, location text, is_published boolean not null default false,
 created_by uuid references public.users(id), created_at timestamptz not null default now()
);
create index if not exists student_clubs_visible_idx on public.student_clubs(is_published,is_active,name);
create index if not exists student_club_events_idx on public.student_club_events(club_id,event_date);
alter table public.student_clubs enable row level security;
alter table public.student_club_events enable row level security;
revoke all on public.student_clubs, public.student_club_events from anon, authenticated;
insert into public.student_clubs(name,category,is_published) values
 ('CSTU Computer Programming Club','Technology',true),('CSTU Debating Club','Academic',true),
 ('CSTU Sports Club','Sports',true),('CSTU Social Welfare Club','Social Service',true)
on conflict(name) do nothing;
