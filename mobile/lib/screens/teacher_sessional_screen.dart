import 'package:flutter/material.dart';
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
  String? _selectedId;
  final Map<String, TextEditingController> _controllers = {};
  bool _loading = true, _saving = false, _submitting = false;
  String? _error;

  @override
  void initState() { super.initState(); _loadAssignments(); }
  @override
  void dispose() { for (final c in _controllers.values) { c.dispose(); } super.dispose(); }

  String _format(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  Future<void> _loadAssignments() async {
    setState(() { _loading = true; _error = null; });
    try {
      _assignments = await SessionalService.loadAssignments();
      if (!_assignments.any((a) => a.id == _selectedId)) _selectedId = _assignments.isEmpty ? null : _assignments.first.id;
      if (_selectedId != null) { await _loadSheet(showLoader: false); } else { _detail = null; }
    } catch (e) { _error = e.toString(); }
    finally { if (mounted) setState(() => _loading = false); }
  }

  Future<void> _loadSheet({bool showLoader = true}) async {
    final id = _selectedId; if (id == null) return;
    if (showLoader) setState(() { _loading = true; _error = null; });
    try {
      final detail = await SessionalService.loadSheet(id);
      for (final c in _controllers.values) { c.dispose(); }
      _controllers.clear();
      for (final s in detail.students) { _controllers[s.id] = TextEditingController(text: s.mark == null ? '' : _format(s.mark!)); }
      if (mounted) setState(() => _detail = detail);
    } catch (e) { if (mounted) setState(() => _error = e.toString()); }
    finally { if (mounted && showLoader) setState(() => _loading = false); }
  }

  Future<void> _save() async {
    final d = _detail; if (d == null || d.componentKey == 'attendance' || d.locked) return;
    final entries = <Map<String, dynamic>>[];
    for (final s in d.students) {
      final raw = _controllers[s.id]?.text.trim() ?? '';
      final mark = double.tryParse(raw);
      if (raw.isEmpty || mark == null || !mark.isFinite || mark < 0 || mark > d.componentMax || (mark * 100).round() != mark * 100) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Enter valid marks for every student (0–${d.componentMax}, up to 2 decimals).'))); return;
      }
      entries.add({'student_id': s.id, 'mark': mark});
    }
    if (entries.isEmpty) return;
    setState(() => _saving = true);
    try { await SessionalService.saveMarks(d.id, entries); if (!mounted) return; ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Component marks saved.'))); await _loadSheet(showLoader: false); }
    catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()))); }
    finally { if (mounted) setState(() => _saving = false); }
  }

  Future<void> _submit() async {
    final d = _detail; if (d == null || d.locked) return;
    final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      title: const Text('Submit component marks?'),
      content: Text('After submission, ${d.componentLabel} marks for this course and batch will be locked. Admin correction is required to change them.'),
      actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Review again')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Submit'))],
    ));
    if (ok != true) return;
    setState(() => _submitting = true);
    try { await SessionalService.submit(d.id); if (!mounted) return; ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Component submitted and locked.'))); await _loadAssignments(); }
    catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()))); }
    finally { if (mounted) setState(() => _submitting = false); }
  }

  @override
  Widget build(BuildContext context) {
    final d = _detail;
    return Scaffold(appBar: AppBar(title: const Text('Sessional Marks'), actions: [IconButton(onPressed: _loadAssignments, icon: const Icon(Icons.refresh))]),
      body: _loading && _assignments.isEmpty ? const Center(child: CircularProgressIndicator()) :
      _error != null && _assignments.isEmpty ? _empty(_error!, retry: true) :
      _assignments.isEmpty ? _empty('No sessional component has been assigned to you yet.') :
      RefreshIndicator(onRefresh: _loadAssignments, child: ListView(padding: const EdgeInsets.all(16), children: [
        DropdownButtonFormField<String>(value: _selectedId, isExpanded: true, decoration: const InputDecoration(labelText: 'Assigned course and component', border: OutlineInputBorder()),
          items: _assignments.map((a) => DropdownMenuItem(value: a.id, child: Text('${a.code} • ${a.componentLabel} (${a.batch})', overflow: TextOverflow.ellipsis))).toList(),
          onChanged: (v) { if (v == null) return; setState(() { _selectedId = v; _detail = null; }); _loadSheet(); }),
        const SizedBox(height: 14),
        if (_loading) const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator())),
        if (d != null) ...[
          Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(d.code, style: Theme.of(context).textTheme.labelLarge?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w800)),
            Text(d.title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            Wrap(spacing: 8, children: [Chip(label: Text('Batch ${d.batch}')), Chip(label: Text('${d.componentLabel} • ${d.componentMax.toInt()} marks')), Chip(label: Text(d.locked ? 'Locked' : 'Draft'))]),
          ]))),
          if (d.componentKey == 'attendance') const Card(child: Padding(padding: EdgeInsets.all(12), child: Text('Attendance marks are calculated from recorded class attendance. They cannot be typed here. Use the Attendance module to record Present/Absent.'))),
          if (d.students.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Text('No students are enrolled in this course and batch.', textAlign: TextAlign.center)),
          for (final s in d.students) Card(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10), child: Row(children: [
            CircleAvatar(backgroundColor: AppColors.lightChip, child: Text(s.name.isEmpty ? '?' : s.name[0].toUpperCase(), style: const TextStyle(color: AppColors.charcoal, fontWeight: FontWeight.bold))),
            const SizedBox(width: 10), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(s.name, style: const TextStyle(fontWeight: FontWeight.w700)), Text(s.loginId, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.gray)), if (d.componentKey == 'attendance' && s.attendanceHeld != null) Text('Present ${s.attendancePresent ?? 0} / Held ${s.attendanceHeld}') ])),
            const SizedBox(width: 8), SizedBox(width: 94, child: d.componentKey == 'attendance' ? Text(s.mark == null ? '—' : '${_format(s.mark!)}/30', textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w700)) : TextField(controller: _controllers[s.id], enabled: !d.locked, keyboardType: const TextInputType.numberWithOptions(decimal: true), textAlign: TextAlign.end, decoration: InputDecoration(labelText: 'Max ${d.componentMax.toInt()}', isDense: true, border: const OutlineInputBorder()))),
          ]))),
          if (d.componentKey != 'attendance' && !d.locked && d.students.isNotEmpty) FilledButton.icon(onPressed: _saving ? null : _save, icon: _saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.save_outlined), label: Text(_saving ? 'Saving...' : 'Save marks')),
          if (!d.locked && d.students.isNotEmpty) OutlinedButton.icon(onPressed: _submitting || _saving ? null : _submit, icon: _submitting ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.lock_outline), label: Text(_submitting ? 'Submitting...' : 'Submit and lock component')),
          if (d.locked) const Text('Submitted. This component is locked unless Admin reopens it for correction.', style: TextStyle(fontWeight: FontWeight.w600)),
        ],
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
      ])),
    );
  }

  Widget _empty(String message, {bool retry = false}) => ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(24), children: [
    const SizedBox(height: 90), const Icon(Icons.assignment_outlined, size: 48, color: AppColors.primary), const SizedBox(height: 12), Text(message, textAlign: TextAlign.center),
    if (retry) ...[const SizedBox(height: 12), Center(child: FilledButton(onPressed: _loadAssignments, child: const Text('Retry')))],
  ]);
}