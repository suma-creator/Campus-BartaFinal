-- Campus Barta: campus-wide notices
create table if not exists notices (
  id uuid primary key default gen_random_uuid(),
  title text not null check (char_length(btrim(title)) between 3 and 160),
  body text not null check (char_length(btrim(body)) between 5 and 10000),
  category text not null check (category in ('academic','exam','admission','general')),
  target_batch text,
  is_pinned boolean not null default false,
  is_published boolean not null default true,
  created_by uuid not null references users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists notices_feed_idx
  on notices (is_published, is_pinned desc, created_at desc);
create index if not exists notices_batch_idx
  on notices (target_batch);
