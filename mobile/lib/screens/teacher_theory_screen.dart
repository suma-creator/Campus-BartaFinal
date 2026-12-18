import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../services/excel_marks_service.dart';
import '../services/theory_marks_service.dart';
import '../theme/app_colors.dart';

class TeacherTheoryScreen extends StatefulWidget {
  const TeacherTheoryScreen({super.key});
  @override
  State<TeacherTheoryScreen> createState() => _TeacherTheoryScreenState();
}

class _TeacherTheoryScreenState extends State<TeacherTheoryScreen> {
  List<TheoryAssignment> _assignments = [];
  TheorySheetDetail? _detail;
  String? _selectedId;
  bool _loading = true, _downloading = false, _uploading = false, _saving = false;
  String? _error;

  @override
  void initState() { super.initState(); _loadAssignments(); }

  Future<void> _loadAssignments() async {
    setState(() { _loading = true; _error = null; });
    try {
      _assignments = await TheoryMarksService.loadAssignments();
      if (!_assignments.any((item) => item.key == _selectedId)) {
        _selectedId = _assignments.isEmpty ? null : _assignments.first.key;
      }
      if (_selectedId != null) {
        await _loadSheet(showLoader: false);
      } else {
        _detail = null;
      }
    } catch (error) {
      _error = error.toString();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadSheet({bool showLoader = true}) async {
    final matches = _assignments.where((item) => item.key == _selectedId);
    if (matches.isEmpty) return;
    final selected = matches.first;
    if (showLoader) setState(() { _loading = true; _error = null; });
    try {
      final detail = await TheoryMarksService.loadSheet(selected);
      if (mounted) setState(() => _detail = detail);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted && showLoader) setState(() => _loading = false);
    }
  }

  Future<void> _download() async {
    final detail = _detail;
    if (detail == null || detail.locked || detail.students.isEmpty) return;
    setState(() => _downloading = true);
    try {
      await ExcelMarksService.downloadTemplate(detail.id, part: detail.independentFinalPart ? detail.finalPart : null);
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  Future<void> _upload() async {
    final detail = _detail;
    if (detail == null || detail.locked || detail.students.isEmpty) return;
    setState(() => _uploading = true);
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom, allowedExtensions: const ['xlsx'], withData: true,
      );
      if (picked == null) return;
      final file = picked.files.single;
      final bytes = file.bytes;
      if (bytes == null || bytes.isEmpty) throw Exception('Could not read the selected file.');
      // Match the template request: regular course-teacher/examiner assignment.
      // Passing finalPart would switch the API to the independent final-part flow.
      final preview = await ExcelMarksService.preview(
        sheetId: detail.id, bytes: bytes, filename: file.name,
        part: detail.independentFinalPart ? detail.finalPart : null,
      );
      if (!mounted) return;
      final columns = (preview['columns'] as List? ?? const [])
          .map((item) => item is Map ? item['label'].toString() : '')
          .where((label) => label.isNotEmpty).join(', ');
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Excel validation successful'),
          content: Text(
            '${preview['student_count']} student rows are valid.\n\n'
            'Assigned columns: $columns\n\n'
            'No marks have been saved yet. Confirm to import as Draft.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Import as Draft')),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
      setState(() => _saving = true);
      await ExcelMarksService.savePreview(preview);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Marks imported as Draft. Review before submitting.')),
      );
      await _loadSheet(showLoader: false);
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString()), duration: const Duration(seconds: 6)),
      );
    } finally {
      if (mounted) setState(() { _uploading = false; _saving = false; });
    }
  }

  Future<void> _submit() async {
    final detail = _detail;
    if (detail == null || detail.locked) return;
    final role = detail.finalPart == 'CT'
        ? 'Course Teacher · CT Marks'
        : detail.role == 'course_teacher' ? 'Course Teacher · Part ${detail.finalPart}' : 'Examiner · Part ${detail.finalPart}';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Submit your marks?'),
        content: Text('$role marks for ${detail.code} will be locked. Admin authorisation is required for corrections.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Review again')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Submit')),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _saving = true);
    try {
      await TheoryMarksService.submit(detail);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Marks submitted and locked.')));
      await _loadAssignments();
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _label(String key) => switch (key) {
    'ct1' => 'CT-1', 'ct2' => 'CT-2', 'ct3' => 'CT-3', 'ct4' => 'CT-4',
    'part_a' => 'Final Part A', 'part_b' => 'Final Part B', _ => key,
  };

  String _value(dynamic value) {
    if (value == null) return '—';
    if (value is num && value == value.roundToDouble()) return value.toInt().toString();
    return value.toString();
  }

  @override
  Widget build(BuildContext context) {
    final detail = _detail;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Theory Marks Upload'),
        actions: [IconButton(onPressed: _loading ? null : _loadAssignments, icon: const Icon(Icons.refresh))],
      ),
      body: _loading && _assignments.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : _error != null && _assignments.isEmpty
              ? _empty(_error!, retry: true)
              : _assignments.isEmpty
                  ? _empty('No theory course has been assigned to you yet.')
                  : RefreshIndicator(
                      onRefresh: _loadAssignments,
                      child: ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          DropdownButtonFormField<String>(
                            value: _selectedId,
                            isExpanded: true,
                            decoration: const InputDecoration(labelText: 'Assigned theory course', border: OutlineInputBorder()),
                            items: _assignments.map((item) => DropdownMenuItem(
                              value: item.key,
                              child: Text('${item.code} • ${item.finalPart == 'CT' ? 'Course Teacher · CT Marks' : item.role == 'course_teacher' ? 'Course Teacher · Part ${item.finalPart}' : 'Examiner · Part ${item.finalPart}'} (${item.batch})', overflow: TextOverflow.ellipsis),
                            )).toList(),
                            onChanged: (value) {
                              if (value == null) return;
                              setState(() { _selectedId = value; _detail = null; });
                              _loadSheet();
                            },
                          ),
                          const SizedBox(height: 14),
                          if (_loading) const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator())),
                          if (detail != null) ...[
                            Card(child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(detail.code, style: Theme.of(context).textTheme.labelLarge?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w800)),
                                Text(detail.title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                                Wrap(spacing: 8, children: [
                                  Chip(label: Text('Batch ${detail.batch}')),
                                  Chip(label: Text(detail.role == 'course_teacher' ? 'Course Teacher' : 'Examiner')),
                                  Chip(label: Text(detail.finalPart == 'CT' ? 'CT Marks' : 'Final Part ${detail.finalPart}')),
                                  Chip(label: Text(detail.locked ? 'Locked' : 'Draft')),
                                ]),
                              ]),
                            )),
                            if (detail.students.isEmpty)
                              const Card(child: Padding(
                                padding: EdgeInsets.all(12),
                                child: Text('এই course-এর roster-এ কোনো student পাওয়া যায়নি। Admin-কে আগে এই course ও batch-এর student enrollment করতে হবে। Marks upload বা submit করা যাবে না.'),
                              ))
                            else if (detail.locked)
                              const Card(child: Padding(padding: EdgeInsets.all(12), child: Text('Your marks have been submitted and are locked.')))
                            else ...[
                              FilledButton.icon(
                                onPressed: _downloading || detail.students.isEmpty ? null : _download,
                                icon: _downloading ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.download_outlined),
                                label: Text(_downloading ? 'Preparing template...' : 'Download Excel Template'),
                              ),
                              const SizedBox(height: 8),
                              OutlinedButton.icon(
                                onPressed: _uploading || _saving || detail.students.isEmpty ? null : _upload,
                                icon: _uploading ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.upload_file_outlined),
                                label: Text(_uploading ? 'Validating Excel...' : 'Upload Completed Excel'),
                              ),
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(detail.finalPart == 'CT'
                                    ? 'Course Teacher: CT-1 to CT-4. Final Part A/B is assigned separately. Attendance is calculated separately.'
                                    : detail.role == 'course_teacher'
                                        ? 'Course Teacher: CT-1 to CT-4 + this assigned Final Part. Attendance is calculated separately.'
                                        : 'Examiner: this assigned Final Part only. Attendance is calculated separately.',
                                  style: const TextStyle(color: AppColors.gray)),
                              ),
                              const SizedBox(height: 14),
                              Text('Course roster · ${detail.students.length} students', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                              const SizedBox(height: 6),
                              for (final student in detail.students)
                                Card(child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(student['name']?.toString() ?? 'Student', style: const TextStyle(fontWeight: FontWeight.w700)),
                                    Text(student['login_id']?.toString() ?? '', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.gray)),
                                    const SizedBox(height: 6),
                                    Wrap(spacing: 14, runSpacing: 4, children: detail.markFields.map((field) => Text('${_label(field)}: ${_value(student[field])}', style: Theme.of(context).textTheme.bodySmall)).toList()),
                                  ]),
                                )),
                              const SizedBox(height: 8),
                              FilledButton.icon(
                                onPressed: _saving || _uploading || detail.students.isEmpty ? null : _submit,
                                icon: _saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.lock_outline),
                                label: Text(_saving ? 'Please wait...' : 'Submit and Lock Marks'),
                              ),
                            ],
                          ],
                          if (_error != null) Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                          ),
                        ],
                      ),
                    ),
    );
  }

  Widget _empty(String message, {bool retry = false}) => ListView(
    physics: const AlwaysScrollableScrollPhysics(),
    padding: const EdgeInsets.all(24),
    children: [
      const SizedBox(height: 90),
      const Icon(Icons.assignment_outlined, size: 48, color: AppColors.primary),
      const SizedBox(height: 12),
      Text(message, textAlign: TextAlign.center),
      if (retry) ...[
        const SizedBox(height: 12),
        Center(child: FilledButton(onPressed: _loadAssignments, child: const Text('Retry'))),
      ],
    ],
  );
}
