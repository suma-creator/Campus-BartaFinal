-- Student membership in published campus clubs.
create table if not exists public.student_club_memberships (
  id uuid primary key default gen_random_uuid(),
  club_id uuid not null references public.student_clubs(id) on delete cascade,
  user_id uuid not null references public.users(id) on delete cascade,
  status text not null default 'active' check (status in ('active', 'left')),
  joined_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (club_id, user_id)
);

create index if not exists student_club_memberships_user_idx
  on public.student_club_memberships(user_id, status);

alter table public.student_club_memberships enable row level security;
