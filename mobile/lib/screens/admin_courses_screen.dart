import 'package:flutter/material.dart';

import '../services/api_client.dart';
import '../theme/app_colors.dart';

class AdminCoursesScreen extends StatefulWidget {
  const AdminCoursesScreen({super.key});

  @override
  State<AdminCoursesScreen> createState() => _AdminCoursesScreenState();
}

class _AdminCoursesScreenState extends State<AdminCoursesScreen> {
  List<Map<String, dynamic>> _departments = [];
  List<Map<String, dynamic>> _courses = [];
  String? _departmentId;
  int _semester = 1;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadDepartments();
  }

  Future<void> _loadDepartments() async {
    setState(() { _loading = true; _error = null; });
    try {
      final data = await ApiClient.get('/admin/departments');
      if (data is! Map || data['departments'] is! List) {
        throw ApiException('Invalid departments response.');
      }
      final departments = (data['departments'] as List)
          .map((item) => Map<String, dynamic>.from(item as Map)).toList();
      if (!mounted) return;
      setState(() {
        _departments = departments;
        _departmentId = departments.isEmpty ? null : departments.first['id'].toString();
      });
      if (_departmentId != null) await _loadCourses();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadCourses() async {
    final departmentId = _departmentId;
    if (departmentId == null) return;
    setState(() { _loading = true; _error = null; });
    try {
      final data = await ApiClient.get('/admin/courses?department_id=$departmentId&semester_no=$_semester');
      if (data is! Map || data['courses'] is! List) {
        throw ApiException('Invalid courses response.');
      }
      if (!mounted) return;
      setState(() => _courses = (data['courses'] as List)
          .map((item) => Map<String, dynamic>.from(item as Map)).toList());
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openCourseForm({Map<String, dynamic>? course}) async {
    final code = TextEditingController(text: course?['code']?.toString() ?? '');
    final title = TextEditingController(text: course?['title']?.toString() ?? '');
    final credit = TextEditingController(text: course?['credit']?.toString() ?? '');
    var type = course?['course_type']?.toString() ?? 'theory';
    var semester = int.tryParse(course?['semester_no']?.toString() ?? '') ?? _semester;
    final formKey = GlobalKey<FormState>();
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(course == null ? 'Add Course' : 'Edit Course'),
          content: SizedBox(
            width: 420,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  TextFormField(controller: code, textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(labelText: 'Course Code'),
                    validator: (v) => v == null || v.trim().isEmpty ? 'Course code is required' : null),
                  const SizedBox(height: 12),
                  TextFormField(controller: title, decoration: const InputDecoration(labelText: 'Course Title'),
                    validator: (v) => v == null || v.trim().isEmpty ? 'Course title is required' : null),
                  const SizedBox(height: 12),
                  TextFormField(controller: credit, keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Credit'),
                    validator: (v) {
                      final n = double.tryParse(v ?? '');
                      return n == null || n <= 0 || n > 10 ? 'Enter a credit between 0 and 10' : null;
                    }),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: type,
                    decoration: const InputDecoration(labelText: 'Course Type'),
                    items: const [
                      DropdownMenuItem(value: 'theory', child: Text('Theory')),
                      DropdownMenuItem(value: 'sessional', child: Text('Sessional / Project')),
                    ],
                    onChanged: (v) { if (v != null) setDialogState(() => type = v); },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    value: semester,
                    decoration: const InputDecoration(labelText: 'Semester'),
                    items: List.generate(8, (i) => DropdownMenuItem(value: i + 1, child: Text('Semester ${i + 1}'))),
                    onChanged: (v) { if (v != null) setDialogState(() => semester = v); },
                  ),
                ]),
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
            FilledButton(onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(dialogContext, true);
            }, child: const Text('Save')),
          ],
        ),
      ),
    );
    if (result == true && mounted) {
      await _saveCourse(
        id: course?['id']?.toString(),
        code: code.text.trim(),
        title: title.text.trim(),
        credit: double.parse(credit.text.trim()),
        type: type,
        semester: semester,
      );
    }
    code.dispose();
    title.dispose();
    credit.dispose();
  }

  Future<void> _saveCourse({String? id, required String code, required String title,
    required double credit, required String type, required int semester}) async {
    if (_departmentId == null) return;
    setState(() { _saving = true; _error = null; });
    try {
      final body = <String, dynamic>{
        'department_id': _departmentId,
        'code': code,
        'title': title,
        'credit': credit,
        'course_type': type,
        'semester_no': semester,
      };
      if (id == null) {
        await ApiClient.post('/admin/courses', body: body);
      } else {
        await ApiClient.post('/admin/courses/$id/update', body: body);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(id == null ? 'Course created.' : 'Course updated.')));
      if (_semester != semester) setState(() => _semester = semester);
      await _loadCourses();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _deactivate(Map<String, dynamic> course) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Deactivate course?'),
        content: Text('${course['code']} will be hidden from new course selections. Existing academic records will be preserved.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Deactivate')),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() { _saving = true; _error = null; });
    try {
      await ApiClient.post('/admin/courses/${course['id']}/deactivate', body: {});
      await _loadCourses();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final matchingDepartments = _departments.where((d) => d['id'].toString() == _departmentId);
    final department = matchingDepartments.isEmpty ? null : matchingDepartments.first;
    return Scaffold(
      appBar: AppBar(title: const Text('Course Management')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _saving || _departmentId == null ? null : () => _openCourseForm(),
        icon: const Icon(Icons.add),
        label: const Text('Add Course'),
      ),
      body: _loading && _departments.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              children: [
                Card(child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Academic Course Catalog', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    Text('Batch 2022–23-এর সব Semester-এর Course এখানে পরিচালনা করুন। Course catalog একবার তৈরি হলে Enrollment ও Teacher Assignment-এ ব্যবহার করা যাবে.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.gray)),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      value: _departmentId,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Department', border: OutlineInputBorder()),
                      items: _departments.map((d) => DropdownMenuItem(
                        value: d['id'].toString(), child: Text('${d['code']} — ${d['name']}', overflow: TextOverflow.ellipsis),
                      )).toList(),
                      onChanged: (value) { if (value != null) { setState(() => _departmentId = value); _loadCourses(); } },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int>(
                      value: _semester,
                      decoration: const InputDecoration(labelText: 'Filter by Semester', border: OutlineInputBorder()),
                      items: List.generate(8, (i) => DropdownMenuItem(value: i + 1, child: Text('Semester ${i + 1}'))),
                      onChanged: (value) { if (value != null) { setState(() => _semester = value); _loadCourses(); } },
                    ),
                    const SizedBox(height: 10),
                    Text('${department?['name'] ?? 'Department'} · Semester $_semester · ${_courses.length} courses',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(color: AppColors.gray)),
                  ]),
                )),
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ],
                if (_loading)
                  const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator()))
                else if (_courses.isEmpty)
                  const Card(child: Padding(padding: EdgeInsets.all(24), child: Center(
                    child: Text('এই Semester-এ এখনো কোনো Course যোগ করা হয়নি। Add Course দিয়ে শুরু করুন.'),
                  )))
                else
                  ..._courses.map((course) => Card(
                    child: ListTile(
                      leading: CircleAvatar(backgroundColor: AppColors.primary.withOpacity(.18),
                        child: Text(course['semester_no'].toString(), style: const TextStyle(color: AppColors.charcoal, fontWeight: FontWeight.bold))),
                      title: Text('${course['code']} · ${course['title']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text('${course['credit']} Credit · ${course['course_type']}'),
                      trailing: PopupMenuButton<String>(
                        onSelected: (action) {
                          if (action == 'edit') _openCourseForm(course: course);
                          if (action == 'deactivate') _deactivate(course);
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'edit', child: Text('Edit')),
                          PopupMenuItem(value: 'deactivate', child: Text('Deactivate')),
                        ],
                      ),
                    ),
                  )),
              ],
            ),
    );
  }
}
