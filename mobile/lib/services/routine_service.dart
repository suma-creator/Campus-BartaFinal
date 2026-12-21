import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'api_client.dart';

class RoutineEntry {
  final String id;
  final String batch;
  final int dayOfWeek;
  final String startsAt;
  final String endsAt;
  final String courseCode;
  final String? teacherInitials;
  final String? teacherId;
  final String? room;

  const RoutineEntry({
    required this.id,
    required this.batch,
    required this.dayOfWeek,
    required this.startsAt,
    required this.endsAt,
    required this.courseCode,
    this.teacherInitials,
    this.teacherId,
    this.room,
  });

  factory RoutineEntry.fromJson(Map<String, dynamic> json) => RoutineEntry(
    id: (json['id'] ?? '').toString(),
    batch: (json['batch'] ?? '').toString(),
    dayOfWeek: int.tryParse((json['day_of_week'] ?? 0).toString()) ?? 0,
    startsAt: _normaliseTime(json['starts_at']),
    endsAt: _normaliseTime(json['ends_at']),
    courseCode: (json['course_code'] ?? '').toString(),
    teacherInitials: json['teacher_initials']?.toString(),
    teacherId: json['teacher_id']?.toString(),
    room: json['room']?.toString(),
  );

  static String _normaliseTime(dynamic value) {
    final raw = (value ?? '').toString();
    return raw.length >= 5 ? raw.substring(0, 5) : raw;
  }

  Map<String, dynamic> toJson() => {
    'id': id, 'batch': batch, 'day_of_week': dayOfWeek,
    'starts_at': startsAt, 'ends_at': endsAt, 'course_code': courseCode,
    'teacher_initials': teacherInitials, 'teacher_id': teacherId, 'room': room,
  };

  Map<String, dynamic> toRequestJson() => {
    'batch': batch, 'day_of_week': dayOfWeek,
    'starts_at': startsAt, 'ends_at': endsAt, 'course_code': courseCode,
    'teacher_initials': teacherInitials, 'teacher_id': teacherId, 'room': room,
  };
}

class RoutineService {
  static const _cacheKey = 'campus_barta_routine_cache_v2';

  static String _cacheKeyFor(String? batch) => '$_cacheKey:${batch ?? 'all'}';

  static Future<List<RoutineEntry>> getEntries({String? batch}) async {
    final cacheKey = _cacheKeyFor(batch);
    final query = batch == null ? '' : '?batch=${Uri.encodeQueryComponent(batch)}';
    try {
      final response = await ApiClient.get('/routine$query');
      final entries = (response['entries'] as List? ?? [])
          .map((e) => RoutineEntry.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(cacheKey, jsonEncode(entries.map((e) => e.toJson()).toList()));
      return entries;
    } catch (_) {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(cacheKey);
      if (raw == null) rethrow;
      final cached = (jsonDecode(raw) as List)
          .map((e) => RoutineEntry.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      return batch == null ? cached : cached.where((e) => e.batch == batch).toList();
    }
  }

  static Future<List<Map<String, dynamic>>> getTeachers() async {
    final response = await ApiClient.get('/routine/teachers');
    return (response['teachers'] as List? ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  static Future<List<String>> getBatches() async {
    try {
      final response = await ApiClient.get('/routine/batches');
      return (response['batches'] as List? ?? []).map((e) => e.toString()).toList();
    } catch (_) {
      return const ['4Y2S', '4Y1S', '3Y2S', '3Y1S', '2Y2S', '2Y1S', '1Y2S', '1Y1S'];
    }
  }

  static Future<void> create(Map<String, dynamic> data) async {
    await ApiClient.post('/routine', body: data);
  }

  static Future<void> update(String id, Map<String, dynamic> data) async {
    await ApiClient.put('/routine/$id', body: data);
  }

  static Future<void> delete(String id) async {
    await ApiClient.delete('/routine/$id');
  }
}
