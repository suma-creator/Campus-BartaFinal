const test = require('node:test');
const assert = require('node:assert/strict');
const { loadStudentView, semLabel } = require('../src/studentView');

function mockQuery({ results = [], enrollments = [] } = {}) {
  const calls = [];
  return {
    calls,
    async query(sql, values) {
      calls.push({ sql, values });
      if (sql.includes('from results r')) return { rows: results };
      if (sql.includes('from enrollments e')) return { rows: enrollments };
      throw new Error('Unexpected query: ' + sql);
    }
  };
}

const result = (overrides = {}) => ({
  student_id: 'student-A',
  semester_no: 1,
  code: 'ICT 1101',
  title: 'Introduction to ICT',
  credit: 3,
  course_type: 'theory',
  ct_best3: 55,
  attendance_held: 20,
  attendance_present: 18,
  attendance_percent: 90,
  attendance_marks: 30,
  part_a: 80,
  part_b: 80,
  total_300: 245,
  score_100: 81.67,
  grade: 'A+',
  grade_point: 4,
  ...overrides
});

test('student view scopes the database query to the authenticated student and published sheets', async () => {
  const q = mockQuery({ results: [result()], enrollments: [{ semester_no: 1, n: 1 }] });
  const view = await loadStudentView(q, 'student-A');

  assert.match(q.calls[0].sql, /s\.status\s*=\s*'published'/);
  assert.match(q.calls[0].sql, /where r\.student_id\s*=\s*\$1/i);
  assert.deepEqual(q.calls[0].values, ['student-A']);
  assert.deepEqual(view.semesters.map((s) => s.semester_no), [1]);
});

test('draft/unpublished and other students results are not returned by the student view query', async () => {
  const q = mockQuery({ results: [], enrollments: [{ semester_no: 1, n: 2 }] });
  const view = await loadStudentView(q, 'student-A');

  assert.match(q.calls[0].sql, /join result_sheets s on s\.id = r\.sheet_id and s\.status = 'published'/);
  assert.deepEqual(q.calls[0].values, ['student-A']);
  assert.deepEqual(view.semesters, []);
  assert.equal(view.cgpa, 0);
  assert.equal(view.credits_earned, 0);
});

test('semester GPA and cumulative CGPA are credit-weighted; F is excluded from earned credits and GPA', async () => {
  const q = mockQuery({
    results: [
      result({ semester_no: 1, code: 'ICT 1101', credit: 3, grade: 'A+', grade_point: 4 }),
      result({ semester_no: 1, code: 'ICT 1102', credit: 3, grade: 'F', grade_point: 0 }),
      result({ semester_no: 2, code: 'ICT 1201', credit: 3, grade: 'A-', grade_point: 3.5 })
    ],
    enrollments: [{ semester_no: 1, n: 2 }, { semester_no: 2, n: 1 }]
  });

  const view = await loadStudentView(q, 'student-A');
  assert.equal(view.semesters.length, 2);
  assert.equal(view.semesters[0].gpa, 4);
  assert.equal(view.semesters[0].credits_earned, 3);
  assert.equal(view.semesters[0].cgpa_to_date, 4);
  assert.equal(view.semesters[1].gpa, 3.5);
  assert.equal(view.semesters[1].cgpa_to_date, 3.75);
  assert.equal(view.cgpa, 3.75);
  assert.equal(view.credits_earned, 6);
  assert.equal(view.semesters[0].courses.find((c) => c.grade === 'F').grade, 'F');
});

test('semester completeness compares published courses with the student enrollment count', async () => {
  const q = mockQuery({
    results: [result()],
    enrollments: [{ semester_no: 1, n: 2 }, { semester_no: 2, n: 1 }]
  });
  const view = await loadStudentView(q, 'student-A');
  assert.equal(view.semesters[0].complete, false);
});

test('sessional courses expose only their component marks and correct course type', async () => {
  const q = mockQuery({
    results: [result({
      course_type: 'sessional',
      sessional_components: {
        lab_report: 28, lab_test: 29, presentation: 27,
        attendance: 30, lab_quiz: 26, lab_final: 110, viva: 28
      }
    })],
    enrollments: [{ semester_no: 1, n: 1 }]
  });
  const view = await loadStudentView(q, 'student-A');
  assert.equal(view.semesters[0].courses[0].course_type, 'sessional');
  assert.deepEqual(view.semesters[0].courses[0].marks.components, {
    lab_report: 28, lab_test: 29, presentation: 27,
    attendance: 30, lab_quiz: 26, lab_final: 110, viva: 28
  });
});

test('semester labels follow the 1st-to-8th semester naming scheme', () => {
  assert.deepEqual([1, 2, 3, 4, 5, 6, 7, 8].map(semLabel),
    ['1Y1S', '1Y2S', '2Y1S', '2Y2S', '3Y1S', '3Y2S', '4Y1S', '4Y2S']);
});
