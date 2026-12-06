-- Sessional result storage and per-component teacher permissions.
-- Existing theory tables and calculations remain unchanged.
create table course_component_assignments (
  id uuid primary key default gen_random_uuid(),
  course_id uuid not null references courses(id) on delete cascade,
  batch text not null check (length(trim(batch)) between 1 and 30),
  teacher_id uuid not null references users(id),
  component_key text not null check (component_key in (
    'assignment', 'lab_report', 'lab_test', 'presentation',
    'attendance', 'lab_quiz', 'lab_final', 'viva'
  )),
  created_by uuid references users(id),
  created_at timestamptz not null default now(),
  unique (course_id, batch, component_key)
);

create index course_component_assignments_teacher_idx
  on course_component_assignments (teacher_id, batch);

create function check_course_component_assignment() returns trigger language plpgsql as $$
declare
  teacher_role user_role;
  teacher_status account_status;
  teacher_department uuid;
  course_department uuid;
begin
  select role, status, department_id
    into teacher_role, teacher_status, teacher_department
    from users where id = new.teacher_id;
  select department_id into course_department from courses where id = new.course_id;

  if teacher_role is distinct from 'teacher'::user_role
     or teacher_status is distinct from 'active'::account_status
     or teacher_department is distinct from course_department then
    raise exception 'Component must be assigned to an active teacher in the course department';
  end if;
  return new;
end $$;

create trigger trg_check_course_component_assignment
  before insert or update on course_component_assignments
  for each row execute function check_course_component_assignment();

create table sessional_marks (
  sheet_id uuid not null,
  student_id uuid not null,
  component_key text not null check (component_key in (
    'assignment', 'lab_report', 'lab_test', 'presentation',
    'attendance', 'lab_quiz', 'lab_final', 'viva'
  )),
  mark numeric(5,2) not null check (
    (component_key = 'assignment' and mark between 0 and 30) or
    (component_key = 'lab_report' and mark between 0 and 30) or
    (component_key = 'lab_test' and mark between 0 and 30) or
    (component_key = 'presentation' and mark between 0 and 30) or
    (component_key = 'attendance' and mark between 0 and 30) or
    (component_key = 'lab_quiz' and mark between 0 and 30) or
    (component_key = 'lab_final' and mark between 0 and 120) or
    (component_key = 'viva' and mark between 0 and 30)
  ),
  recorded_by uuid not null references users(id),
  updated_at timestamptz not null default now(),
  primary key (sheet_id, student_id, component_key),
  foreign key (sheet_id, student_id) references marks(sheet_id, student_id) on delete cascade
);

create index sessional_marks_sheet_idx on sessional_marks (sheet_id, component_key);

alter table results
  add column course_type text not null default 'theory'
    check (course_type in ('theory', 'sessional')),
  add column sessional_components jsonb not null default '{}'::jsonb
    check (jsonb_typeof(sessional_components) = 'object');
