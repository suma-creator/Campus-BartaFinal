-- Separate the stable academic identity from the replaceable Supabase Auth identity.
-- users.id remains the academic key referenced by all historical academic tables.
ALTER TABLE public.users
  ADD COLUMN IF NOT EXISTS auth_user_id uuid;

-- Existing accounts used the same UUID for both identities. Preserve that mapping.
UPDATE public.users
   SET auth_user_id = id
 WHERE auth_user_id IS NULL;

CREATE UNIQUE INDEX IF NOT EXISTS users_auth_user_id_uidx
  ON public.users(auth_user_id)
  WHERE auth_user_id IS NOT NULL;

-- A deleted login account retains its official academic identity but no contact email.
ALTER TABLE public.users
  ALTER COLUMN email DROP NOT NULL;

COMMENT ON COLUMN public.users.auth_user_id IS
  'Current Supabase Auth UUID. NULL means no login account is linked to this academic identity.';

-- Resolve Supabase JWT UUIDs to the stable Campus Barta users.id for RLS helpers.
CREATE OR REPLACE FUNCTION public.current_app_user_id()
RETURNS uuid
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$
  SELECT COALESCE(
    NULLIF(current_setting('app.user_id', true), '')::uuid,
    (
      SELECT u.id
        FROM public.users AS u
       WHERE u.auth_user_id = auth.uid()
         AND u.status = 'active'::public.account_status
         AND u.deleted_at IS NULL
       LIMIT 1
    ),
    auth.uid()
  );
$function$;

-- Keep audit history append-only, except for narrowly scoped deletion-time PII redaction.
CREATE OR REPLACE FUNCTION public.audit_logs_append_only()
RETURNS trigger
LANGUAGE plpgsql
AS $function$
BEGIN
  IF TG_OP = 'UPDATE'
     AND current_setting('app.allow_audit_redaction', true) = 'on' THEN
    IF (NEW.id, NEW.actor_id, NEW.action, NEW.entity, NEW.entity_id, NEW.created_at)
       IS DISTINCT FROM
       (OLD.id, OLD.actor_id, OLD.action, OLD.entity, OLD.entity_id, OLD.created_at) THEN
      RAISE EXCEPTION 'Audit redaction may only change old_value and new_value';
    END IF;
    RETURN NEW;
  END IF;

  RAISE EXCEPTION 'audit_logs is append-only';
END;
$function$;

-- Backward-compatible bridge for the short migration/deployment window:
-- legacy code inserts users.id = auth.users.id and does not set auth_user_id.
-- New code supplies auth_user_id explicitly and receives a generated stable users.id.
CREATE OR REPLACE FUNCTION public.set_legacy_auth_user_id()
RETURNS trigger
LANGUAGE plpgsql
SET search_path TO ''
AS $function$
BEGIN
  IF NEW.auth_user_id IS NULL THEN
    NEW.auth_user_id := NEW.id;
  END IF;
  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_users_legacy_auth_user_id ON public.users;
CREATE TRIGGER trg_users_legacy_auth_user_id
  BEFORE INSERT ON public.users
  FOR EACH ROW
  EXECUTE FUNCTION public.set_legacy_auth_user_id();
