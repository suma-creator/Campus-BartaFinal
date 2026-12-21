import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/routine_service.dart';
import '../theme/app_colors.dart';

class ClassRoutineScreen extends StatefulWidget {
  final AppUser user;
  const ClassRoutineScreen({super.key, required this.user});

  @override
  State<ClassRoutineScreen> createState() => _ClassRoutineScreenState();
}

class _ClassRoutineScreenState extends State<ClassRoutineScreen> {
  static const _days = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday'];
  static const _daysBn = ['রবিবার', 'সোমবার', 'মঙ্গলবার', 'বুধবার', 'বৃহস্পতিবার'];
  List<RoutineEntry> _entries = [];
  List<RoutineEntry> _allEntries = [];
  List<String> _batches = [];
  String? _batch;
  int _day = 0;
  bool _loading = true;
  String? _error;

  bool get _isAdmin => widget.user.role == 'admin';
  bool get _isStudent => widget.user.role == 'student';
  bool get _isBangla => Localizations.localeOf(context).languageCode == 'bn';

  @override
  void initState() {
    super.initState();
    final semester = widget.user.currentSemester;
    _batch = widget.user.role == 'student' && semester != null && semester >= 1 && semester <= 8
        ? '${(semester + 1) ~/ 2}Y${semester.isEven ? 2 : 1}S'
        : null;
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final batches = _isStudent ? <String>[] : await RoutineService.getBatches();
      final entries = await RoutineService.getEntries(batch: _isStudent ? _batch : null);
      if (!mounted) return;
      setState(() {
        _batches = batches;
        if (_batch == null && batches.isNotEmpty) _batch = batches.first;
        _allEntries = entries;
        _entries = _isStudent ? entries : (_batch == null ? entries : entries.where((e) => e.batch == _batch).toList());
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() { _loading = false; _error = e.toString(); });
    }
  }

  Future<void> _refresh() async => _load();

  Future<void> _editEntry([RoutineEntry? entry]) async {
    List<Map<String, dynamic>> teachers;
    try {
      teachers = await RoutineService.getTeachers();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      return;
    }
    if (!mounted) return;
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _RoutineEditor(
        batches: _batches,
        teachers: teachers,
        initialBatch: entry?.batch ?? _batch,
        entry: entry,
        bangla: _isBangla,
      ),
    );
    if (result == null) return;
    try {
      if (entry == null) {
        await RoutineService.create(result);
      } else {
        await RoutineService.update(entry.id, result);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(_isBangla ? 'রুটিন সংরক্ষণ হয়েছে' : 'Routine saved successfully'),
      ));
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(e.toString()),
        backgroundColor: Theme.of(context).colorScheme.error,
      ));
    }
  }

  Future<void> _deleteEntry(RoutineEntry entry) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_isBangla ? 'ক্লাস মুছে ফেলবে?' : 'Delete class?'),
        content: Text('${entry.courseCode} · ${entry.batch}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(_isBangla ? 'না' : 'Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(_isBangla ? 'মুছে ফেলো' : 'Delete')),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await RoutineService.delete(entry.id);
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dayEntries = _entries.where((e) => e.dayOfWeek == _day).toList()
      ..sort((a,b) => a.startsAt.compareTo(b.startsAt));
    return Scaffold(
      appBar: AppBar(
        title: Text(_isBangla ? 'ক্লাস রুটিন' : 'Class Routine'),
        actions: [
          IconButton(onPressed: _load, tooltip: _isBangla ? 'রিফ্রেশ' : 'Refresh', icon: const Icon(Icons.refresh)),
        ],
      ),
      floatingActionButton: _isAdmin ? FloatingActionButton.extended(
        onPressed: _batches.isEmpty ? null : () => _editEntry(),
        icon: const Icon(Icons.add),
        label: Text(_isBangla ? 'ক্লাস যোগ' : 'Add class'),
      ) : null,
      body: _loading
        ? const Center(child: CircularProgressIndicator())
        : _error != null && _entries.isEmpty
          ? _ErrorState(message: _error!, onRetry: _load, bangla: _isBangla)
          : RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(_isBangla ? 'ব্যাচ' : 'Batch', style: theme.textTheme.labelLarge),
                        const SizedBox(height: 8),
                        if (_isStudent)
                          Text(_batch ?? 'Batch not assigned', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold))
                        else if (_batches.isEmpty)
                          Text(_isBangla ? 'কোনো ব্যাচ পাওয়া যায়নি' : 'No batches found')
                        else
                          DropdownButtonFormField<String>(
                            value: _batch,
                            decoration: const InputDecoration(border: OutlineInputBorder(), prefixIcon: Icon(Icons.groups_outlined)),
                            items: _batches.map((b) => DropdownMenuItem(value: b, child: Text(b))).toList(),
                            onChanged: (v) => setState(() {
                              _batch = v;
                              _entries = _allEntries.where((e) => e.batch == v).toList();
                            }),
                          ),
                        const SizedBox(height: 8),
                        Text(_isBangla ? 'ICT বিভাগ · কার্যকর ৩০ নভেম্বর ২০২৬' : 'ICT Department · Effective 30 November 2026',
                          style: theme.textTheme.bodySmall?.copyWith(color: AppColors.gray)),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(children: List.generate(5, (i) => Padding(
                      padding: const EdgeInsets.only(right: 7),
                      child: ChoiceChip(
                        label: Text(_isBangla ? _daysBn[i] : _days[i]),
                        selected: _day == i,
                        onSelected: (_) => setState(() => _day = i),
                      ),
                    ))),
                  ),
                  const SizedBox(height: 14),
                  Row(children: [
                    Expanded(child: Text(_isBangla ? _daysBn[_day] : _days[_day],
                      style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800))),
                    Text('${dayEntries.length} ${_isBangla ? 'টি ক্লাস' : 'classes'}',
                      style: theme.textTheme.bodySmall?.copyWith(color: AppColors.gray)),
                  ]),
                  const SizedBox(height: 10),
                  if (dayEntries.isEmpty)
                    Card(child: Padding(
                      padding: const EdgeInsets.all(26),
                      child: Column(children: [
                        Icon(Icons.event_available_outlined, size: 38, color: AppColors.gray),
                        const SizedBox(height: 8),
                        Text(_isBangla ? 'আজ কোনো ক্লাস নেই' : 'No classes scheduled'),
                      ]),
                    ))
                  else
                    ...dayEntries.map((entry) => _RoutineCard(
                      entry: entry,
                      admin: _isAdmin,
                      bangla: _isBangla,
                      onEdit: () => _editEntry(entry),
                      onDelete: () => _deleteEntry(entry),
                    )),
                  const SizedBox(height: 10),
                  Text(_isBangla
                    ? 'শিক্ষক ও কক্ষের তথ্য অফিসিয়াল রুটিন অনুযায়ী সংরক্ষিত।'
                    : 'Teacher and room details are shown as stored in the official timetable.',
                    style: theme.textTheme.bodySmall?.copyWith(color: AppColors.gray)),
                ],
              ),
            ),
    );
  }
}

