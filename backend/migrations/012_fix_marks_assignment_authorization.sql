-- Align marks authorization with independent Part A / Part B assignments.
-- Direct DATABASE_URL connections must use app.user_id, not auth.uid().

CREATE OR REPLACE FUNCTION public.enforce_marks_part_assignment()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_course_id uuid;
  v_batch text;
  v_course_type text;
  v_user_id uuid;
  v_is_course_teacher boolean := false;
  v_can_part_a boolean := false;
  v_can_part_b boolean := false;
  v_is_sessional_teacher boolean := false;
BEGIN
  IF public.is_app_admin() THEN RETURN NEW; END IF;

  v_user_id := public.current_app_user_id();
  IF v_user_id IS NULL OR public.current_app_role() IS DISTINCT FROM 'teacher'::public.user_role THEN
    RAISE EXCEPTION 'Only assigned teachers can modify marks';
  END IF;

  IF TG_OP = 'UPDATE' AND (
    NEW.sheet_id IS DISTINCT FROM OLD.sheet_id OR
    NEW.student_id IS DISTINCT FROM OLD.student_id
  ) THEN
    RAISE EXCEPTION 'Teachers cannot change sheet_id or student_id';
  END IF;

  SELECT rs.course_id, rs.batch, c.course_type
    INTO v_course_id, v_batch, v_course_type
    FROM public.result_sheets rs
    JOIN public.courses c ON c.id = rs.course_id
   WHERE rs.id = NEW.sheet_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'Invalid result sheet'; END IF;

  IF v_course_type = 'sessional' THEN
    SELECT EXISTS (
      SELECT 1 FROM public.course_component_assignments cca
       WHERE cca.course_id = v_course_id AND cca.batch = v_batch
         AND cca.teacher_id = v_user_id AND cca.component_key <> 'attendance'
    ) INTO v_is_sessional_teacher;
    IF NOT v_is_sessional_teacher THEN RAISE EXCEPTION 'Not assigned to this sessional course'; END IF;
    RETURN NEW;
  END IF;

  SELECT EXISTS (
    SELECT 1 FROM public.course_assignments ca
     WHERE ca.course_id = v_course_id AND ca.batch = v_batch
       AND ca.teacher_id = v_user_id
       AND ca.role = 'course_teacher'::public.assignment_role
  ) INTO v_is_course_teacher;

  SELECT EXISTS (
    SELECT 1 FROM public.course_final_part_assignments a
     WHERE a.course_id = v_course_id AND a.batch = v_batch
       AND a.teacher_id = v_user_id AND a.part = 'A'
  ) INTO v_can_part_a;

  SELECT EXISTS (
    SELECT 1 FROM public.course_final_part_assignments a
     WHERE a.course_id = v_course_id AND a.batch = v_batch
       AND a.teacher_id = v_user_id AND a.part = 'B'
  ) INTO v_can_part_b;

  IF NOT v_is_course_teacher AND NOT v_can_part_a AND NOT v_can_part_b THEN
    RAISE EXCEPTION 'Not assigned to this course and batch';
  END IF;

  IF TG_OP = 'INSERT' THEN
    IF (NEW.ct1 IS NOT NULL OR NEW.ct2 IS NOT NULL OR NEW.ct3 IS NOT NULL OR NEW.ct4 IS NOT NULL)
       AND NOT v_is_course_teacher THEN
      RAISE EXCEPTION 'Only Course Teacher can enter CT marks';
    END IF;
    IF NEW.part_a IS NOT NULL AND NOT v_can_part_a THEN RAISE EXCEPTION 'Part A access denied'; END IF;
    IF NEW.part_b IS NOT NULL AND NOT v_can_part_b THEN RAISE EXCEPTION 'Part B access denied'; END IF;
  ELSIF TG_OP = 'UPDATE' THEN
    IF (NEW.ct1 IS DISTINCT FROM OLD.ct1 OR NEW.ct2 IS DISTINCT FROM OLD.ct2 OR
        NEW.ct3 IS DISTINCT FROM OLD.ct3 OR NEW.ct4 IS DISTINCT FROM OLD.ct4)
       AND NOT v_is_course_teacher THEN
      RAISE EXCEPTION 'Only Course Teacher can update CT marks';
    END IF;
    IF NEW.part_a IS DISTINCT FROM OLD.part_a AND NOT v_can_part_a THEN RAISE EXCEPTION 'Part A update denied'; END IF;
    IF NEW.part_b IS DISTINCT FROM OLD.part_b AND NOT v_can_part_b THEN RAISE EXCEPTION 'Part B update denied'; END IF;
  END IF;

  RETURN NEW;
END;
$function$;
