-- Sessional assessment is one Course Teacher with seven components.
-- Attendance remains system-calculated from attendance_records (30 marks), never Excel-uploaded.
-- Keep legacy component keys accepted so existing historical rows are not destroyed.
alter table course_component_assignments
  drop constraint if exists course_component_assignments_component_key_check;
alter table course_component_assignments
  add constraint course_component_assignments_component_key_check
  check (component_key in (
    'assignment_lab_report', 'lab_test', 'presentation',
    'attendance', 'lab_quiz', 'lab_final', 'viva',
    'assignment', 'lab_report'
  ));

alter table sessional_marks
  drop constraint if exists sessional_marks_component_key_check;
alter table sessional_marks
  add constraint sessional_marks_component_key_check
  check (component_key in (
    'assignment_lab_report', 'lab_test', 'presentation',
    'attendance', 'lab_quiz', 'lab_final', 'viva',
    'assignment', 'lab_report'
  ));

alter table sessional_marks
  drop constraint if exists sessional_marks_check;
alter table sessional_marks
  add constraint sessional_marks_component_mark_check check (
    (component_key in ('assignment_lab_report','assignment','lab_report') and mark between 0 and 30) or
    (component_key = 'lab_test' and mark between 0 and 30) or
    (component_key = 'presentation' and mark between 0 and 30) or
    (component_key = 'attendance' and mark between 0 and 30) or
    (component_key = 'lab_quiz' and mark between 0 and 30) or
    (component_key = 'lab_final' and mark between 0 and 120) or
    (component_key = 'viva' and mark between 0 and 30)
  );
