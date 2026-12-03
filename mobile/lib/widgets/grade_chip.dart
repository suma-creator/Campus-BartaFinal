import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Small rounded grade label. Amber for A- and above, error colour for F, neutral otherwise.
class GradeChip extends StatelessWidget {
  final String grade;
  final double gradePoint;
  final double fontSize;

  const GradeChip({
    super.key,
    required this.grade,
    required this.gradePoint,
    this.fontSize = 14,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    Color bg;
    Color fg;
    if (grade == 'F') {
      bg = isDark ? AppColors.darkError : AppColors.error;
      fg = isDark ? AppColors.charcoal : AppColors.white;
    } else if (gradePoint >= 3.5) {
      bg = AppColors.primary;
      fg = AppColors.charcoal;
    } else {
      bg = isDark ? AppColors.darkChip : AppColors.lightChip;
      fg = theme.colorScheme.onSurface;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        grade,
        style: TextStyle(
          color: fg,
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
