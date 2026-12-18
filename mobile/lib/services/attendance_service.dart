import 'api_client.dart';

double _number(dynamic value) => value is num ? value.toDouble() : 0;
int _integer(dynamic value) => value is num ? value.toInt() : 0;

class StudentAttendanceCourse {
  final String courseId, code, title;
  final int semesterNo, held, present, absent;
  final double percent, marks;

  const StudentAttendanceCourse({
    required this.courseId, required this.code, required this.title,
    required this.semesterNo, required this.held, required this.present,
    required this.absent, required this.percent, required this.marks,
  });

  factory StudentAttendanceCourse.fromJson(Map<String, dynamic> json) =>
      StudentAttendanceCourse(
        courseId: json['course_id'].toString(),
        code: json['code'].toString(),
        title: json['title'].toString(),
        semesterNo: _integer(json['semester_no']),
        held: _integer(json['held']),
        present: _integer(json['present']),
        absent: _integer(json['absent']),
        percent: _number(json['attendance_percent']),
        marks: _number(json['attendance_marks']),
      );
}

class TeacherAttendanceAssignment {
  final String id, batch, code, title, role, teacherStatus;
  const TeacherAttendanceAssignment({
    required this.id, required this.batch, required this.code,
    required this.title, required this.role, required this.teacherStatus,
  });

  factory TeacherAttendanceAssignment.fromJson(Map<String, dynamic> json) =>
      TeacherAttendanceAssignment(
        id: json['id'].toString(),
        batch: json['batch'].toString(),
        code: json['code'].toString(),
        title: json['title'].toString(),
        role: json['role'].toString(),
        teacherStatus: json['teacher_status']?.toString() ?? (json['submitted_at'] != null ? 'submitted' : 'draft'),
      );
}

class TeacherAttendanceStudent {
  final String id, loginId, name;
  final bool? present;
  const TeacherAttendanceStudent({
    required this.id, required this.loginId, required this.name, required this.present,
  });

  factory TeacherAttendanceStudent.fromJson(Map<String, dynamic> json) =>
      TeacherAttendanceStudent(
        id: json['id'].toString(),
        loginId: json['login_id'].toString(),
        name: json['name'].toString(),
        present: json['present'] is bool ? json['present'] as bool : null,
      );
}

class AttendanceService {
  static Future<List<StudentAttendanceCourse>> loadStudentAttendance() async {
    final data = await ApiClient.get('/me/attendance');
    if (data is! Map || data['attendance'] is! List) {
      throw ApiException('Unexpected attendance response from server.');
    }
    return (data['attendance'] as List)
        .map((item) => StudentAttendanceCourse.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  static Future<List<TeacherAttendanceAssignment>> loadTeacherAssignments() async {
    final data = await ApiClient.get('/sheets/mine');
    if (data is! Map || data['sheets'] is! List) {
      throw ApiException('Unexpected assigned-course response from server.');
    }
    final theory = (data['sheets'] as List)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .where((item) => item['role'] == 'course_teacher')
        // Theory attendance is a separate responsibility from marks submission.
        .map((item) => TeacherAttendanceAssignment.fromJson({
          ...item,
          'teacher_status': 'draft',
        }))
        .toList();
    final sessionalData = await ApiClient.get('/sheets/sessional/mine');
    if (sessionalData is! Map || sessionalData['assignments'] is! List) {
      throw ApiException('Unexpected assigned Sessional attendance response.');
    }
    final sessional = (sessionalData['assignments'] as List)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .where((item) => item['component_key'] == 'attendance')
        .map((item) => TeacherAttendanceAssignment.fromJson({
          ...item,
          'role': 'course_teacher',
          'teacher_status': item['submitted_at'] != null ? 'submitted' : 'draft',
        }))
        .toList();
    return [...theory, ...sessional];
  }

  static Future<List<TeacherAttendanceStudent>> loadSession({
    required String sheetId, required DateTime date, required int classNo,
  }) async {
    final day = date.toIso8601String().substring(0, 10);
    final data = await ApiClient.get('/sheets/$sheetId/attendance?class_date=$day&class_no=$classNo');
    if (data is! Map || data['students'] is! List) {
      throw ApiException('Unexpected class attendance response from server.');
    }
    return (data['students'] as List)
        .map((item) => TeacherAttendanceStudent.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  static Future<void> saveSession({
    required String sheetId, required DateTime date, required int classNo,
    required Map<String, bool> records,
  }) async {
    final day = date.toIso8601String().substring(0, 10);
    await ApiClient.post('/sheets/$sheetId/attendance', body: {
      'class_date': day,
      'class_no': classNo,
      'records': records.entries.map((entry) => {
        'student_id': entry.key, 'present': entry.value,
      }).toList(),
    });
  }
}
