const ALLOWED_TYPES = new Set(['application/pdf', 'image/jpeg', 'image/png']);
const RESOURCE_TYPES = new Set([
  'previous_question', 'lecture_note', 'slides',
  'lab_manual', 'assignment', 'reference'
]);
const MAX_FILE_SIZE = 10 * 1024 * 1024;

function validateResourceUpload({ title, resourceType, mimeType, size, sharePermission, buffer }) {
  if (typeof title !== 'string' || title.trim().length < 3 || title.trim().length > 180) {
    return 'Title must be 3 to 180 characters';
  }
  if (!RESOURCE_TYPES.has(resourceType)) return 'Invalid resource type';
  if (!ALLOWED_TYPES.has(mimeType)) return 'Only PDF, JPG, and PNG files are allowed';
  if (!Number.isInteger(size) || size < 1 || size > MAX_FILE_SIZE) return 'File must be between 1 byte and 10 MB';
  if (sharePermission !== 'true') return 'You must confirm that you have permission to share this material';
  if (buffer && !hasValidSignature(mimeType, buffer)) return 'The selected file does not match its file type';
  return null;
}

function hasValidSignature(mimeType, buffer) {
  if (!Buffer.isBuffer(buffer)) return false;
  if (mimeType === 'application/pdf') return buffer.subarray(0, 5).toString() === '%PDF-';
  if (mimeType === 'image/jpeg') return buffer.length >= 3 && buffer[0] === 0xff && buffer[1] === 0xd8 && buffer[2] === 0xff;
  if (mimeType === 'image/png') return buffer.length >= 8 && buffer.subarray(0, 8).equals(Buffer.from([137,80,78,71,13,10,26,10]));
  return false;
}

module.exports = { ALLOWED_TYPES, RESOURCE_TYPES, MAX_FILE_SIZE, validateResourceUpload, hasValidSignature };
