-- Allow the trusted Express API to pass its already-verified Supabase user
-- identity into transaction-scoped database checks. auth.uid() remains the
-- fallback for direct Supabase client sessions.
CREATE OR REPLACE FUNCTION public.current_app_user_id()
RETURNS uuid
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$
  SELECT COALESCE(
    NULLIF(current_setting('app.user_id', true), '')::uuid,
    auth.uid()
  );
$function$;

CREATE OR REPLACE FUNCTION public.current_app_role()
RETURNS public.user_role
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$
  SELECT u.role
  FROM public.users AS u
  WHERE u.id = public.current_app_user_id()
    AND u.status = 'active'::public.account_status
  LIMIT 1;
$function$;

CREATE OR REPLACE FUNCTION public.has_course_assignment(
  p_course_id uuid,
  p_batch text,
  p_assignment_role public.assignment_role DEFAULT NULL
)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$
  SELECT EXISTS (
    SELECT 1
    FROM public.course_assignments ca
    JOIN public.users u ON u.id = ca.teacher_id
    WHERE ca.course_id = p_course_id
      AND ca.batch = p_batch
      AND ca.teacher_id = public.current_app_user_id()
      AND ca.role = COALESCE(p_assignment_role, ca.role)
      AND u.role = 'teacher'::public.user_role
      AND u.status = 'active'::public.account_status
  );
$function$;

CREATE OR REPLACE FUNCTION public.enforce_attendance_assignment()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_course_id uuid;
  v_batch text;
  v_user_id uuid;
BEGIN
  v_user_id := public.current_app_user_id();

  IF public.is_app_admin() THEN
    RETURN NEW;
  END IF;

  IF public.current_app_role() IS DISTINCT FROM 'teacher'::public.user_role THEN
    RAISE EXCEPTION 'Only assigned Course Teachers can modify attendance';
  END IF;

  IF TG_OP = 'UPDATE' THEN
    IF NEW.id IS DISTINCT FROM OLD.id
       OR NEW.sheet_id IS DISTINCT FROM OLD.sheet_id
       OR NEW.student_id IS DISTINCT FROM OLD.student_id
       OR NEW.recorded_by IS DISTINCT FROM OLD.recorded_by THEN
      RAISE EXCEPTION 'Teachers cannot change attendance record identity or ownership';
    END IF;

    IF OLD.recorded_by IS DISTINCT FROM v_user_id THEN
      RAISE EXCEPTION 'Teachers can update only their own attendance records';
    END IF;
  END IF;

  IF NEW.recorded_by IS DISTINCT FROM v_user_id THEN
    RAISE EXCEPTION 'recorded_by must match the logged-in teacher';
  END IF;

  SELECT rs.course_id, rs.batch
    INTO v_course_id, v_batch
    FROM public.result_sheets rs
   WHERE rs.id = NEW.sheet_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Invalid result sheet';
  END IF;

  IF NOT public.has_course_assignment(
    v_course_id, v_batch, 'course_teacher'::public.assignment_role
  ) THEN
    RAISE EXCEPTION 'Attendance access denied: Course Teacher assignment required';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.enrollments e
    WHERE e.student_id = NEW.student_id
      AND e.course_id = v_course_id
  ) THEN
    RAISE EXCEPTION 'Attendance denied: Student is not enrolled in this course';
  END IF;

  RETURN NEW;
END;
$function$;