class _RoutineCard extends StatelessWidget {
  final RoutineEntry entry;
  final bool admin;
  final bool bangla;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  const _RoutineCard({required this.entry, required this.admin, required this.bangla, required this.onEdit, required this.onDelete});

  String _time(String value) {
    final parts = value.split(':');
    final h = int.tryParse(parts[0]) ?? 0;
    final m = parts.length > 1 ? parts[1] : '00';
    final suffix = h >= 12 ? 'PM' : 'AM';
    final hour = h % 12 == 0 ? 12 : h % 12;
    return '$hour:$m $suffix';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 9),
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(width: 4, height: 66, decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(4))),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(entry.courseCode, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 5),
            Text('${_time(entry.startsAt)} – ${_time(entry.endsAt)}'),
            const SizedBox(height: 5),
            Wrap(spacing: 13, runSpacing: 4, children: [
              if ((entry.teacherInitials ?? '').isNotEmpty) _Meta(icon: Icons.person_outline, text: entry.teacherInitials!),
              if ((entry.room ?? '').isNotEmpty) _Meta(icon: Icons.location_on_outlined, text: 'Room ${entry.room}'),
              if (!admin) _Meta(icon: Icons.groups_outlined, text: entry.batch),
            ]),
          ])),
          if (admin) PopupMenuButton<String>(
            onSelected: (v) => v == 'edit' ? onEdit() : onDelete(),
            itemBuilder: (_) => [
              PopupMenuItem(value: 'edit', child: Text(bangla ? 'সম্পাদনা' : 'Edit')),
              PopupMenuItem(value: 'delete', child: Text(bangla ? 'মুছে ফেলো' : 'Delete')),
            ],
          ),
        ]),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Meta({required this.icon, required this.text});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
    Icon(icon, size: 15, color: AppColors.gray),
    const SizedBox(width: 4),
    Text(text, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.gray)),
  ]);
}

class _RoutineEditor extends StatefulWidget {
  final List<String> batches;
  final List<Map<String, dynamic>> teachers;
  final String? initialBatch;
  final RoutineEntry? entry;
  final bool bangla;
  const _RoutineEditor({required this.batches, required this.teachers, required this.initialBatch, required this.entry, required this.bangla});
  @override
  State<_RoutineEditor> createState() => _RoutineEditorState();
}

