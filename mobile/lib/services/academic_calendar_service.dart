import 'api_client.dart';

class CalendarEvent {
  final String id, title, eventType, startsOn, endsOn;
  final String? description, location;
  final bool allDay, isPublished;

  const CalendarEvent({
    required this.id,
    required this.title,
    required this.eventType,
    required this.startsOn,
    required this.endsOn,
    required this.allDay,
    required this.isPublished,
    this.description,
    this.location,
  });

  factory CalendarEvent.fromJson(Map<String, dynamic> json) => CalendarEvent(
        id: json['id'].toString(),
        title: json['title'].toString(),
        eventType: json['event_type']?.toString() ?? 'academic',
        startsOn: json['starts_on'].toString(),
        endsOn: json['ends_on'].toString(),
        allDay: json['all_day'] == true,
        isPublished: json['is_published'] != false,
        description: json['description']?.toString(),
        location: json['location']?.toString(),
      );

  Map<String, dynamic> toJson() => {
        'title': title,
        'event_type': eventType,
        'starts_on': startsOn,
        'ends_on': endsOn,
        'all_day': allDay,
        'is_published': isPublished,
        'description': description,
        'location': location,
      };
}

class AcademicCalendarService {
  static Future<List<CalendarEvent>> load({DateTime? month}) async {
    var path = '/calendar';
    if (month != null) {
      final from = DateTime(month.year, month.month, 1);
      final to = DateTime(month.year, month.month + 1, 0);
      String iso(DateTime date) =>
          '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      path = '/calendar?from=${iso(from)}&to=${iso(to)}';
    }
    final data = await ApiClient.get(path);
    if (data is! Map || data['events'] is! List) {
      throw ApiException('Unexpected academic calendar response.');
    }
    return (data['events'] as List)
        .map((event) => CalendarEvent.fromJson(
            Map<String, dynamic>.from(event as Map)))
        .toList();
  }

  static Future<void> save(CalendarEvent event, {bool create = false}) async {
    if (create) {
      await ApiClient.post('/calendar', body: event.toJson());
    } else {
      await ApiClient.put('/calendar/${event.id}', body: event.toJson());
    }
  }

  static Future<void> delete(String id) async {
    await ApiClient.delete('/calendar/$id');
  }
}
