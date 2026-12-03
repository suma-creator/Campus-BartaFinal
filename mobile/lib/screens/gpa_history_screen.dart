import 'package:flutter/material.dart';
import '../services/results_service.dart';
import '../theme/app_colors.dart';

/// GPA per semester as bars (scale 0 to 4.00) with the CGPA after each semester below.
class GpaHistoryScreen extends StatelessWidget {
  final ResultsSummary data;
  const GpaHistoryScreen({super.key, required this.data});

  static const double _maxPoint = 4.0;
  static const double _chartHeight = 140;
  static const double _minGood = 2.2;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final border = isDark ? AppColors.darkDivider : AppColors.lightDivider;
    final secondary = theme.colorScheme.onSurfaceVariant;

    return Scaffold(
      appBar: AppBar(title: const Text('GPA history')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Semester GPA',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                SizedBox(
                  height: _chartHeight + 44,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final s in data.semesters)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Text(s.gpa.toStringAsFixed(2),
                                    style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600)),
                                const SizedBox(height: 4),
                                Container(
                                  height: _chartHeight *
                                      (s.gpa / _maxPoint).clamp(0.0, 1.0),
                                  decoration: BoxDecoration(
                                    color: s.gpa < _minGood
                                        ? theme.colorScheme.error
                                        : AppColors.primary,
                                    borderRadius: const BorderRadius.vertical(
                                        top: Radius.circular(6)),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(s.label,
                                    style: TextStyle(
                                        fontSize: 11, color: secondary)),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Text('Scale 0 to 4.00. Red bars are below 2.20.',
                    style: TextStyle(fontSize: 12, color: secondary)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          for (final s in data.semesters)
            Card(
              child: ListTile(
                title: Text('${s.label}  •  Semester ${s.semesterNo}',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(
                    'GPA ${s.gpa.toStringAsFixed(2)}  •  CGPA ${s.cgpaToDate.toStringAsFixed(2)}  •  ${fmtMark(s.creditsEarned)} credits'
                    '${s.complete ? '' : '  •  partial'}'),
              ),
            ),
          const SizedBox(height: 8),
          Text(
              'CGPA = sum of (grade point × credit) ÷ sum of credits. Courses graded F are not counted.',
              style: TextStyle(fontSize: 12, color: secondary)),
        ],
      ),
    );
  }
}
