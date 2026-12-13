import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'teacher_sessional_screen.dart';
import 'teacher_theory_screen.dart';

class TeacherMarksHomeScreen extends StatelessWidget {
  const TeacherMarksHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Marks Upload')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Choose your assigned course type',
            style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          const Text(
            'Download the assignment-specific Excel template, fill in marks, upload it, review the validation preview, and import as Draft.',
            style: TextStyle(color: AppColors.gray),
          ),
          const SizedBox(height: 20),
          _MarksModuleCard(
            icon: Icons.menu_book_outlined,
            title: 'Theory Course Marks',
            subtitle: 'Course Teacher and Examiner upload separate Excel files for their assigned marks.',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const TeacherTheoryScreen()),
            ),
          ),
          const SizedBox(height: 14),
          _MarksModuleCard(
            icon: Icons.science_outlined,
            title: 'Sessional Component Marks',
            subtitle: 'Upload Excel for your assigned component only. Attendance is calculated from class records.',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const TeacherSessionalScreen()),
            ),
          ),
        ],
      ),
    );
  }
}

class _MarksModuleCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _MarksModuleCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: AppColors.charcoal, size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 5),
                    Text(subtitle, style: theme.textTheme.bodySmall?.copyWith(color: AppColors.gray)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}
