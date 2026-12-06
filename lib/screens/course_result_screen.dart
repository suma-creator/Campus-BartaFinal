import 'package:flutter/material.dart';
import '../services/results_service.dart';
import '../theme/app_colors.dart';
import '../widgets/grade_chip.dart';

/// One course: score, grade and the full 300-mark breakdown (theory or sessional).
class CourseResultScreen extends StatelessWidget {
  final CourseResult course;
  const CourseResultScreen({super.key, required this.course});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final border = isDark ? AppColors.darkDivider : AppColors.lightDivider;
    final secondary = theme.colorScheme.onSurfaceVariant;
    final a = course.attendance;

    return Scaffold(
      appBar: AppBar(title: Text(course.code)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(course.title,
              style: theme.textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text('${fmtMark(course.credit)} credits',
              style: TextStyle(color: secondary)),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Score out of 100',
                          style: TextStyle(color: secondary)),
                      Text(course.score100.toStringAsFixed(2),
                          style: theme.textTheme.displaySmall
                              ?.copyWith(fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    GradeChip(
                        grade: course.grade,
                        gradePoint: course.gradePoint,
                        fontSize: 20),
                    const SizedBox(height: 6),
                    Text('Grade point ${course.gradePoint.toStringAsFixed(2)}',
                        style: TextStyle(color: secondary)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text('Marks breakdown',
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          if (course.courseType == 'sessional') ...[
            for (final component in const [
              ('assignment', 'Assignment', 30.0),
              ('lab_report', 'Lab Report', 30.0),
              ('lab_test', 'Lab Test', 30.0),
              ('presentation', 'Presentation', 30.0),
              ('attendance', 'Attendance', 30.0),
              ('lab_quiz', 'Lab Quiz', 30.0),
              ('lab_final', 'Lab Final', 120.0),
              ('viva', 'Viva', 30.0),
            ])
              _MarkRow(
                label: component.$2,
                value: (course.sessionalComponents[component.$1] as num?)?.toDouble() ?? 0,
                max: component.$3,
              ),
          ] else ...[
            _MarkRow(
                label: 'Best 3 of CT / Assignment',
                value: course.ctBest3,
                max: 60),
            _MarkRow(
              label: 'Attendance',
              value: a.marks,
              max: 30,
              note: a.held == 0
                  ? null
                  : '${a.present} of ${a.held} classes  •  ${a.percent.toStringAsFixed(2)}%',
            ),
            _MarkRow(label: 'Part A', value: course.partA, max: 105),
            _MarkRow(label: 'Part B', value: course.partB, max: 105),
          ],
          const Divider(height: 24),
          _MarkRow(
              label: 'Total',
              value: course.total300,
              max: 300,
              bold: true),
          const SizedBox(height: 4),
          Text(
              '${fmtMark(course.total300)} ÷ 3 = ${course.score100.toStringAsFixed(2)} out of 100',
              style: TextStyle(color: secondary)),
        ],
      ),
    );
  }
}

class _MarkRow extends StatelessWidget {
  final String label;
  final double value;
  final double max;
  final String? note;
  final bool bold;

  const _MarkRow({
    required this.label,
    required this.value,
    required this.max,
    this.note,
    this.bold = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final weight = bold ? FontWeight.bold : FontWeight.w600;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                  child: Text(label,
                      style: TextStyle(fontWeight: weight, fontSize: 15))),
              Text('${fmtMark(value)} / ${fmtMark(max)}',
                  style: TextStyle(fontWeight: weight, fontSize: 15)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: max == 0 ? 0 : (value / max).clamp(0.0, 1.0),
              minHeight: 8,
              color: AppColors.primary,
              backgroundColor: theme.brightness == Brightness.dark
                  ? AppColors.darkChip
                  : AppColors.lightChip,
            ),
          ),
          if (note != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(note!,
                  style: TextStyle(
                      fontSize: 13, color: theme.colorScheme.onSurfaceVariant)),
            ),
        ],
      ),
    );
  }
}
