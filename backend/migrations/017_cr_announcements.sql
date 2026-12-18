-- CR representatives are explicitly appointed by an administrator.
create table if not exists public.cr_representatives (
  user_id uuid primary key references public.users(id) on delete cascade,
  approved_by uuid not null references public.users(id),
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);
create table if not exists public.cr_announcements (
  id uuid primary key default gen_random_uuid(),
  created_by uuid not null references public.users(id),
  title varchar(160) not null,
  body text not null,
  status varchar(12) not null default 'pending' check (status in ('pending','published','rejected')),
  reviewed_by uuid references public.users(id),
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (char_length(btrim(title)) >= 3),
  check (char_length(btrim(body)) >= 1)
);
create index if not exists cr_announcements_status_created_idx on public.cr_announcements(status, created_at desc);
create index if not exists cr_announcements_author_idx on public.cr_announcements(created_by, created_at desc);
alter table public.cr_representatives enable row level security;
alter table public.cr_announcements enable row level security;
revoke all on public.cr_representatives, public.cr_announcements from anon, authenticated;
