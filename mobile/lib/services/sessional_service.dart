import 'api_client.dart';

class SessionalAssignment {
  final String id;
  final String batch;
  final String status;
  final String code;
  final String title;
  final double credit;
  final String componentKey;
  final bool submitted;

  const SessionalAssignment({
    required this.id,
    required this.batch,
    required this.status,
    required this.code,
    required this.title,
    required this.credit,
    required this.componentKey,
    required this.submitted,
  });

  factory SessionalAssignment.fromJson(Map<String, dynamic> json) =>
      SessionalAssignment(
        id: json['id'].toString(),
        batch: json['batch'].toString(),
        status: json['status'].toString(),
        code: json['code'].toString(),
        title: json['title'].toString(),
        credit: (json['credit'] as num?)?.toDouble() ?? 0,
        componentKey: json['component_key'].toString(),
        submitted: json['submitted_at'] != null,
      );

  String get componentLabel => SessionalService.labelFor(componentKey);
  double get maxMark => SessionalService.maxFor(componentKey);
}

class SessionalStudentMark {
  final String id;
  final String loginId;
  final String name;
  final double? mark;
  final int? attendanceHeld;
  final int? attendancePresent;

  const SessionalStudentMark({
    required this.id,
    required this.loginId,
    required this.name,
    required this.mark,
    this.attendanceHeld,
    this.attendancePresent,
  });

  factory SessionalStudentMark.fromJson(Map<String, dynamic> json) =>
      SessionalStudentMark(
        id: json['id'].toString(),
        loginId: json['login_id'].toString(),
        name: json['name'].toString(),
        mark: (json['mark'] as num?)?.toDouble(),
        attendanceHeld: (json['attendance_held'] as num?)?.toInt(),
        attendancePresent: (json['attendance_present'] as num?)?.toInt(),
      );
}

class SessionalSheetDetail {
  final String id;
  final String batch;
  final String status;
  final String code;
  final String title;
  final double credit;
  final String componentKey;
  final double componentMax;
  final bool locked;
  final List<SessionalStudentMark> students;
  String get componentLabel => SessionalService.labelFor(componentKey);

  const SessionalSheetDetail({
    required this.id,
    required this.batch,
    required this.status,
    required this.code,
    required this.title,
    required this.credit,
    required this.componentKey,
    required this.componentMax,
    required this.locked,
    required this.students,
  });

  factory SessionalSheetDetail.fromJson(Map<String, dynamic> json) {
    final sheet = Map<String, dynamic>.from(json['sheet'] as Map);
    final course = Map<String, dynamic>.from(sheet['course'] as Map);
    return SessionalSheetDetail(
      id: sheet['id'].toString(),
      batch: sheet['batch'].toString(),
      status: sheet['status'].toString(),
      code: course['code'].toString(),
      title: course['title'].toString(),
      credit: (course['credit'] as num?)?.toDouble() ?? 0,
      componentKey: sheet['component_key'].toString(),
      componentMax: (sheet['component_max'] as num?)?.toDouble() ?? 0,
      locked: sheet['locked'] == true,
      students: (json['students'] as List)
          .map((e) => SessionalStudentMark.fromJson(
              Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }
}

class SessionalService {
  static const _max = {
    'assignment': 30.0,
    'lab_report': 30.0,
    'lab_test': 30.0,
    'presentation': 30.0,
    'attendance': 30.0,
    'lab_quiz': 30.0,
    'lab_final': 120.0,
    'viva': 30.0,
  };

  static const _labels = {
    'assignment': 'Assignment',
    'lab_report': 'Lab Report',
    'lab_test': 'Lab Test',
    'presentation': 'Presentation',
    'attendance': 'Attendance',
    'lab_quiz': 'Lab Quiz',
    'lab_final': 'Lab Final',
    'viva': 'Viva',
  };

  static double maxFor(String key) => _max[key] ?? 0;
  static String labelFor(String key) => _labels[key] ?? key;

  static Future<List<SessionalAssignment>> loadAssignments() async {
    final data = await ApiClient.get('/sheets/sessional/mine');
    if (data is! Map || data['assignments'] is! List) {
      throw ApiException('Could not read sessional assignments.');
    }
    return (data['assignments'] as List)
        .map((e) => SessionalAssignment.fromJson(
            Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  static Future<SessionalSheetDetail> loadSheet(String id, String componentKey) async {
    final data = await ApiClient.get('/sheets/sessional/$id?component_key=$componentKey');
    if (data is! Map) throw ApiException('Could not read the student list.');
    return SessionalSheetDetail.fromJson(Map<String, dynamic>.from(data));
  }

  static Future<void> saveMarks(
      String sheetId, String componentKey, List<Map<String, dynamic>> entries) async {
    await ApiClient.put('/sheets/sessional/$sheetId/marks',
        body: {'component_key': componentKey, 'entries': entries});
  }

  static Future<void> submit(String sheetId, String componentKey) async {
    await ApiClient.post('/sheets/sessional/$sheetId/submit',
        body: {'component_key': componentKey});
  }
}
