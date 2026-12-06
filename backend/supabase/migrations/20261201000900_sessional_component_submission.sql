alter table course_component_assignments
  add column submitted_at timestamptz;

create index course_component_assignments_sheet_status_idx
  on course_component_assignments (course_id, batch, submitted_at);
