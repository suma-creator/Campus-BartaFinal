import 'api_client.dart';

class TheoryAssignment {
  final String id;
  final String taskKey;
  final String batch;
  final String status;
  final String code;
  final String title;
  final double credit;
  final String role;
  final String finalPart;

  const TheoryAssignment({
    required this.id, required this.taskKey, required this.batch,
    required this.status, required this.code, required this.title,
    required this.credit, required this.role, required this.finalPart,
  });

  factory TheoryAssignment.fromJson(Map<String, dynamic> json, {String? part}) {
    final taskPart = part ?? '';
    final role = taskPart.isEmpty ? json['role'].toString() : 'final_part_teacher';
    final status = taskPart.isEmpty
        ? (json['teacher_status'] ?? 'draft').toString()
        : (json['part_${taskPart.toLowerCase()}_status'] ?? 'draft').toString();
    return TheoryAssignment(
      id: json['id'].toString(),
      taskKey: '${json['id']}:$role:$taskPart',
      batch: json['batch'].toString(), status: status,
      code: json['code'].toString(), title: json['title'].toString(),
      credit: (json['credit'] as num?)?.toDouble() ?? 0,
      role: role, finalPart: taskPart.isEmpty ? (json['final_part'] ?? '').toString() : taskPart,
    );
  }

  bool get locked => status != 'draft';
  String get finalPartLabel => 'Part $finalPart';
}

class TheorySheetDetail {
  final String id, batch, role, finalPart, status, code, title;
  final bool locked;
  final double credit;
  final List<Map<String, dynamic>> students;

  const TheorySheetDetail({
    required this.id, required this.batch, required this.role,
    required this.finalPart, required this.status, required this.locked,
    required this.code, required this.title, required this.credit,
    required this.students,
  });

  List<String> get markFields => role == 'course_teacher'
      ? ['ct1', 'ct2', 'ct3', 'ct4']
      : ['part_${finalPart.toLowerCase()}'];

  factory TheorySheetDetail.fromJson(Map<String, dynamic> json, {String? part}) {
    final sheet = Map<String, dynamic>.from(json['sheet'] as Map);
    final course = Map<String, dynamic>.from(sheet['course'] as Map);
    final taskRole = part == null ? sheet['my_role'].toString() : 'final_part_teacher';
    final taskPart = part ?? sheet['my_final_part'].toString();
    final status = part == null
        ? (sheet['locked'] == true ? 'submitted' : 'draft')
        : (sheet['status'] ?? 'draft').toString();
    return TheorySheetDetail(
      id: sheet['id'].toString(), batch: sheet['batch'].toString(),
      role: taskRole, finalPart: taskPart, status: status,
      locked: part == null ? sheet['locked'] == true : sheet['locked'] == true,
      code: course['code'].toString(), title: course['title'].toString(),
      credit: (course['credit'] as num?)?.toDouble() ?? 0,
      students: (json['students'] as List)
          .map((item) => Map<String, dynamic>.from(item as Map)).toList(),
    );
  }
}

class TheoryMarksService {
  static Future<List<TheoryAssignment>> loadAssignments() async {
    final legacy = await ApiClient.get('/sheets/mine');
    final parts = await ApiClient.get('/sheets/final-parts/mine');
    if (legacy is! Map || parts is! Map) throw ApiException('Could not read your assignments.');
    final result = <TheoryAssignment>[];
    for (final item in (legacy['sheets'] as List? ?? const [])) {
      final row = Map<String, dynamic>.from(item as Map);
      if (row['role'] == 'course_teacher') {
        result.add(TheoryAssignment.fromJson(row));
      }
    }
    for (final item in (parts['assignments'] as List? ?? const [])) {
      final row = Map<String, dynamic>.from(item as Map);
      result.add(TheoryAssignment.fromJson(row, part: row['part'].toString()));
    }
    return result;
  }

  static Future<TheorySheetDetail> loadSheet(TheoryAssignment assignment) async {
    final isPart = assignment.role == 'final_part_teacher';
    final data = isPart
        ? await ApiClient.get('/sheets/final-parts/${assignment.id}?part=${assignment.finalPart}')
        : await ApiClient.get('/sheets/${assignment.id}');
    if (data is! Map) throw ApiException('Could not read the theory marks sheet.');
    return TheorySheetDetail.fromJson(Map<String, dynamic>.from(data),
        part: isPart ? assignment.finalPart : null);
  }

  static Future<void> submit(TheorySheetDetail detail) async {
    if (detail.role == 'final_part_teacher') {
      await ApiClient.post('/sheets/final-parts/${detail.id}/submit',
          body: {'part': detail.finalPart});
    } else {
      await ApiClient.post('/sheets/${detail.id}/submit');
    }
  }
}
