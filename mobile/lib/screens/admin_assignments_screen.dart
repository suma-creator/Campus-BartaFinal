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
        ApiClient.get('/admin/courses?department_id=$departmentId'),
        ApiClient.get('/admin/users/teachers?department_id=$departmentId'),
        ApiClient.get('/admin/assignments'),
      ]);
      final courseData = responses[0];
      final teacherData = responses[1];
      final assignmentData = responses[2];
      if (courseData is! Map || courseData['courses'] is! List ||
          teacherData is! Map || teacherData['teachers'] is! List ||
          assignmentData is! Map || assignmentData['assignments'] is! List) {
        throw ApiException('Assignment data সঠিকভাবে পাওয়া যায়নি।');
      }
      if (!mounted) return;
      setState(() {
        _courses = (courseData['courses'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _teachers = (teacherData['teachers'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _assignments = (assignmentData['assignments'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openForm({Map<String, dynamic>? existing}) async {
    if (_courses.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('আগে Course Catalog-এ 2022–23 Batch-এর Course যোগ করুন।')));
      return;
    }
    if (_teachers.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Assignment-এর জন্য অন্তত ২ জন ICT Teacher account প্রয়োজন।')));
      return;
    }

    String? courseId = existing?['course_id']?.toString();
    courseId ??= _courses.first['id'].toString();
    String? courseTeacherId = existing?['course_teacher_id']?.toString();
    courseTeacherId ??= _teachers.first['id'].toString();
    String? examinerId = existing?['examiner_id']?.toString();
    examinerId ??= _teachers.firstWhere((t) => t['id'].toString() != courseTeacherId)['id'].toString();
    String finalPart = existing?['course_teacher_final_part']?.toString() ?? 'A';
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'Assign Teachers' : 'Edit Assignment'),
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
                    onChanged: existing == null ? (v) { if (v != null) setDialogState(() => courseId = v); } : null,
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
                        examinerId = _teachers.firstWhere((t) => t['id'].toString() != courseTeacherId)['id'].toString();
                      }
                    }),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: examinerId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Examiner'),
                    items: _teachers.where((t) => t['id'].toString() != courseTeacherId).map((t) => DropdownMenuItem(
                      value: t['id'].toString(), child: Text('${t['name']} · ${t['login_id']}'),
                    )).toList(),
                    onChanged: (v) => setDialogState(() => examinerId = v),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: finalPart,
                    decoration: const InputDecoration(labelText: 'Course Teacher Final Part'),
                    items: const [
                      DropdownMenuItem(value: 'A', child: Text('Part A')),
                      DropdownMenuItem(value: 'B', child: Text('Part B')),
                    ],
                    onChanged: (v) { if (v != null) setDialogState(() => finalPart = v); },
                  ),
                  const SizedBox(height: 8),
                  Text('Examiner স্বয়ংক্রিয়ভাবে ${finalPart == 'A' ? 'Part B' : 'Part A'} পাবেন।',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.gray)),
                  const SizedBox(height: 8),
                  const Text('শুধু ICT Department-এর 2022–23 Batch-এর জন্য।', style: TextStyle(fontSize: 12)),
                ]),
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
            FilledButton(onPressed: _saving ? null : () {
              if (formKey.currentState!.validate() && courseTeacherId != examinerId) {
                Navigator.pop(dialogContext, true);
              }
            }, child: const Text('Save Assignment')),
          ],
        ),
      ),
    );

    if (saved == true && mounted) {
      await _save(courseId!, courseTeacherId!, examinerId!, finalPart);
    }
  }

  Future<void> _save(String courseId, String teacherId, String examinerId, String finalPart) async {
    setState(() { _saving = true; _error = null; });
    try {
      await ApiClient.post('/admin/assignments', body: {
        'course_id': courseId,
        'batch': '2022-23',
        'course_teacher_id': teacherId,
        'course_teacher_final_part': finalPart,
        'examiner_id': examinerId,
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
                      Text('প্রতিটি Course-এর জন্য একজন Course Teacher এবং একজন আলাদা Examiner নির্বাচন করুন। Final Part স্বয়ংক্রিয়ভাবে ভাগ হবে.',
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
                      subtitle: Text('Course Teacher: ${a['course_teacher_name'] ?? 'Not assigned'} (Part ${a['course_teacher_final_part'] ?? '—'})\nExaminer: ${a['examiner_name'] ?? 'Not assigned'} (Part ${a['examiner_final_part'] ?? '—'})'),
                      isThreeLine: true,
                      trailing: IconButton(icon: const Icon(Icons.edit_outlined), onPressed: _saving ? null : () => _openForm(existing: a)),
                    ),
                  )),
                ],
              ),
            ),
    );
  }
}
