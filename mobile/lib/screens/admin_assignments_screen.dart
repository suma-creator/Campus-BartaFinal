import 'package:flutter/material.dart';

import '../services/api_client.dart';
import '../theme/app_colors.dart';

class AdminAssignmentsScreen extends StatefulWidget {
  const AdminAssignmentsScreen({super.key});

  @override
  State<AdminAssignmentsScreen> createState() => _AdminAssignmentsScreenState();
}

class _AdminAssignmentsScreenState extends State<AdminAssignmentsScreen> {
  List<Map<String, dynamic>> _courses = [];
  List<Map<String, dynamic>> _teachers = [];
  List<Map<String, dynamic>> _assignments = [];
  List<Map<String, dynamic>> _componentAssignments = [];
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final deptData = await ApiClient.get('/admin/departments');
      if (deptData is! Map || deptData['departments'] is! List || (deptData['departments'] as List).isEmpty) {
        throw ApiException('ICT Department পাওয়া যায়নি।');
      }
      final departments = (deptData['departments'] as List)
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
      final department = departments.cast<Map<String, dynamic>?>().firstWhere(
        (item) =>
            item?['code']?.toString().toUpperCase() == 'ICT' ||
            item?['name']?.toString().toLowerCase().contains('ict') == true,
        orElse: () => null,
      );
      if (department == null) {
        throw ApiException('ICT Department পাওয়া যায়নি।');
      }
      final departmentId = department['id'].toString();

