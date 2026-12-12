import 'package:flutter/material.dart';
import '../services/attendance_service.dart';
import '../services/app_localizations.dart';
import '../theme/app_colors.dart';

class AttendanceScreen extends StatefulWidget {
  final String userRole;
  const AttendanceScreen({super.key, required this.userRole});

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  AppLocalizations get strings => AppLocalizations.of(context);

  bool get _isTeacher => widget.userRole == 'teacher';
  TeacherAttendanceAssignment? get _selectedAssignment {
    for (final item in _assignments) {
      if (item.id == _selectedSheetId) return item;
    }
    return null;
  }
  bool get _sheetLocked => _selectedAssignment?.teacherStatus != 'draft';
  bool _loading = true;
  String? _error;
  List<StudentAttendanceCourse> _studentCourses = [];
  List<TeacherAttendanceAssignment> _assignments = [];
  String? _selectedSheetId;
  DateTime _selectedDate = DateTime.now();
  int _classNo = 1;
  List<TeacherAttendanceStudent> _students = [];
  final Map<String, bool?> _attendance = {};
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      if (_isTeacher) {
        final assignments = await AttendanceService.loadTeacherAssignments();
        if (!mounted) return;
        setState(() {
          _assignments = assignments;
          if (!_assignments.any((a) => a.id == _selectedSheetId)) {
            _selectedSheetId = _assignments.isEmpty ? null : _assignments.first.id;
          }
        });
        if (_selectedSheetId != null) await _loadSession(showLoader: false);
      } else {
        final courses = await AttendanceService.loadStudentAttendance();
        if (!mounted) return;
        setState(() => _studentCourses = courses);
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadSession({bool showLoader = true}) async {
    final sheetId = _selectedSheetId;
    if (sheetId == null) return;
    if (showLoader) setState(() { _loading = true; _error = null; });
    try {
      final students = await AttendanceService.loadSession(
        sheetId: sheetId, date: _selectedDate, classNo: _classNo,
      );
      if (!mounted) return;
      setState(() {
        _students = students;
        _attendance
          ..clear()
          ..addEntries(students.map((s) => MapEntry(s.id, s.present)));
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted && showLoader) setState(() => _loading = false);
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context, initialDate: _selectedDate,
      firstDate: DateTime(2020), lastDate: DateTime.now(),
    );
    if (picked == null) return;
    setState(() => _selectedDate = picked);
    await _loadSession();
  }

  Future<void> _save() async {
    final sheetId = _selectedSheetId;
    if (sheetId == null || _attendance.values.any((value) => value == null)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('প্রত্যেক শিক্ষার্থীর Present/Absent নির্বাচন করুন।')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await AttendanceService.saveSession(
        sheetId: sheetId, date: _selectedDate, classNo: _classNo,
        records: _attendance.map((key, value) => MapEntry(key, value!)),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Attendance saved successfully.')),
      );
      await _loadSession(showLoader: false);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isTeacher ? 'Take Attendance' : 'My Attendance'),
        actions: [IconButton(tooltip: strings.translate('Refresh'), onPressed: _load, icon: const Icon(Icons.refresh))],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _loading && (_isTeacher ? _assignments.isEmpty : _studentCourses.isEmpty)
            ? ListView(children: const [SizedBox(height: 220), Center(child: CircularProgressIndicator())])
            : _error != null && (_isTeacher ? _assignments.isEmpty : _studentCourses.isEmpty)
                ? _errorView()
                : _isTeacher ? _teacherView() : _studentView(),
      ),
    );
  }

  Widget _errorView() => ListView(
    physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(24),
    children: [
      const SizedBox(height: 80),
      Icon(Icons.cloud_off_outlined, size: 48, color: Theme.of(context).colorScheme.error),
      const SizedBox(height: 12), Text(_error ?? 'Something went wrong.', textAlign: TextAlign.center),
      const SizedBox(height: 12),
      Center(child: FilledButton(onPressed: _load, child: Text(strings.retry))),
    ],
  );

