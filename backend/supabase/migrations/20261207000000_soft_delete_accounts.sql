-- Soft delete for Student and Teacher accounts. Preserve all academic records and foreign keys.
alter table public.users
  add column if not exists deleted_at timestamptz,
  add column if not exists deleted_by uuid references public.users(id);

create index if not exists users_active_role_idx
  on public.users (role, status)
  where deleted_at is null;

create index if not exists users_deleted_at_idx
  on public.users (deleted_at)
  where deleted_at is not null;

comment on column public.users.deleted_at is
  'Soft-delete timestamp. A non-null value hides the account and blocks normal API access.';
comment on column public.users.deleted_by is
  'Admin user ID that performed the soft delete.';
