import 'api_client.dart';

class TheoryAssignment {
  final String id, batch, status, code, title, role, finalPart;
  final double credit;
  final bool independentFinalPart, locked;
  const TheoryAssignment({required this.id, required this.batch, required this.status, required this.code,
    required this.title, required this.credit, required this.role, required this.finalPart,
    required this.independentFinalPart, required this.locked});
  String get key => '$id:${independentFinalPart ? 'part-$finalPart' : role}';

  factory TheoryAssignment.fromJson(Map<String, dynamic> json, {bool independent = false}) {
    final part = (independent ? json['part'] : json['final_part']).toString();
    final role = json['role']?.toString() ?? (independent ? '' : 'course_teacher');
    if (independent && role != 'course_teacher' && role != 'examiner') {
      throw const FormatException('Admin assignment is incomplete: Course Teacher/Examiner role is missing.');
    }
    final status = independent
        ? (part == 'CT' ? json['teacher_status'] : json['part_${part.toLowerCase()}_status']).toString()
        : json['status'].toString();
    final locked = independent ? status != 'draft' :
      (role == 'course_teacher' ? json['teacher_status'] : json['examiner_status']).toString() != 'draft';
    return TheoryAssignment(id: json['id'].toString(), batch: json['batch'].toString(), status: status,
      code: json['code'].toString(), title: json['title'].toString(),
      credit: (json['credit'] as num?)?.toDouble() ?? 0, role: role, finalPart: part,
      independentFinalPart: independent, locked: locked);
  }
}

class TheorySheetDetail {
  final String id, batch, role, finalPart, code, title;
  final double credit;
  final bool locked, independentFinalPart, ctLocked;
  final List<Map<String, dynamic>> students;
  const TheorySheetDetail({required this.id, required this.batch, required this.role, required this.finalPart,
    required this.locked, required this.code, required this.title, required this.credit,
    required this.students, required this.independentFinalPart, required this.ctLocked});
  List<String> get markFields => finalPart == 'CT'
      ? ['ct1', 'ct2', 'ct3', 'ct4']
      : role == 'course_teacher'
          ? [...(ctLocked ? const <String>[] : const ['ct1', 'ct2', 'ct3', 'ct4']), 'part_${finalPart.toLowerCase()}']
          : ['part_${finalPart.toLowerCase()}'];

  factory TheorySheetDetail.fromJson(Map<String, dynamic> json, {bool independent = false}) {
    final sheet = Map<String, dynamic>.from(json['sheet'] as Map);
    final course = Map<String, dynamic>.from(sheet['course'] as Map);
    final part = (independent ? sheet['part'] : sheet['my_final_part']).toString();
    final role = sheet['my_role']?.toString() ?? (independent ? '' : 'course_teacher');
    if (independent && role != 'course_teacher' && role != 'examiner') {
      throw const FormatException('Admin assignment is incomplete: teacher role is missing.');
    }
    return TheorySheetDetail(id: sheet['id'].toString(), batch: sheet['batch'].toString(),
      role: role, finalPart: part,
      locked: sheet['locked'] == true, ctLocked: sheet['ct_locked'] == true,
      code: course['code'].toString(), title: course['title'].toString(),
      credit: (course['credit'] as num?)?.toDouble() ?? 0,
      students: (json['students'] as List).map((x) => Map<String, dynamic>.from(x as Map)).toList(),
      independentFinalPart: independent, ctLocked: sheet['ct_locked'] == true);
  }
}

class TheoryMarksService {
  static Future<List<TheoryAssignment>> loadAssignments() async {
    final independent = await ApiClient.get('/sheets/final-parts/mine');
    if (independent is! Map || independent['assignments'] is! List) {
      throw ApiException('Could not read your theory course assignments.');
    }
    return (independent['assignments'] as List)
        .map((x) => TheoryAssignment.fromJson(Map<String, dynamic>.from(x as Map), independent: true))
        .toList();
  }
  static Future<TheorySheetDetail> loadSheet(TheoryAssignment assignment) async {
    final path = assignment.independentFinalPart
      ? '/sheets/final-parts/${assignment.id}?part=${assignment.finalPart}' : '/sheets/${assignment.id}';
    final data = await ApiClient.get(path);
    if (data is! Map) throw ApiException('Could not read the theory marks sheet.');
    return TheorySheetDetail.fromJson(Map<String, dynamic>.from(data), independent: assignment.independentFinalPart);
  }
  static Future<void> submit(TheorySheetDetail detail) async {
    if (detail.independentFinalPart) {
      await ApiClient.post('/sheets/final-parts/${detail.id}/submit', body: {'part': detail.finalPart});
    } else {
      await ApiClient.post('/sheets/${detail.id}/submit');
    }
  }
}
