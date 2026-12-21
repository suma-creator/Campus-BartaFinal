-- Store one FCM registration token per app installation.
-- Tokens are managed only by the authenticated Express API.
create table if not exists public.push_device_tokens (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.users(id) on delete cascade,
  token text not null unique check (char_length(token) between 20 and 4096),
  platform text not null default 'android' check (platform in ('android','ios')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists push_device_tokens_user_idx
  on public.push_device_tokens(user_id);

alter table public.push_device_tokens enable row level security;
revoke all on public.push_device_tokens from anon, authenticated;