  Widget _studentView() {
    final theme = Theme.of(context);
    if (_studentCourses.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 80), const Icon(Icons.fact_check_outlined, size: 52),
          const SizedBox(height: 12), Text(strings.translate('No enrolled courses found.'), textAlign: TextAlign.center),
        ],
      );
    }

    // Attendance is summarized independently for each semester. Each course remains
    // visible below its semester summary, while the semester percentage is weighted
    // by the actual number of classes held in all courses of that semester.
    final coursesBySemester = <int, List<StudentAttendanceCourse>>{};
    for (final course in _studentCourses) {
      coursesBySemester.putIfAbsent(course.semesterNo, () => []).add(course);
    }
    final semesterNumbers = coursesBySemester.keys.toList()..sort();

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(16),
      children: [
        Text(strings.translate('Semester-wise attendance'),
          style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        for (final semesterNo in semesterNumbers)
          _SemesterAttendanceSection(
            semesterNo: semesterNo,
            courses: coursesBySemester[semesterNo]!,
          ),
        const SizedBox(height: 10),
        Text(strings.translate('View only. Attendance is recorded by your assigned course teachers.'),
          textAlign: TextAlign.center, style: theme.textTheme.bodySmall?.copyWith(color: AppColors.gray)),
      ],
    );
  }

  Widget _teacherView() {
    final theme = Theme.of(context);
    if (_assignments.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 80), const Icon(Icons.class_outlined, size: 52),
          const SizedBox(height: 12), Text(strings.translate('No course-teacher assignments found.'), textAlign: TextAlign.center),
        ],
      );
    }
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(16),
      children: [
        DropdownButtonFormField<String>(
          value: _selectedSheetId, isExpanded: true,
          decoration: InputDecoration(labelText: strings.translate('Assigned course'), border: OutlineInputBorder()),
          items: _assignments.map((a) => DropdownMenuItem(
            value: a.id, child: Text('${a.code} • ${a.title} (${a.batch})', overflow: TextOverflow.ellipsis),
          )).toList(),
          onChanged: (value) {
            if (value == null) return;
            setState(() => _selectedSheetId = value);
            _loadSession();
          },
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: OutlinedButton.icon(
            onPressed: _pickDate, icon: const Icon(Icons.calendar_today_outlined),
            label: Text("${_selectedDate.day.toString().padLeft(2, '0')}/${_selectedDate.month.toString().padLeft(2, '0')}/${_selectedDate.year}"),
          )),
          const SizedBox(width: 10),
          Expanded(child: DropdownButtonFormField<int>(
            value: _classNo,
            decoration: InputDecoration(labelText: strings.translate('Class no.'), border: OutlineInputBorder()),
            items: List.generate(4, (i) => DropdownMenuItem(value: i + 1, child: Text('Class ${i + 1}'))),
            onChanged: (value) {
              if (value == null) return;
              setState(() => _classNo = value);
              _loadSession();
            },
          )),
        ]),
        const SizedBox(height: 18),
        if (_sheetLocked)
          Card(color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: const Padding(padding: EdgeInsets.all(12),
              child: Text('এই course-এর attendance submit করা হয়েছে। Admin correction অনুমোদন না দিলে আর পরিবর্তন করা যাবে না।'))),
        Row(children: [
          Expanded(child: Text(strings.translate('Student list'), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
          Text('${_attendance.values.where((v) => v == true).length} ${strings.translate('present')}',
            style: theme.textTheme.labelMedium?.copyWith(color: AppColors.gray)),
        ]),
        const SizedBox(height: 8),
        if (_loading) const Padding(padding: EdgeInsets.all(28), child: Center(child: CircularProgressIndicator())),
        if (!_loading && _students.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'No students are enrolled in this course and batch. Admin must create the student accounts and enroll them in this course before attendance can be recorded.',
              textAlign: TextAlign.center,
            ),
          ),
        for (final student in _students)
          Card(child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(children: [
              CircleAvatar(
                backgroundColor: AppColors.lightChip,
                child: Text(student.name.isEmpty ? '?' : student.name[0].toUpperCase(),
                  style: const TextStyle(color: AppColors.charcoal, fontWeight: FontWeight.bold)),
              ),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(student.name, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
                Text(student.loginId, style: theme.textTheme.bodySmall?.copyWith(color: AppColors.gray)),
              ])),
              const SizedBox(width: 6),
              _statusChip(student.id, true, 'P'),
              const SizedBox(width: 4),
              _statusChip(student.id, false, 'A'),
            ]),
          )),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _sheetLocked || _saving || _students.isEmpty || _attendance.values.any((v) => v == null) ? null : _save,
          icon: _saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.save_outlined),
          label: Text(_saving ? 'Saving...' : 'Save attendance'),
        ),
        if (_error != null) Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
        ),
      ],
    );
  }

  Widget _statusChip(String studentId, bool value, String label) {
    final selected = _attendance[studentId] == value;
    return ChoiceChip(
      label: Text(label), selected: selected,
      onSelected: _sheetLocked ? null : (_) => setState(() => _attendance[studentId] = value),
      selectedColor: value ? Colors.green.withOpacity(.18) : Theme.of(context).colorScheme.errorContainer,
      labelStyle: TextStyle(
        color: selected ? (value ? Colors.green.shade800 : Theme.of(context).colorScheme.error)
            : Theme.of(context).colorScheme.onSurface,
        fontWeight: FontWeight.w700,
      ),
      visualDensity: VisualDensity.compact,
    );
  }
}

