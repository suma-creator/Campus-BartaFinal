-- Independent Part A / Part B teacher assignments.
-- Legacy assignments are copied without changing the existing Course Teacher
-- and Examiner records, so the old workflow remains available during rollout.

CREATE TABLE IF NOT EXISTS course_final_part_assignments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  course_id uuid NOT NULL REFERENCES courses(id) ON DELETE CASCADE,
  batch text NOT NULL,
  part char(1) NOT NULL CHECK (part IN ('A', 'B')),
  teacher_id uuid NOT NULL REFERENCES users(id),
  assigned_by uuid REFERENCES users(id),
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (course_id, batch, part)
);

-- Preserve the currently configured final-part owner as the initial owner.
INSERT INTO course_final_part_assignments
  (course_id, batch, part, teacher_id)
SELECT course_id, batch, final_part, teacher_id
  FROM course_assignments
ON CONFLICT (course_id, batch, part) DO NOTHING;

-- Final parts now have independent submission and correction locks.
ALTER TABLE result_sheets
  ADD COLUMN IF NOT EXISTS part_a_status component_status NOT NULL DEFAULT 'draft',
  ADD COLUMN IF NOT EXISTS part_b_status component_status NOT NULL DEFAULT 'draft',
  ADD COLUMN IF NOT EXISTS part_a_submitted_at timestamptz,
  ADD COLUMN IF NOT EXISTS part_b_submitted_at timestamptz;

-- Backfill legacy submissions: the old Course Teacher / Examiner status
-- represented both that side's marks and its assigned final-exam part.
UPDATE result_sheets s
   SET part_a_status = CASE
         WHEN a.role = 'course_teacher' THEN s.teacher_status
         WHEN a.role = 'examiner' THEN s.examiner_status
         ELSE s.part_a_status
       END,
       part_a_submitted_at = CASE
         WHEN a.role = 'course_teacher' AND s.teacher_status = 'submitted' THEN s.teacher_submitted_at
         WHEN a.role = 'examiner' AND s.examiner_status = 'submitted' THEN s.examiner_submitted_at
         ELSE s.part_a_submitted_at
       END
  FROM course_assignments a
 WHERE a.course_id = s.course_id
   AND a.batch = s.batch
   AND a.final_part = 'A';

UPDATE result_sheets s
   SET part_b_status = CASE
         WHEN a.role = 'course_teacher' THEN s.teacher_status
         WHEN a.role = 'examiner' THEN s.examiner_status
         ELSE s.part_b_status
       END,
       part_b_submitted_at = CASE
         WHEN a.role = 'course_teacher' AND s.teacher_status = 'submitted' THEN s.teacher_submitted_at
         WHEN a.role = 'examiner' AND s.examiner_status = 'submitted' THEN s.examiner_submitted_at
         ELSE s.part_b_submitted_at
       END
  FROM course_assignments a
 WHERE a.course_id = s.course_id
   AND a.batch = s.batch
   AND a.final_part = 'B';

CREATE INDEX IF NOT EXISTS course_final_part_assignments_teacher_idx
  ON course_final_part_assignments (teacher_id, course_id, batch);
