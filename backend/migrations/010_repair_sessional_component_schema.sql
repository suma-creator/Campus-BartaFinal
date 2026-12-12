-- Repair Sessional assignment/result schema without deleting existing data.
-- Safe to run through the migration runner after any earlier migrations.

create table if not exists course_component_assignments (
  id uuid primary key default gen_random_uuid(),
  course_id uuid not null references courses(id) on delete cascade,
  batch text not null check (length(trim(batch)) between 1 and 30),
  teacher_id uuid not null references users(id),
  component_key text not null,
  created_by uuid references users(id),
  created_at timestamptz not null default now(),
  submitted_at timestamptz
);

alter table course_component_assignments
  add column if not exists submitted_at timestamptz;

alter table course_component_assignments
  drop constraint if exists course_component_assignments_component_key_check;

alter table course_component_assignments
  add constraint course_component_assignments_component_key_check
  check (component_key in (
    'assignment_lab_report', 'lab_test', 'presentation',
    'attendance', 'lab_quiz', 'lab_final', 'viva'
  ));

create index if not exists course_component_assignments_teacher_idx
  on course_component_assignments (teacher_id, batch);

create index if not exists course_component_assignments_sheet_status_idx
  on course_component_assignments (course_id, batch, submitted_at);

create or replace function check_course_component_assignment()
returns trigger language plpgsql as $$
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

drop trigger if exists trg_check_course_component_assignment on course_component_assignments;
create trigger trg_check_course_component_assignment
  before insert or update on course_component_assignments
  for each row execute function check_course_component_assignment();

create table if not exists sessional_marks (
  sheet_id uuid not null,
  student_id uuid not null,
  component_key text not null,
  mark numeric(5,2) not null check (mark >= 0 and mark <= 120),
  recorded_by uuid not null references users(id),
  updated_at timestamptz not null default now(),
  primary key (sheet_id, student_id, component_key),
  foreign key (sheet_id, student_id) references marks(sheet_id, student_id) on delete cascade
);

alter table sessional_marks
  drop constraint if exists sessional_marks_component_key_check,
  drop constraint if exists sessional_marks_mark_check;

alter table sessional_marks
  add constraint sessional_marks_component_key_check
  check (component_key in (
    'assignment_lab_report', 'lab_test', 'presentation',
    'attendance', 'lab_quiz', 'lab_final', 'viva'
  ));

alter table sessional_marks
  add constraint sessional_marks_mark_check check (
    (component_key = 'assignment_lab_report' and mark between 0 and 30) or
    (component_key = 'lab_test' and mark between 0 and 30) or
    (component_key = 'presentation' and mark between 0 and 30) or
    (component_key = 'attendance' and mark between 0 and 30) or
    (component_key = 'lab_quiz' and mark between 0 and 30) or
    (component_key = 'lab_final' and mark between 0 and 120) or
    (component_key = 'viva' and mark between 0 and 30)
  );

create index if not exists sessional_marks_sheet_idx
  on sessional_marks (sheet_id, component_key);

alter table results
  add column if not exists course_type text not null default 'theory',
  add column if not exists sessional_components jsonb not null default '{}'::jsonb;