class _SummaryValue extends StatelessWidget {
  final String label, value;
  const _SummaryValue({required this.label, required this.value});
  @override
  Widget build(BuildContext context) => Expanded(child: Column(
    crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(value, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
      Text(label, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: AppColors.gray)),
    ],
  ));
}


class _SemesterAttendanceSection extends StatelessWidget {
  final int semesterNo;
  final List<StudentAttendanceCourse> courses;

  const _SemesterAttendanceSection({
    required this.semesterNo,
    required this.courses,
  });

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final held = courses.fold<int>(0, (sum, course) => sum + course.held);
    final present = courses.fold<int>(0, (sum, course) => sum + course.present);
    final absent = held - present;
    final percent = held == 0 ? 0.0 : present * 100 / held;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${strings.translate('Semester')} $semesterNo',
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text('${percent.toStringAsFixed(2)}%',
                          style: theme.textTheme.headlineMedium?.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w800,
                          )),
                      ),
                      const Icon(Icons.fact_check_outlined, size: 30, color: AppColors.primary),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _SummaryValue(label: strings.translate('Held'), value: held.toString()),
                      _SummaryValue(label: strings.translate('Present'), value: present.toString()),
                      _SummaryValue(label: strings.translate('Absent'), value: absent.toString()),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    strings.translate('Calculated from all courses in this semester'),
                    style: theme.textTheme.bodySmall?.copyWith(color: AppColors.gray),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          for (final course in courses) _CourseAttendanceCard(course: course),
        ],
      ),
    );
  }
}

class _CourseAttendanceCard extends StatelessWidget {
  final StudentAttendanceCourse course;
  const _CourseAttendanceCard({required this.course});
  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final color = course.percent >= 75 ? Colors.green : theme.colorScheme.error;
    return Card(child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(course.code, style: theme.textTheme.labelLarge?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w800)),
            Text(course.title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          ])),
          Text('${course.percent.toStringAsFixed(0)}%',
            style: theme.textTheme.titleLarge?.copyWith(color: color, fontWeight: FontWeight.w800)),
        ]),
        const SizedBox(height: 10),
        ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(
          value: (course.percent / 100).clamp(0.0, 1.0).toDouble(),
          minHeight: 7, backgroundColor: theme.colorScheme.surfaceContainerHighest, color: color,
        )),
        const SizedBox(height: 9),
        Row(children: [
          Expanded(child: Text('${strings.translate('Held')} ${course.held} • ${strings.translate('Present')} ${course.present} • ${strings.translate('Absent')} ${course.absent}',
            style: theme.textTheme.bodySmall?.copyWith(color: AppColors.gray))),
          Text('${course.marks.toStringAsFixed(0)}/30',
            style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
        ]),
      ]),
    ));
  }
}
