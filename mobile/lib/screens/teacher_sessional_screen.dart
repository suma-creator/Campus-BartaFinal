import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../services/excel_marks_service.dart';
import '../services/sessional_service.dart';
import '../theme/app_colors.dart';

class TeacherSessionalScreen extends StatefulWidget {
  const TeacherSessionalScreen({super.key});

  @override
  State<TeacherSessionalScreen> createState() => _TeacherSessionalScreenState();
}

class _TeacherSessionalScreenState extends State<TeacherSessionalScreen> {
  List<SessionalAssignment> _assignments = [];
  SessionalSheetDetail? _detail;
  String? _selectedAssignmentKey;

  SessionalAssignment? get _selectedAssignment => _assignments.cast<SessionalAssignment?>().firstWhere(
        (a) => a != null && '${a.id}:${a.componentKey}' == _selectedAssignmentKey,
        orElse: () => null,
      );
  bool _loading = true;
  bool _downloading = false;
  bool _uploading = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadAssignments();
  }

  Future<void> _loadAssignments() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _assignments = await SessionalService.loadAssignments();
      if (!_assignments.any((a) => '${a.id}:${a.componentKey}' == _selectedAssignmentKey)) {
        final first = _assignments.isEmpty ? null : _assignments.first;
        _selectedAssignmentKey = first == null ? null : '${first.id}:${first.componentKey}';
      }
      if (_selectedAssignment != null) {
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
    final assignment = _selectedAssignment;
    if (assignment == null) return;
    if (showLoader) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final detail = await SessionalService.loadSheet(assignment.id, assignment.componentKey);
      if (mounted) setState(() => _detail = detail);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted && showLoader) setState(() => _loading = false);
    }
  }

  Future<void> _downloadTemplate() async {
    final detail = _detail;
    if (detail == null || detail.componentKey == 'attendance' || detail.locked) {
      return;
    }
    setState(() => _downloading = true);
    try {
      await ExcelMarksService.downloadTemplate(detail.id, componentKey: detail.componentKey);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  Future<void> _pickAndPreviewExcel() async {
    final detail = _detail;
    if (detail == null || detail.componentKey == 'attendance' || detail.locked) {
      return;
    }
    setState(() => _uploading = true);
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['xlsx'],
        withData: true,
      );
      if (picked == null) return;
      final file = picked.files.single;
      final bytes = file.bytes;
      if (bytes == null || bytes.isEmpty) {
        throw Exception('Could not read the selected file. Please select it again.');
      }
      final preview = await ExcelMarksService.preview(
        sheetId: detail.id,
        bytes: bytes,
        filename: file.name,
        componentKey: detail.componentKey,
      );
      if (!mounted) return;
      final entries = preview['entries'] as List? ?? const [];
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Excel validation successful'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${preview['student_count']} student rows are valid.',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                const Text(
                  'No marks have been saved yet. Confirm to import these marks as Draft.',
                ),
                const SizedBox(height: 10),
                Text(
                  'Course: ${detail.code} · Batch: ${detail.batch}',
                  style: Theme.of(dialogContext).textTheme.bodySmall,
                ),
                Text(
                  'Component: ${detail.componentLabel}',
                  style: Theme.of(dialogContext).textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                const Text('Preview (first 5 rows):'),
                const SizedBox(height: 4),
                for (final entry in entries.take(5))
                  Text(
                    '${entry is Map ? entry['mark'] ?? '' : ''} / ${detail.componentMax.toInt()}',
                    style: Theme.of(dialogContext).textTheme.bodySmall,
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Import as Draft'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
      setState(() => _saving = true);
      await ExcelMarksService.savePreview(preview);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Excel marks imported as Draft. Review before submitting.')),
      );
      await _loadSheet(showLoader: false);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString()),
            duration: const Duration(seconds: 6),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _uploading = false;
          _saving = false;
        });
      }
    }
  }

  Future<void> _submit() async {
    final detail = _detail;
    if (detail == null || detail.locked) {
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Submit component marks?'),
        content: Text(
          'After submission, ${detail.componentLabel} marks for this course and batch will be locked. Admin correction is required to change them.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Review again'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Submit'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _saving = true);
    try {
      await SessionalService.submit(detail.id, detail.componentKey);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Component submitted and locked.')),
      );
      await _loadAssignments();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final detail = _detail;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sessional Marks'),
        actions: [
          IconButton(
            onPressed: _loading ? null : _loadAssignments,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _loading && _assignments.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : _error != null && _assignments.isEmpty
              ? _empty(_error!, retry: true)
              : _assignments.isEmpty
                  ? _empty('No sessional component has been assigned to you yet.')
                  : RefreshIndicator(
                      onRefresh: _loadAssignments,
                      child: ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          DropdownButtonFormField<String>(
                            value: _selectedAssignmentKey,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Assigned course and component',
                              border: OutlineInputBorder(),
                            ),
                            items: _assignments
                                .map(
                                  (assignment) => DropdownMenuItem(
                                    value: '${assignment.id}:${assignment.componentKey}',
                                    child: Text(
                                      '${assignment.code} • ${assignment.componentLabel} (${assignment.batch})',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (value) {
                              if (value == null) return;
                              setState(() {
                                _selectedAssignmentKey = value;
                                _detail = null;
                              });
                              _loadSheet();
                            },
                          ),
                          const SizedBox(height: 14),
                          if (_loading)
                            const Center(
                              child: Padding(
                                padding: EdgeInsets.all(20),
                                child: CircularProgressIndicator(),
                              ),
                            ),
                          if (detail != null) ...[
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      detail.code,
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelLarge
                                          ?.copyWith(
                                            color: AppColors.primary,
                                            fontWeight: FontWeight.w800,
                                          ),
                                    ),
                                    Text(
                                      detail.title,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(fontWeight: FontWeight.w700),
                                    ),
                                    Wrap(
                                      spacing: 8,
                                      children: [
                                        Chip(label: Text('Batch ${detail.batch}')),
                                        Chip(
                                          label: Text(
                                            '${detail.componentLabel} • ${detail.componentMax.toInt()} marks',
                                          ),
                                        ),
                                        Chip(
                                          label: Text(detail.locked ? 'Locked' : 'Draft'),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (detail.componentKey == 'attendance')
                              Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Attendance marks are calculated from recorded class attendance. They cannot be uploaded from Excel. Use the Attendance module to record Present/Absent.',
                                      ),
                                      const SizedBox(height: 10),
                                      for (final student in detail.students)
                                        Padding(
                                          padding: const EdgeInsets.symmetric(vertical: 3),
                                          child: Text(
                                            '${student.name} (${student.loginId}) · '
                                            '${student.attendancePresent ?? 0}/${student.attendanceHeld ?? 0} classes · '
                                            '${student.mark == null ? 'No attendance yet' : '${student.mark!.toStringAsFixed(0)}/${detail.componentMax.toInt()} marks'}',
                                            style: Theme.of(context).textTheme.bodySmall,
                                          ),
                                        ),
                                      const SizedBox(height: 10),
                                      if (detail.locked)
                                        const Text('Attendance component submitted and locked.')
                                      else
                                        FilledButton.icon(
                                          onPressed: _saving ? null : _submit,
                                          icon: _saving
                                              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                                              : const Icon(Icons.lock_outline),
                                          label: Text(_saving ? 'Please wait...' : 'Submit Attendance Component'),
                                        ),
                                    ],
                                  ),
                                ),
                              )
                            else if (detail.locked)
                              const Card(
                                child: Padding(
                                  padding: EdgeInsets.all(12),
                                  child: Text(
                                    'This component has already been submitted and is locked.',
                                  ),
                                ),
                              )
                            else ...[
                              FilledButton.icon(
                                onPressed: _downloading ? null : _downloadTemplate,
                                icon: _downloading
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(strokeWidth: 2),
                                      )
                                    : const Icon(Icons.download_outlined),
                                label: Text(
                                  _downloading ? 'Preparing template...' : 'Download Excel Template',
                                ),
                              ),
                              const SizedBox(height: 8),
                              OutlinedButton.icon(
                                onPressed: _uploading || _saving ? null : _pickAndPreviewExcel,
                                icon: _uploading
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(strokeWidth: 2),
                                      )
                                    : const Icon(Icons.upload_file_outlined),
                                label: Text(
                                  _uploading ? 'Validating Excel...' : 'Upload Completed Excel',
                                ),
                              ),
                              const Padding(
                                padding: EdgeInsets.only(top: 8),
                                child: Text(
                                  'Upload checks every student ID and mark. Marks are not saved until you confirm the preview.',
                                  style: TextStyle(color: AppColors.gray),
                                ),
                              ),
                              if (detail.students.isNotEmpty) ...[
                                const SizedBox(height: 16),
                                Text(
                                  'Course roster · ${detail.students.length} students',
                                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                                const SizedBox(height: 6),
                                for (final student in detail.students)
                                  ListTile(
                                    dense: true,
                                    contentPadding: EdgeInsets.zero,
                                    leading: CircleAvatar(
                                      backgroundColor: AppColors.lightChip,
                                      child: Text(
                                        student.name.isEmpty
                                            ? '?'
                                            : student.name[0].toUpperCase(),
                                        style: const TextStyle(
                                          color: AppColors.charcoal,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    title: Text(student.name),
                                    subtitle: Text(student.loginId),
                                  ),
                              ],
                              const SizedBox(height: 8),
                              FilledButton.icon(
                                onPressed: _saving || _uploading ? null : _submit,
                                icon: _saving
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(strokeWidth: 2),
                                      )
                                    : const Icon(Icons.lock_outline),
                                label: Text(_saving ? 'Please wait...' : 'Submit and Lock Component'),
                              ),
                            ],
                          ],
                          if (_error != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Text(
                                _error!,
                                style: TextStyle(color: Theme.of(context).colorScheme.error),
                              ),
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
            Center(
              child: FilledButton(
                onPressed: _loadAssignments,
                child: const Text('Retry'),
              ),
            ),
          ],
        ],
      );
}
