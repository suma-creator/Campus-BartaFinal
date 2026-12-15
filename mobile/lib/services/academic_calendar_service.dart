import 'api_client.dart';

class CalendarEvent {
  final String id, title, eventType, startsOn, endsOn;
  final String? description, location;
  final bool allDay, isPublished;
  const CalendarEvent({required this.id, required this.title, required this.eventType, required this.startsOn, required this.endsOn, required this.allDay, required this.isPublished, this.description, this.location});
  factory CalendarEvent.fromJson(Map<String, dynamic> j) => CalendarEvent(
    id:j['id'].toString(), title:j['title'].toString(), eventType:j['event_type']?.toString() ?? 'academic',
    startsOn:j['starts_on'].toString(), endsOn:j['ends_on'].toString(), allDay:j['all_day']==true,
    isPublished:j['is_published']!=false, description:j['description']?.toString(), location:j['location']?.toString());
  Map<String,dynamic> toJson()=>{'title':title,'event_type':eventType,'starts_on':startsOn,'ends_on':endsOn,'all_day':allDay,'is_published':isPublished,'description':description,'location':location};
}
class AcademicCalendarService {
  static Future<List<CalendarEvent>> load() async {
    final d=await ApiClient.get('/calendar');
    if(d is! Map || d['events'] is! List) throw ApiException('Unexpected academic calendar response.');
    return (d['events'] as List).map((e)=>CalendarEvent.fromJson(Map<String,dynamic>.from(e as Map))).toList();
  }
  static Future<void> save(CalendarEvent e,{bool create=false}) async {
    if(create){await ApiClient.post('/calendar',body:e.toJson());}
    else {await ApiClient.put('/calendar/${e.id}',body:e.toJson());}
  }
  static Future<void> delete(String id) async { await ApiClient.delete('/calendar/$id'); }
}