      final responses = await Future.wait([
        ApiClient.get('/admin/courses?department_id=$departmentId&include_inactive=true'),
        ApiClient.get('/admin/users/teachers?department_id=$departmentId'),
        ApiClient.get('/admin/final-part-assignments'),
        ApiClient.get('/admin/component-assignments'),
      ]);
      final courseData = responses[0];
      final teacherData = responses[1];
      final assignmentData = responses[2];
      final componentData = responses[3];
      if (courseData is! Map || courseData['courses'] is! List ||
          teacherData is! Map || teacherData['teachers'] is! List ||
          assignmentData is! Map || assignmentData['assignments'] is! List ||
          componentData is! Map || componentData['assignments'] is! List) {
        throw ApiException('Assignment data সঠিকভাবে পাওয়া যায়নি।');
      }
      if (!mounted) return;
      setState(() {
        _courses = (courseData['courses'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _teachers = (teacherData['teachers'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _assignments = (assignmentData['assignments'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _componentAssignments = (componentData['assignments'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openForm({Map<String, dynamic>? existing}) async {
    if (_courses.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("ICT Department-এর Course Catalogue থেকে কোনো Course পাওয়া যায়নি। Course Management-এ Department 'ICT' নির্বাচন করে তালিকাটি দেখুন।")));
      return;
    }
    if (_teachers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('কোনো active ICT Teacher account পাওয়া যায়নি।')));
      return;
    }
    final initialCourseId = existing?['course_id']?.toString() ?? _courses.first['id'].toString();
    final initialCourse = _courses.firstWhere(
      (c) => c['id'].toString() == initialCourseId,
      orElse: () => <String, dynamic>{},
    );
    if (_teachers.length < 2 && initialCourse['course_type'] != 'sessional') {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Theory course-এর জন্য আলাদা Course Teacher ও Examiner হিসেবে অন্তত ২ জন active ICT Teacher প্রয়োজন।')));
      return;
    }

    String? courseId = existing?['course_id']?.toString();
    courseId ??= _courses.first['id'].toString();
    String? courseTeacherId = existing?['course_teacher_id']?.toString();
    if (courseTeacherId == null || !_teachers.any((t) => t['id'].toString() == courseTeacherId)) {
      courseTeacherId = _teachers.first['id'].toString();
    }
    String? examinerId = existing?['examiner_id']?.toString();
    final selectedExistingCourse = _courses.firstWhere((c) => c['id'].toString() == courseId, orElse: () => <String, dynamic>{});
    final initiallySessional = selectedExistingCourse['course_type'] == 'sessional';
    if (!initiallySessional &&
        (examinerId == null || examinerId == courseTeacherId || !_teachers.any((t) => t['id'].toString() == examinerId))) {
      final alternatives = _teachers.where((t) => t['id'].toString() != courseTeacherId).toList();
      examinerId = alternatives.isEmpty ? null : alternatives.first['id'].toString();
    }
    String partAAssignee = existing?['part_a_assignee']?.toString() ?? 'course_teacher';
    String partBAssignee = existing?['part_b_assignee']?.toString() ?? 'examiner';
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          final selected = _courses.firstWhere((c) => c['id'].toString() == courseId, orElse: () => <String, dynamic>{});
          final sessional = selected['course_type'] == 'sessional';
          return AlertDialog(
          title: Text(sessional ? 'Sessional Teacher Assignment' : (existing == null ? 'Assign Teachers' : 'Edit Assignment')),
          content: SizedBox(
            width: 440,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  DropdownButtonFormField<String>(
                    value: courseId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Course · ICT · Batch 2022–23'),
                    items: _courses.map((c) => DropdownMenuItem(
                      value: c['id'].toString(),
                      child: Text('${c['code']} · ${c['title']}', overflow: TextOverflow.ellipsis),
                    )).toList(),
                    onChanged: (v) { if (v != null) setDialogState(() {
                      courseId = v;
                      courseTeacherId = _teachers.isNotEmpty ? _teachers.first['id'].toString() : null;
                      examinerId = _teachers.length > 1
                          ? _teachers.firstWhere((t) => t['id'].toString() != courseTeacherId)['id'].toString()
                          : null;
                    }); },
                    validator: (v) => v == null ? 'Course নির্বাচন করুন' : null,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: courseTeacherId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Course Teacher'),
                    items: _teachers.map((t) => DropdownMenuItem(
                      value: t['id'].toString(), child: Text('${t['name']} · ${t['login_id']}'),
                    )).toList(),
                    onChanged: (v) => setDialogState(() {
                      courseTeacherId = v;
                      if (examinerId == courseTeacherId) {
                        final alternatives = _teachers.where((t) => t['id'].toString() != courseTeacherId).toList();
                        examinerId = alternatives.isEmpty ? null : alternatives.first['id'].toString();
                      }
                    }),
                    validator: (v) => v == null || !_teachers.any((t) => t['id'].toString() == v)
                        ? 'একজন Course Teacher নির্বাচন করুন' : null,
                  ),
                  if (!sessional) ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: examinerId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Examiner'),
                    items: _teachers.where((t) => t['id'].toString() != courseTeacherId).map((t) => DropdownMenuItem(
                      value: t['id'].toString(), child: Text('${t['name']} · ${t['login_id']}'),
                    )).toList(),
                    onChanged: (v) => setDialogState(() => examinerId = v),
                    validator: (v) => v == null || v == courseTeacherId || !_teachers.any((t) => t['id'].toString() == v)
                        ? 'Course Teacher থেকে আলাদা একজন Examiner নির্বাচন করুন' : null,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: partAAssignee,
                    decoration: const InputDecoration(labelText: 'Final Part A assigned to'),
                    items: const [
                      DropdownMenuItem(value: 'course_teacher', child: Text('Course Teacher')),
                      DropdownMenuItem(value: 'examiner', child: Text('Examiner')),
                    ],
                    onChanged: (v) { if (v != null) setDialogState(() => partAAssignee = v); },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: partBAssignee,
                    decoration: const InputDecoration(labelText: 'Final Part B assigned to'),
                    items: const [
                      DropdownMenuItem(value: 'course_teacher', child: Text('Course Teacher')),
                      DropdownMenuItem(value: 'examiner', child: Text('Examiner')),
                    ],
                    onChanged: (v) { if (v != null) setDialogState(() => partBAssignee = v); },
                  ),
                  const SizedBox(height: 8),
                  Text('Course Teacher সবসময় CT-1 থেকে CT-4-এর দায়িত্বে থাকবেন। Final Part A ও B-এর দায়িত্ব আলাদাভাবে নির্বাচন করুন।',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.gray)),
                  const SizedBox(height: 8),
                  const Text('শুধু ICT Department-এর 2022–23 Batch-এর জন্য।', style: TextStyle(fontSize: 12)),
                  ] else ...[
                    const SizedBox(height: 8),
                    Text('এই একজন শিক্ষকই Sessional-এর সাতটি component-এর marks দেবেন। Examiner প্রয়োজন নেই.', style: Theme.of(context).textTheme.bodySmall),
                  ],
                ]),
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
            FilledButton(onPressed: _saving ? null : () {
              if (formKey.currentState!.validate() && courseTeacherId != null && (sessional || (examinerId != null && courseTeacherId != examinerId))) {
                Navigator.pop(dialogContext, true);
              }
            }, child: const Text('Save Assignment')),
          ],
        );
      },
    ));

    if (saved == true && mounted) {
      final chosen = _courses.firstWhere((c) => c['id'].toString() == courseId);
      if (chosen['course_type'] == 'sessional') {
        await _saveSessional(courseId!, courseTeacherId!);
      } else {
        await _save(courseId!, courseTeacherId!, examinerId!, partAAssignee, partBAssignee);
      }
    }
  }

  Future<void> _deleteAssignment({
    required String courseId,
    required bool sessional,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete teacher assignment?'),
        content: Text(
          sessional
              ? 'এই Sessional course-এর Course Teacher assignment মুছে যাবে।'
              : 'এই Theory course-এর Course Teacher, Examiner এবং Part A/B duty assignment মুছে যাবে।',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete assignment'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() { _saving = true; _error = null; });
    try {
      await ApiClient.delete(
        sessional ? '/admin/component-assignments' : '/admin/final-part-assignments',
        body: {'course_id': courseId, 'batch': '2022-23'},
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Teacher assignment মুছে ফেলা হয়েছে।')),
      );
      await _load();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveSessional(String courseId, String teacherId) async {
    setState(() { _saving = true; _error = null; });
    try {
      const keys = ['assignment_lab_report','lab_test','presentation','attendance','lab_quiz','lab_final','viva'];
      await ApiClient.post('/admin/component-assignments', body: {
        'course_id': courseId, 'batch': '2022-23',
        'assignments': keys.map((key) => {'component_key': key, 'teacher_id': teacherId}).toList(),
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('একজন Course Teacher সাতটি Sessional component-এর জন্য assign হয়েছেন।')));
      await _load();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _save(String courseId, String teacherId, String examinerId, String partAAssignee, String partBAssignee) async {
    setState(() { _saving = true; _error = null; });
    try {
      await ApiClient.post('/admin/final-part-assignments', body: {
        'course_id': courseId,
        'batch': '2022-23',
        'course_teacher_id': teacherId,
        'examiner_id': examinerId,
        'part_a_assignee': partAAssignee,
        'part_b_assignee': partBAssignee,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Teacher assignment সংরক্ষণ হয়েছে।')));
      await _load();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Teacher Assignment · 2022–23'),
        actions: [IconButton(onPressed: _loading ? null : _load, icon: const Icon(Icons.refresh))],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _saving ? null : () => _openForm(),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Assign Teacher'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                children: [
                  Card(child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('ICT · 2022–23 Batch', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 5),
                      Text('Theory course-এ Course Teacher ও Examiner; Sessional course-এ শুধু একজন Course Teacher সাতটি component-এর দায়িত্বে থাকবেন.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.gray)),
                      const SizedBox(height: 8),
                      Text('${_assignments.length}টি Course-এ Assignment করা হয়েছে',
                        style: Theme.of(context).textTheme.labelLarge),
                    ]),
                  )),
                  if (_error != null) Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  ),
                  if (_assignments.isEmpty)
                    const Card(child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('এখনো কোনো Teacher Assignment নেই। অন্তত ২টি ICT Teacher Account এবং Course তৈরি হলে Assignment শুরু করুন।'),
                    )),
                  ..._assignments.map((a) => Card(
                    child: ListTile(
                      leading: CircleAvatar(backgroundColor: AppColors.primary.withOpacity(.2),
                        child: const Icon(Icons.menu_book_outlined, color: AppColors.charcoal)),
                      title: Text('${a['code']} · ${a['title']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text('Course Teacher: ${a['course_teacher_name'] ?? 'Not assigned'}\nExaminer: ${a['examiner_name'] ?? 'Not assigned'}\nPart A: ${a['part_a_assignee'] == 'course_teacher' ? 'Course Teacher' : a['part_a_assignee'] == 'examiner' ? 'Examiner' : 'Not assigned'} · Part B: ${a['part_b_assignee'] == 'course_teacher' ? 'Course Teacher' : a['part_b_assignee'] == 'examiner' ? 'Examiner' : 'Not assigned'}'),
                      isThreeLine: true,
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(icon: const Icon(Icons.edit_outlined), onPressed: _saving ? null : () => _openForm(existing: a)),
                          IconButton(icon: const Icon(Icons.delete_outline, color: Colors.red), onPressed: _saving ? null : () => _deleteAssignment(courseId: a['course_id'].toString(), sessional: false)),
                        ],
                      ),
                    ),
                  )),
                  ..._componentAssignments
                      .where((a) =>
                          a['batch']?.toString() == '2022-23' &&
                          a['component_key'] == 'assignment_lab_report')
                      .map((assigned) => Card(
                            child: ListTile(
                              leading: const Icon(Icons.science_outlined),
                              title: Text(
                                '${assigned['code'] ?? 'Unknown code'} · ${assigned['title'] ?? 'Unknown subject'}',
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                              subtitle: Text(
                                'Sessional · একক Course Teacher: ${assigned['teacher_name'] ?? 'Not assigned'}',
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.edit_outlined),
                                    onPressed: _saving ? null : () => _openForm(existing: {
                                      'course_id': assigned['course_id'],
                                      'course_teacher_id': assigned['teacher_id'],
                                    }),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                                    onPressed: _saving ? null : () => _deleteAssignment(
                                      courseId: assigned['course_id'].toString(),
                                      sessional: true,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )),
                ],
              ),
            ),
    );
  }
}
