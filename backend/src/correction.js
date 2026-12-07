const { ApiError } = require('./errors');

const CORRECTION_COMPONENTS = ['teacher', 'examiner', 'both'];

function validateCorrectionRequest(body) {
  const component = body.component;
  const reason = typeof body.reason === 'string' ? body.reason.trim() : '';
  if (!CORRECTION_COMPONENTS.includes(component)) {
    throw new ApiError(400, 'component must be teacher, examiner or both');
  }
  if (reason.length < 10) {
    throw new ApiError(400, 'A reason of at least 10 characters is required');
  }
  return { component, reason };
}

function correctionSheetUpdate(sheet, component) {
  if (!sheet || !['submitted', 'published'].includes(sheet.status)) {
    throw new ApiError(409, 'Only a submitted or published sheet can be reopened');
  }
  const sets = ["status='correction'", 'correction_reason=$2', 'correction_by=$3', 'correction_at=now()'];
  if (component !== 'examiner') sets.push("teacher_status='draft'");
  if (component !== 'teacher') sets.push("examiner_status='draft'");
  return {
    sql: `update result_sheets set ${sets.join(', ')} where id=$1`,
    reopensTeacher: component !== 'examiner',
    reopensExaminer: component !== 'teacher'
  };
}

module.exports = { CORRECTION_COMPONENTS, validateCorrectionRequest, correctionSheetUpdate };
