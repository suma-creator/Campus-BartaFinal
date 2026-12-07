import 'package:flutter/material.dart';
import '../services/results_service.dart';
import '../theme/app_colors.dart';
import '../widgets/grade_chip.dart';

/// Shows the published marks breakdown for either a theory or a sessional course.
class CourseResultScreen extends StatelessWidget {
  final CourseResult course;
  const CourseResultScreen({super.key, required this.course});

  static const _sessionalLabels = <String, String>{
    'assignment': 'Assignment', 'lab_report': 'Lab report', 'lab_test': 'Lab test',
    'presentation': 'Presentation', 'attendance': 'Attendance',
    'lab_quiz': 'Lab quiz', 'lab_final': 'Lab final', 'viva': 'Viva',
  };
  static const _sessionalMax = <String, double>{
    'assignment': 30, 'lab_report': 30, 'lab_test': 30, 'presentation': 30,
    'attendance': 30, 'lab_quiz': 30, 'lab_final': 120, 'viva': 30,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final secondary = theme.colorScheme.onSurfaceVariant;
    final isSessional = course.courseType == 'sessional';
    return Scaffold(
      appBar: AppBar(title: Text(course.code)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(course.title, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text('${fmtMark(course.credit)} credits • ${isSessional ? 'Sessional' : 'Theory'}',
            style: TextStyle(color: secondary)),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface, borderRadius: BorderRadius.circular(14),
              border: Border.all(color: theme.brightness == Brightness.dark ? AppColors.darkDivider : AppColors.lightDivider),
            ),
            child: Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Score out of 100', style: TextStyle(color: secondary)),
                Text(course.score100.toStringAsFixed(2),
                  style: theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.bold)),
              ])),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                GradeChip(grade: course.grade, gradePoint: course.gradePoint, fontSize: 20),
                const SizedBox(height: 6),
                Text('Grade point ${course.gradePoint.toStringAsFixed(2)}', style: TextStyle(color: secondary)),
              ]),
            ]),
          ),
          const SizedBox(height: 20),
          Text('Marks breakdown', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          if (isSessional)
            ..._sessionalMax.entries
                .where((entry) => course.sessionalComponents.containsKey(entry.key))
                .map((entry) => _MarkRow(
                  label: _sessionalLabels[entry.key]!,
                  value: course.sessionalComponents[entry.key]!,
                  max: entry.value,
                ))
          else ...[
            _MarkRow(label: 'Best 3 of CT / Assignment', value: course.ctBest3, max: 60),
            _MarkRow(label: 'Attendance', value: course.attendance.marks, max: 30,
              note: course.attendance.held == 0 ? null :
                '${course.attendance.present} of ${course.attendance.held} classes • ${course.attendance.percent.toStringAsFixed(2)}%'),
            _MarkRow(label: 'Part A', value: course.partA, max: 105),
            _MarkRow(label: 'Part B', value: course.partB, max: 105),
          ],
          const Divider(height: 24),
          _MarkRow(label: 'Total', value: course.total300, max: 300, bold: true),
          const SizedBox(height: 4),
          Text('${fmtMark(course.total300)} ÷ 3 = ${course.score100.toStringAsFixed(2)} out of 100',
            style: TextStyle(color: secondary)),
        ],
      ),
    );
  }
}

class _MarkRow extends StatelessWidget {
  final String label;
  final double value, max;
  final String? note;
  final bool bold;
  const _MarkRow({required this.label, required this.value, required this.max, this.note, this.bold = false});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final weight = bold ? FontWeight.bold : FontWeight.w600;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(label, style: TextStyle(fontWeight: weight, fontSize: 15))),
          Text('${fmtMark(value)} / ${fmtMark(max)}', style: TextStyle(fontWeight: weight, fontSize: 15)),
        ]),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: max == 0 ? 0 : (value / max).clamp(0.0, 1.0),
            minHeight: 8, color: AppColors.primary,
            backgroundColor: theme.brightness == Brightness.dark ? AppColors.darkChip : AppColors.lightChip,
          ),
        ),
        if (note != null) Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(note!, style: TextStyle(fontSize: 13, color: theme.colorScheme.onSurfaceVariant)),
        ),
      ]),
    );
  }
}
