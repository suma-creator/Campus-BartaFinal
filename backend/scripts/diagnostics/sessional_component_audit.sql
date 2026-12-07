-- READ-ONLY diagnostic for legacy Sessional component assignments.
-- Run in Supabase SQL Editor or psql. This file contains SELECT statements only.
-- It does not update, delete, or migrate any data.
--
-- Expected current setup:
--   six fixed keys: lab_test, presentation, attendance, lab_quiz, lab_final, viva
--   exactly one alternative: assignment OR lab_report
--   total configured components: 7

with expected_fixed(component_key) as (
  values
    ('lab_test'::text),
    ('presentation'::text),
    ('attendance'::text),
    ('lab_quiz'::text),
    ('lab_final'::text),
    ('viva'::text)
),
assignment_summary as (
  select
    a.course_id,
    a.batch,
    count(a.component_key)::int as assignment_count,
    array_agg(a.component_key order by a.component_key)
      filter (where a.component_key is not null) as configured_components,
    count(*) filter (where a.component_key in ('assignment', 'lab_report'))::int
      as alternative_assignment_count,
    count(*) filter (where a.submitted_at is not null)::int as submitted_component_count,
    count(*) filter (where a.component_key = 'assignment')::int as assignment_key_count,
    count(*) filter (where a.component_key = 'lab_report')::int as lab_report_key_count
  from result_sheets s
  left join course_component_assignments a
    on a.course_id = s.course_id and a.batch = s.batch
  group by s.course_id, s.batch
),
missing_fixed as (
  select
    a.course_id,
    a.batch,
    array_agg(f.component_key order by f.component_key) as missing_fixed_components
  from assignment_summary a
  cross join expected_fixed f
  where not exists (
    select 1
    from course_component_assignments x
    where x.course_id = a.course_id
      and x.batch = a.batch
      and x.component_key = f.component_key
  )
  group by a.course_id, a.batch
),
mark_summary as (
  select
    s.course_id,
    s.batch,
    count(distinct sm.student_id)::int as students_with_any_sessional_marks,
    count(*) filter (where sm.component_key = 'assignment')::int as assignment_mark_rows,
    count(*) filter (where sm.component_key = 'lab_report')::int as lab_report_mark_rows,
    count(*) filter (where sm.component_key = 'lab_test')::int as lab_test_mark_rows,
    count(*) filter (where sm.component_key = 'presentation')::int as presentation_mark_rows,
    count(*) filter (where sm.component_key = 'attendance')::int as attendance_mark_rows,
    count(*) filter (where sm.component_key = 'lab_quiz')::int as lab_quiz_mark_rows,
    count(*) filter (where sm.component_key = 'lab_final')::int as lab_final_mark_rows,
    count(*) filter (where sm.component_key = 'viva')::int as viva_mark_rows
  from result_sheets s
  left join sessional_marks sm on sm.sheet_id = s.id
  group by s.course_id, s.batch
),
sheet_summary as (
  select
    s.course_id,
    s.batch,
    s.id as sheet_id,
    s.status as sheet_status,
    s.teacher_status,
    s.examiner_status,
    count(r.student_id)::int as existing_result_rows
  from result_sheets s
  left join results r on r.sheet_id = s.id
  group by s.course_id, s.batch, s.id, s.status, s.teacher_status, s.examiner_status
)
select
  c.code as course_code,
  c.title as course_title,
  c.course_type,
  a.batch,
  sh.sheet_id,
  sh.sheet_status,
  sh.teacher_status,
  sh.examiner_status,
  a.assignment_count,
  a.configured_components,
  a.alternative_assignment_count,
  a.submitted_component_count,
  coalesce(mf.missing_fixed_components, array[]::text[]) as missing_fixed_components,
  coalesce(ms.students_with_any_sessional_marks, 0) as students_with_any_sessional_marks,
  coalesce(ms.assignment_mark_rows, 0) as assignment_mark_rows,
  coalesce(ms.lab_report_mark_rows, 0) as lab_report_mark_rows,
  coalesce(ms.lab_test_mark_rows, 0) as lab_test_mark_rows,
  coalesce(ms.presentation_mark_rows, 0) as presentation_mark_rows,
  coalesce(ms.attendance_mark_rows, 0) as attendance_mark_rows,
  coalesce(ms.lab_quiz_mark_rows, 0) as lab_quiz_mark_rows,
  coalesce(ms.lab_final_mark_rows, 0) as lab_final_mark_rows,
  coalesce(ms.viva_mark_rows, 0) as viva_mark_rows,
  coalesce(sh.existing_result_rows, 0) as existing_result_rows,
  case
    when a.assignment_count = 7
      and a.alternative_assignment_count = 1
      and coalesce(array_length(mf.missing_fixed_components, 1), 0) = 0
      then 'OK_7_COMPONENTS'
    when a.assignment_count = 8 and a.alternative_assignment_count = 2
      then 'LEGACY_BOTH_ALTERNATIVES'
    when a.assignment_count = 7 and a.alternative_assignment_count = 0
      then 'MISSING_ASSIGNMENT_OR_LAB_REPORT'
    else 'REVIEW_CONFIGURATION'
  end as diagnostic_status
from assignment_summary a
join courses c on c.id = a.course_id
left join missing_fixed mf on mf.course_id = a.course_id and mf.batch = a.batch
left join mark_summary ms on ms.course_id = a.course_id and ms.batch = a.batch
left join sheet_summary sh on sh.course_id = a.course_id and sh.batch = a.batch
where c.course_type = 'sessional'
order by c.code, a.batch;