class _RoutineEditorState extends State<_RoutineEditor> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _course;
  late final TextEditingController _start;
  late final TextEditingController _end;
  late final TextEditingController _teacher;
  late final TextEditingController _room;
  late String _batch;
  late int _day;
  String? _teacherId;

  @override
  void initState() {
    super.initState();
    final e = widget.entry;
    _course = TextEditingController(text: e?.courseCode ?? '');
    _start = TextEditingController(text: e?.startsAt ?? '09:25');
    _end = TextEditingController(text: e?.endsAt ?? '10:40');
    _teacher = TextEditingController(text: e?.teacherInitials ?? '');
    _room = TextEditingController(text: e?.room ?? '');
    _batch = e?.batch ?? widget.initialBatch ?? widget.batches.first;
    _day = e?.dayOfWeek ?? 0;
    _teacherId = e?.teacherId;
  }

  @override
  void dispose() {
    _course.dispose(); _start.dispose(); _end.dispose(); _teacher.dispose(); _room.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bn = widget.bangla;
    return AlertDialog(
      title: Text(widget.entry == null ? (bn ? 'নতুন ক্লাস' : 'Add class') : (bn ? 'ক্লাস সম্পাদনা' : 'Edit class')),
      content: SizedBox(width: 420, child: SingleChildScrollView(child: Form(
        key: _form,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<String>(
            value: _batch,
            decoration: InputDecoration(labelText: bn ? 'ব্যাচ' : 'Batch'),
            items: widget.batches.map((b) => DropdownMenuItem(value: b, child: Text(b))).toList(),
            onChanged: (v) { if (v != null) setState(() => _batch = v); },
          ),
          DropdownButtonFormField<int>(
            value: _day,
            decoration: InputDecoration(labelText: bn ? 'দিন' : 'Day'),
            items: List.generate(5, (i) => DropdownMenuItem(value: i, child: Text(['Sunday','Monday','Tuesday','Wednesday','Thursday'][i]))),
            onChanged: (v) { if (v != null) setState(() => _day = v); },
          ),
          TextFormField(controller: _course, decoration: InputDecoration(labelText: bn ? 'কোর্স কোড' : 'Course code'), validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null),
          Row(children: [
            Expanded(child: TextFormField(controller: _start, decoration: const InputDecoration(labelText: 'Start (HH:MM)'), validator: _validTime)),
            const SizedBox(width: 10),
            Expanded(child: TextFormField(controller: _end, decoration: const InputDecoration(labelText: 'End (HH:MM)'), validator: _validTime)),
          ]),
          DropdownButtonFormField<String>(
            value: widget.teachers.any((t) => t['id'].toString() == _teacherId) ? _teacherId : null,
            decoration: InputDecoration(labelText: bn ? 'দায়িত্বপ্রাপ্ত শিক্ষক' : 'Assigned teacher'),
            items: [
              DropdownMenuItem<String>(value: null, child: Text(bn ? 'নির্ধারিত নয়' : 'Not assigned')),
              ...widget.teachers.map((t) => DropdownMenuItem<String>(
                value: t['id'].toString(),
                child: Text(t['name']?.toString() ?? t['email']?.toString() ?? 'Teacher'),
              )),
            ],
            onChanged: (v) => setState(() => _teacherId = v),
          ),
          TextFormField(controller: _teacher, decoration: InputDecoration(labelText: bn ? 'শিক্ষকের Initial (ঐচ্ছিক)' : 'Teacher initials (optional)')),
          TextFormField(controller: _room, decoration: InputDecoration(labelText: bn ? 'রুম নম্বর' : 'Room number')),
        ]),
      ))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(bn ? 'বাতিল' : 'Cancel')),
        FilledButton(onPressed: () {
          if (!_form.currentState!.validate()) return;
          Navigator.pop(context, {
            'batch': _batch, 'day_of_week': _day, 'course_code': _course.text.trim(),
            'starts_at': _start.text.trim(), 'ends_at': _end.text.trim(),
            'teacher_initials': _teacher.text.trim(), 'teacher_id': _teacherId, 'room': _room.text.trim(),
          });
        }, child: Text(bn ? 'সংরক্ষণ' : 'Save')),
      ],
    );
  }

  String? _validTime(String? value) {
    if (value == null || !RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(value.trim())) return 'Use HH:MM';
    return null;
  }
}

class _ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  final bool bangla;
  const _ErrorState({required this.message, required this.onRetry, required this.bangla});
  @override
  Widget build(BuildContext context) => Center(child: Padding(
    padding: const EdgeInsets.all(24),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Icon(Icons.cloud_off_outlined, size: 42),
      const SizedBox(height: 12),
      Text(bangla ? 'রুটিন লোড করা যায়নি' : 'Could not load routine'),
      const SizedBox(height: 6),
      Text(message, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
      const SizedBox(height: 12),
      FilledButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: Text(bangla ? 'আবার চেষ্টা' : 'Retry')),
    ]),
  ));
}
