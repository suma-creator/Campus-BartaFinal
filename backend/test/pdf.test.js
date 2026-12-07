const test = require('node:test');
const assert = require('node:assert/strict');
const { PassThrough } = require('node:stream');
const { renderMarksheet, sessionalBreakdown } = require('../src/pdf');

function renderPdf() {
  const out = new PassThrough();
  const chunks = [];
  out.on('data', (chunk) => chunks.push(chunk));
  const done = new Promise((resolve, reject) => {
    out.on('end', () => resolve(Buffer.concat(chunks)));
    out.on('error', reject);
  });

  renderMarksheet(out, {
    student: { name: 'Test Student', login_id: 'B220102001', batch: '2022-23' },
    serial: 'CB-2026-000001',
    semester: {
      label: '1Y1S',
      semester_no: 1,
      courses: [{
        code: 'ICT 1101', title: 'Introduction to ICT', credit: 3,
        total_300: 245, score_100: 81.67, grade: 'A+', grade_point: 4,
        course_type: 'theory',
        marks: {
          ct_best3: 55,
          attendance: { held: 20, present: 18, percent: 90, marks: 30 },
          part_a: 80, part_b: 80
        }
      }]
    , gpa: 4, credits_earned: 3, cgpa_to_date: 4,
      credits_earned_to_date: 3, below_good_standing: false
    }
  });
  return done;
}

test('sessional PDF breakdown shows Assignment and not Lab Report when Assignment is configured', () => {
  const rows = sessionalBreakdown({
    course_type: 'sessional',
    marks: { components: {
      assignment: 25, lab_test: 27, presentation: 28,
      attendance: 24, lab_quiz: 25, lab_final: 90, viva: 25
    } }
  });
  assert.deepEqual(rows.map((r) => r.key),
    ['assignment', 'lab_test', 'presentation', 'attendance', 'lab_quiz', 'lab_final', 'viva']);
  assert.equal(rows.find((r) => r.key === 'assignment').max, 30);
  assert.equal(rows.find((r) => r.key === 'lab_final').max, 120);
});

test('sessional PDF breakdown shows Lab Report and not Assignment when Lab Report is configured', () => {
  const rows = sessionalBreakdown({
    course_type: 'sessional',
    marks: { components: {
      lab_report: 26, lab_test: 27, presentation: 28,
      attendance: 24, lab_quiz: 25, lab_final: 90, viva: 25
    } }
  });
  assert.deepEqual(rows.map((r) => r.key),
    ['lab_report', 'lab_test', 'presentation', 'attendance', 'lab_quiz', 'lab_final', 'viva']);
  assert.equal(rows.find((r) => r.key === 'lab_report').label, 'Lab report');
});

test('non-sessional or missing component data has no sessional breakdown', () => {
  assert.deepEqual(sessionalBreakdown({ course_type: 'theory', marks: { components: {} } }), []);
  assert.deepEqual(sessionalBreakdown({ course_type: 'sessional' }), []);
});

test('marksheet renderer produces a valid PDF stream with student and serial metadata', async () => {
  const pdf = await renderPdf();
  assert.ok(pdf.length > 500);
  assert.equal(pdf.subarray(0, 8).toString('ascii'), '%PDF-1.3');
  assert.ok(pdf.subarray(-32).toString('latin1').includes('%%EOF'));
  const text = pdf.toString('latin1');
  assert.ok(text.includes('Marksheet B220102001 1Y1S'));
  assert.ok(text.includes('Campus Barta'));
});
