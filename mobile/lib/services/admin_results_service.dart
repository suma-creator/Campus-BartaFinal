import 'api_client.dart';

class AdminResultSheet {
  final String id, batch, status, teacherStatus, examinerStatus, partAStatus, partBStatus, courseType, code, title;
  final int semesterNo;
  const AdminResultSheet({required this.id, required this.batch, required this.status,
    required this.teacherStatus, required this.examinerStatus, required this.partAStatus,
    required this.partBStatus, required this.courseType, required this.code,
    required this.title, required this.semesterNo});
  bool get readyToPreview => courseType == 'sessional'
      ? teacherStatus == 'submitted' && examinerStatus == 'submitted'
      : teacherStatus == 'submitted' && partAStatus == 'submitted' && partBStatus == 'submitted';
  bool get canPublish => status == 'submitted' && readyToPreview;
  factory AdminResultSheet.fromJson(Map<String, dynamic> j) => AdminResultSheet(
    id: j['id'].toString(), batch: j['batch'].toString(), status: j['status'].toString(),
    teacherStatus: j['teacher_status'].toString(), examinerStatus: j['examiner_status'].toString(),
    partAStatus: (j['part_a_status'] ?? 'draft').toString(),
    partBStatus: (j['part_b_status'] ?? 'draft').toString(),
    courseType: (j['course_type'] ?? 'theory').toString(),
    code: j['code'].toString(), title: j['title'].toString(),
    semesterNo: (j['semester_no'] as num).toInt());
}

class AdminResultsService {
  static Future<List<AdminResultSheet>> load({String? status}) async {
    final data = await ApiClient.get('/admin/sheets${status == null ? '' : '?status=$status'}');
    if (data is! Map || data['sheets'] is! List) throw ApiException('Server response সঠিক নয়।');
    return (data['sheets'] as List)
      .map((e) => AdminResultSheet.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }
  static Future<Map<String, dynamic>> preview(String id) async {
    final data = await ApiClient.get('/admin/sheets/$id/preview');
    if (data is! Map) throw ApiException('Preview response সঠিক নয়।');
    return Map<String, dynamic>.from(data);
  }
  static Future<void> publish(String id) async { await ApiClient.post('/admin/sheets/$id/publish'); }
  static Future<void> correction(String id, {required String component, required String reason}) async {
    await ApiClient.post('/admin/sheets/$id/correction', body: {'component': component, 'reason': reason});
  }
}
