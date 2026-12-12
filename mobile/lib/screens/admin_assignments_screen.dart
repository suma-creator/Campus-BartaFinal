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
  List<String> _batches = [];
  String? _selectedBatch;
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
        ApiClient.get('/admin/batches'),
      ]);
      final courseData = responses[0];
      final teacherData = responses[1];
      final assignmentData = responses[2];
      final componentData = responses[3];
      final batchData = responses[4];
      if (courseData is! Map || courseData['courses'] is! List ||
          teacherData is! Map || teacherData['teachers'] is! List ||
          assignmentData is! Map || assignmentData['assignments'] is! List ||
          componentData is! Map || componentData['assignments'] is! List ||
          batchData is! Map || batchData['batches'] is! List) {
        throw ApiException('Assignment data সঠিকভাবে পাওয়া যায়নি।');
      }
      if (!mounted) return;
      setState(() {
        _courses = (courseData['courses'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _teachers = (teacherData['teachers'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _assignments = (assignmentData['assignments'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _componentAssignments = (componentData['assignments'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _batches = (batchData['batches'] as List).map((e) => e.toString()).toList();
        if (_selectedBatch == null || !_batches.contains(_selectedBatch)) {
          _selectedBatch = _batches.isEmpty ? null : _batches.first;
        }
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openForm({Map<String, dynamic>? existing}) async {
    if (_courses.isEmpty || _teachers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('ICT Course অথবা active Teacher পাওয়া যায়নি।'),
      ));
      return;
    }

    final theoryCourses = _courses.where((c) => c['course_type'] == 'theory').toList();
    if (theoryCourses.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('কোনো Theory Course পাওয়া যায়নি।')));
      return;
    }
    if (_batches.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('কোনো active student batch পাওয়া যায়নি।')));
      return;
    }
    String? batch = existing?['batch']?.toString() ?? _selectedBatch ?? _batches.first;
    String? courseId = existing?['course_id']?.toString() ?? theoryCourses.first['id'].toString();
    String? ctId = existing?['course_teacher_id']?.toString() ?? _teachers.first['id'].toString();
    String? partAId = existing?['part_a_teacher_id']?.toString() ?? ctId;
    String? partBId = existing?['part_b_teacher_id']?.toString() ?? ctId;
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'Theory Teacher Assignment' : 'Edit Theory Assignment'),
          content: SizedBox(
            width: 460,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  DropdownButtonFormField<String>(
                    value: batch,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Student Batch'),
                    items: _batches.map((item) => DropdownMenuItem(value: item, child: Text(item))).toList(),
                    onChanged: (value) => setDialogState(() => batch = value),
                    validator: (value) => value == null ? 'Batch নির্বাচন করুন' : null,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: courseId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Theory Course · ICT'),
                    items: theoryCourses.map((course) => DropdownMenuItem(
                      value: course['id'].toString(),
                      child: Text('${course['code']} · ${course['title']}', overflow: TextOverflow.ellipsis),
                    )).toList(),
                    onChanged: (value) => setDialogState(() => courseId = value),
                    validator: (value) => value == null ? 'Course নির্বাচন করুন' : null,
                  ),
                  const SizedBox(height: 12),
                  _teacherDropdown('Course Teacher · CT marks & attendance', ctId, (v) => setDialogState(() => ctId = v)),
                  const SizedBox(height: 12),
                  _teacherDropdown('Part A Teacher', partAId, (v) => setDialogState(() => partAId = v)),
                  const SizedBox(height: 12),
                  _teacherDropdown('Part B Teacher', partBId, (v) => setDialogState(() => partBId = v)),
                  const SizedBox(height: 10),
                  Text(
                    'Part A ও Part B একই শিক্ষককে দেওয়া যাবে। Course Teacher-ও যেকোনো Part পেতে পারেন।',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.gray),
                  ),
                ]),
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
            FilledButton(
              onPressed: _saving ? null : () {
                if (formKey.currentState!.validate() && ctId != null && partAId != null && partBId != null) {
                  Navigator.pop(dialogContext, true);
                }
              },
              child: const Text('Save Assignment'),
            ),
          ],
        ),
      ),
    );

    if (saved == true && mounted) {
      await _save(courseId!, batch!, ctId!, partAId!, partBId!);
    }
  }

  Widget _teacherDropdown(String label, String? value, ValueChanged<String?> onChanged) {
    return DropdownButtonFormField<String>(
      value: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: _teachers.map((teacher) => DropdownMenuItem(
        value: teacher['id'].toString(),
        child: Text('${teacher['name']} · ${teacher['login_id']}', overflow: TextOverflow.ellipsis),
      )).toList(),
      onChanged: onChanged,
      validator: (v) => v == null ? 'Teacher নির্বাচন করুন' : null,
    );
  }

  Future<void> _save(String courseId, String batch, String courseTeacherId, String partAId, String partBId) async {
    setState(() { _saving = true; _error = null; });
    try {
      await ApiClient.post('/admin/final-part-assignments', body: {
        'course_id': courseId,
        'batch': batch,
        'course_teacher_id': courseTeacherId,
        'part_a_teacher_id': partAId,
        'part_b_teacher_id': partBId,
      });
      if (!mounted) return;
      setState(() => _selectedBatch = batch);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Course Teacher, Part A ও Part B assignment সংরক্ষণ হয়েছে।')));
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
        title: Text('Teacher Assignment${_selectedBatch == null ? '' : ' · $_selectedBatch'}'),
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
                      Text('ICT · ${_selectedBatch ?? 'No batch'} Batch', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 5),
                      Text('Theory course-এ Course Teacher, Part A ও Part B-এর দায়িত্ব আলাদাভাবে নির্ধারণ করুন। Sessional course-এর assignment আগের নিয়মে থাকবে.',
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
                  if (_batches.isNotEmpty) ...[
                    DropdownButtonFormField<String>(
                      value: _selectedBatch,
                      decoration: const InputDecoration(labelText: 'Batch নির্বাচন করুন'),
                      items: _batches.map((batch) => DropdownMenuItem(value: batch, child: Text(batch))).toList(),
                      onChanged: (value) => setState(() => _selectedBatch = value),
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (_assignments.where((a) => a['batch']?.toString() == _selectedBatch).isEmpty)
                    const Card(child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('এখনো কোনো Teacher Assignment নেই। অন্তত ২টি ICT Teacher Account এবং Course তৈরি হলে Assignment শুরু করুন।'),
                    )),
                  ..._assignments.where((a) => a['batch']?.toString() == _selectedBatch).map((a) => Card(
                    child: ListTile(
                      leading: CircleAvatar(backgroundColor: AppColors.primary.withOpacity(.2),
                        child: const Icon(Icons.menu_book_outlined, color: AppColors.charcoal)),
                      title: Text('${a['code']} · ${a['title']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text('Course Teacher: ${a['course_teacher_name'] ?? 'Not assigned'}\\nPart A: ${a['part_a_teacher_name'] ?? 'Not assigned'}\\nPart B: ${a['part_b_teacher_name'] ?? 'Not assigned'}'),
                      isThreeLine: true,
                      trailing: IconButton(icon: const Icon(Icons.edit_outlined), onPressed: _saving ? null : () => _openForm(existing: a)),
                    ),
                  )),
                  ..._componentAssignments
                      .where((a) =>
                          a['batch']?.toString() == _selectedBatch &&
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
                              trailing: IconButton(
                                icon: const Icon(Icons.edit_outlined),
                                onPressed: _saving
                                    ? null
                                    : () => _openForm(existing: {
                                          'course_id': assigned['course_id'],
                                          'course_teacher_id': assigned['teacher_id'],
                                        }),
                              ),
                            ),
                          )),
                ],
              ),
            ),
    );
  }
}
