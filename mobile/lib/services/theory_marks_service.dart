import 'api_client.dart';

class TheoryAssignment {
  final String id;
  final String batch;
  final String status;
  final String teacherStatus;
  final String examinerStatus;
  final String code;
  final String title;
  final double credit;
  final String role;
  final String finalPart;

  const TheoryAssignment({
    required this.id,
    required this.batch,
    required this.status,
    required this.teacherStatus,
    required this.examinerStatus,
    required this.code,
    required this.title,
    required this.credit,
    required this.role,
    required this.finalPart,
  });

  factory TheoryAssignment.fromJson(Map<String, dynamic> json) =>
      TheoryAssignment(
        id: json['id'].toString(),
        batch: json['batch'].toString(),
        status: json['status'].toString(),
        teacherStatus: json['teacher_status'].toString(),
        examinerStatus: json['examiner_status'].toString(),
        code: json['code'].toString(),
        title: json['title'].toString(),
        credit: (json['credit'] as num?)?.toDouble() ?? 0,
        role: json['role'].toString(),
        finalPart: json['final_part'].toString(),
      );

  bool get locked =>
      (role == 'course_teacher' ? teacherStatus : examinerStatus) != 'draft';
  String get finalPartLabel => 'Part $finalPart';
}

class TheorySheetDetail {
  final String id;
  final String batch;
  final String role;
  final String finalPart;
  final bool locked;
  final String code;
  final String title;
  final double credit;
  final List<Map<String, dynamic>> students;

  const TheorySheetDetail({
    required this.id,
    required this.batch,
    required this.role,
    required this.finalPart,
    required this.locked,
    required this.code,
    required this.title,
    required this.credit,
    required this.students,
  });

  List<String> get markFields => role == 'course_teacher'
      ? ['ct1', 'ct2', 'ct3', 'ct4', 'part_${finalPart.toLowerCase()}']
      : ['part_${finalPart.toLowerCase()}'];

  factory TheorySheetDetail.fromJson(Map<String, dynamic> json) {
    final sheet = Map<String, dynamic>.from(json['sheet'] as Map);
    final course = Map<String, dynamic>.from(sheet['course'] as Map);
    return TheorySheetDetail(
      id: sheet['id'].toString(),
      batch: sheet['batch'].toString(),
      role: sheet['my_role'].toString(),
      finalPart: sheet['my_final_part'].toString(),
      locked: sheet['locked'] == true,
      code: course['code'].toString(),
      title: course['title'].toString(),
      credit: (course['credit'] as num?)?.toDouble() ?? 0,
      students: (json['students'] as List)
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList(),
    );
  }
}

class TheoryMarksService {
  static Future<List<TheoryAssignment>> loadAssignments() async {
    final data = await ApiClient.get('/sheets/mine');
    if (data is! Map || data['sheets'] is! List) {
      throw ApiException('Could not read your theory course assignments.');
    }
    return (data['sheets'] as List)
        .map((item) => TheoryAssignment.fromJson(
            Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  static Future<TheorySheetDetail> loadSheet(String id) async {
    final data = await ApiClient.get('/sheets/$id');
    if (data is! Map) throw ApiException('Could not read the theory marks sheet.');
    return TheorySheetDetail.fromJson(Map<String, dynamic>.from(data));
  }

  static Future<void> submit(String id) async {
    await ApiClient.post('/sheets/$id/submit');
  }
}
