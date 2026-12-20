-- Keep Campus Barta academic identities independent from Supabase Auth users.
-- Previously users.id referenced auth.users(id) with ON DELETE CASCADE. That
-- made Auth deletion cascade into public.users and collide with academic FKs.
-- users.id is now a stable academic identifier; auth_user_id is the replaceable
-- login identity and becomes NULL when its Auth user is deleted.

ALTER TABLE public.users
  DROP CONSTRAINT IF EXISTS users_auth_user_fkey;

ALTER TABLE public.users
  ADD CONSTRAINT users_auth_user_id_fkey
  FOREIGN KEY (auth_user_id)
  REFERENCES auth.users(id)
  ON DELETE SET NULL
  NOT VALID;

ALTER TABLE public.users
  VALIDATE CONSTRAINT users_auth_user_id_fkey;

COMMENT ON CONSTRAINT users_auth_user_id_fkey ON public.users IS
  'Links the stable academic identity to its current Supabase Auth identity; deleting Auth sets this link to NULL and preserves academic records.';
