import 'package:flutter_test/flutter_test.dart';
import 'package:campus_barta/services/academic_calendar_service.dart';
import 'package:campus_barta/services/routine_service.dart';

void main() {
  group('CalendarEvent', () {
    test('parses published event details from API JSON', () {
      final event = CalendarEvent.fromJson({
        'id': 'event-1',
        'title': 'Final examination',
        'event_type': 'exam',
        'starts_on': '2027-01-10',
        'ends_on': '2027-01-18',
        'all_day': true,
        'is_published': true,
        'location': 'CSTU',
      });

      expect(event.title, 'Final examination');
      expect(event.eventType, 'exam');
      expect(event.startsOn, '2027-01-10');
      expect(event.endsOn, '2027-01-18');
      expect(event.allDay, isTrue);
      expect(event.isPublished, isTrue);
      expect(event.location, 'CSTU');
    });

    test('serializes event fields for create and update requests', () {
      const event = CalendarEvent(
        id: '',
        title: 'Holiday',
        eventType: 'holiday',
        startsOn: '2027-02-21',
        endsOn: '2027-02-21',
        allDay: true,
        isPublished: false,
      );

      final json = event.toJson();
      expect(json['title'], 'Holiday');
      expect(json['event_type'], 'holiday');
      expect(json['is_published'], isFalse);
    });
  });

  group('RoutineEntry', () {
    test('parses API time values and optional teacher and room fields', () {
      final entry = RoutineEntry.fromJson({
        'id': 'routine-1',
        'batch': '2Y1S',
        'day_of_week': 1,
        'starts_at': '09:25:00',
        'ends_at': '10:40:00',
        'course_code': 'ICT 2101',
        'teacher_initials': 'FR',
        'room': '405',
      });

      expect(entry.batch, '2Y1S');
      expect(entry.dayOfWeek, 1);
      expect(entry.startsAt, '09:25');
      expect(entry.endsAt, '10:40');
      expect(entry.courseCode, 'ICT 2101');
      expect(entry.teacherInitials, 'FR');
      expect(entry.room, '405');
    });
  });
}
