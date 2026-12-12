const test=require('node:test');const assert=require('node:assert/strict');
const {validateAcademicEvent}=require('../src/calendarValidation');
const valid={title:'Semester Final Examination',category:'exam',starts_at:'2027-01-10T09:00:00+06:00',ends_at:'2027-01-10T12:00:00+06:00',target_batch:'2022-23'};
test('accepts valid calendar event',()=>assert.equal(validateAcademicEvent(valid),null));
test('rejects short title and invalid category',()=>{assert.match(validateAcademicEvent({...valid,title:'x'}),/Title/);assert.match(validateAcademicEvent({...valid,category:'party'}),/category/);});
test('rejects invalid date and end before start',()=>{assert.match(validateAcademicEvent({...valid,starts_at:'bad'}),/start date/);assert.match(validateAcademicEvent({...valid,ends_at:'2027-01-09T09:00:00+06:00'}),/after/);});
test('rejects long descriptions and invalid batch',()=>{assert.match(validateAcademicEvent({...valid,description:'x'.repeat(5001)}),/Description/);assert.match(validateAcademicEvent({...valid,target_batch:' '.repeat(31)}),/batch/);});