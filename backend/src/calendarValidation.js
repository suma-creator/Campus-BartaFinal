const CATEGORIES=new Set(['academic','exam','admission','holiday','event','other']);
function validateAcademicEvent(input={}) {
 const {title,category,starts_at:start,ends_at:end,description,venue,target_batch:batch}=input;
 if(typeof title!=='string'||title.trim().length<3||title.trim().length>160)return 'Title must be 3 to 160 characters';
 if(!CATEGORIES.has(category))return 'Invalid event category';
 if(typeof start!=='string'||!Number.isFinite(Date.parse(start)))return 'A valid start date is required';
 if(end!=null&&(typeof end!=='string'||!Number.isFinite(Date.parse(end))||Date.parse(end)<Date.parse(start)))return 'End date must be after the start date';
 if(description!=null&&(typeof description!=='string'||description.length>5000))return 'Description is too long';
 if(venue!=null&&(typeof venue!=='string'||venue.length>180))return 'Venue is too long';
 if(batch!=null&&(typeof batch!=='string'||!batch.trim()||batch.length>30))return 'Invalid target batch';
 return null;
}
module.exports={CATEGORIES,validateAcademicEvent};