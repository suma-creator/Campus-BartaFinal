create table if not exists academic_events (
 id uuid primary key default gen_random_uuid(),
 title text not null check(char_length(btrim(title)) between 3 and 160),
 description text check(description is null or char_length(description)<=5000),
 category text not null check(category in ('academic','exam','admission','holiday','event','other')),
 starts_at timestamptz not null, ends_at timestamptz,
 is_all_day boolean not null default false, venue text, target_batch text,
 is_published boolean not null default true,
 created_by uuid not null references users(id),
 created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
 check(ends_at is null or ends_at>=starts_at)
);
create index if not exists academic_events_feed_idx on academic_events(starts_at,category) where is_published=true;
create index if not exists academic_events_batch_idx on academic_events(target_batch,starts_at);