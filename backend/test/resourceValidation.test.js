const test = require('node:test');
const assert = require('node:assert/strict');
const { validateResourceUpload, MAX_FILE_SIZE } = require('../src/resourceValidation');

const valid = {
  title: 'ICT 3205 Previous Year Question',
  resourceType: 'previous_question',
  mimeType: 'application/pdf',
  size: 1024,
  sharePermission: 'true'
};

test('accepts a valid PDF resource upload', () => {
  assert.equal(validateResourceUpload(valid), null);
});

test('rejects unsupported file types', () => {
  assert.match(validateResourceUpload({ ...valid, mimeType: 'application/zip' }), /Only PDF/);
});

test('rejects files larger than 10 MB', () => {
  assert.equal(validateResourceUpload({ ...valid, size: MAX_FILE_SIZE + 1 }), 'File must be between 1 byte and 10 MB');
});

test('requires uploader permission confirmation', () => {
  assert.match(validateResourceUpload({ ...valid, sharePermission: 'false' }), /permission to share/);
});

test('rejects unknown resource categories and short titles', () => {
  assert.match(validateResourceUpload({ ...valid, resourceType: 'unknown' }), /Invalid resource type/);
  assert.match(validateResourceUpload({ ...valid, title: 'x' }), /Title must be/);
});

test('rejects a file whose content does not match its declared MIME type', () => {
  assert.match(validateResourceUpload({ ...valid, buffer: Buffer.from('not a pdf') }), /does not match/);
});

test('accepts a PDF with a PDF signature', () => {
  assert.equal(validateResourceUpload({ ...valid, buffer: Buffer.from('%PDF-1.7') }), null);
});
