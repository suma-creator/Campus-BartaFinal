import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../theme/app_colors.dart';

class ClassRoutineScreen extends StatefulWidget {
  final AppUser user;

  const ClassRoutineScreen({super.key, required this.user});

  @override
  State<ClassRoutineScreen> createState() => _ClassRoutineScreenState();
}

class _ClassRoutineScreenState extends State<ClassRoutineScreen> {
  static const _days = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday'];
  static const _batches = ['4Y1S', '3Y2S'];
  late String _batch;
  String _day = 'Sunday';

  static const Map<String, Map<String, List<_RoutineClass>>> _routine = {
    '4Y1S': {
      'Sunday': [
        _RoutineClass('10:50 AM – 12:05 PM', 'ICT 4101', 'TA', '403'),
        _RoutineClass('12:05 PM – 1:20 PM', 'ICT 4111', 'ARR', '403'),
        _RoutineClass('2:20 PM – 3:35 PM', 'ICT 4104 / ICT 4106', 'MJN / FJD', '203 / 203'),
      ],
      'Monday': [
        _RoutineClass('10:50 AM – 12:05 PM', 'ICT 4102 / ICT 4112', 'TA / ARR', '203 / 203'),
        _RoutineClass('2:20 PM – 3:35 PM', 'ICT 4105', 'FJD', '403'),
        _RoutineClass('3:35 PM – 4:50 PM', 'ICT 4103', 'MJN', '—'),
      ],
      'Tuesday': [
        _RoutineClass('9:25 AM – 10:40 AM', 'ICT 4101', 'TA', '203'),
        _RoutineClass('10:50 AM – 12:05 PM', 'ICT 4111', 'ARR', '403'),
      ],
      'Wednesday': [
        _RoutineClass('9:25 AM – 10:40 AM', 'ICT 4103', 'MJN', '405'),
        _RoutineClass('10:50 AM – 12:05 PM', 'ICT 4105', 'FJD', '405'),
      ],
      'Thursday': [],
    },
    '3Y2S': {
      'Sunday': [
        _RoutineClass('9:25 AM – 10:40 AM', 'ICT 3201', 'TA', '405'),
        _RoutineClass('10:50 AM – 12:05 PM', 'ICT 3207', 'ARR', '405'),
        _RoutineClass('12:05 PM – 1:20 PM', 'HSS 3221', 'FJD', '405'),
      ],
      'Monday': [
        _RoutineClass('9:25 AM – 10:40 AM', 'HSS 3221', 'FJD', '403'),
        _RoutineClass('10:50 AM – 12:05 PM', 'ICT 3203', 'MJN', '403'),
        _RoutineClass('12:05 PM – 1:20 PM', 'ICT 3205', 'TA', '403'),
        _RoutineClass('2:20 PM – 3:35 PM', 'ICT 3202', 'TA', '203'),
      ],
      'Tuesday': [
        _RoutineClass('2:20 PM – 3:35 PM', 'ICT 3201', 'TA', '405'),
        _RoutineClass('3:35 PM – 4:50 PM', 'ICT 3203', 'MJN', '405'),
      ],
      'Wednesday': [
        _RoutineClass('10:50 AM – 12:05 PM', 'ICT 3204 / ICT 3208', 'MJN / ARR', '203 / 203'),
        _RoutineClass('2:20 PM – 3:35 PM', 'ICT 3207', 'ARR', '403'),
        _RoutineClass('3:35 PM – 4:50 PM', 'ICT 3205', 'TA', '403'),
      ],
      'Thursday': [],
    },
  };

  @override
  void initState() {
    super.initState();
    final profileBatch = (widget.user.batch ?? '').toUpperCase().replaceAll(' ', '');
    _batch = _batches.contains(profileBatch) ? profileBatch : '4Y1S';
  }

  @override
  Widget build(BuildContext context) {
    final isBangla = Localizations.localeOf(context).languageCode == 'bn';
    final classes = _routine[_batch]?[_day] ?? const <_RoutineClass>[];
    return Scaffold(
      appBar: AppBar(
        title: Text(isBangla ? 'ক্লাস রুটিন' : 'Class Routine'),
        actions: [
          IconButton(
            tooltip: isBangla ? 'পূর্ণ রুটিনের তথ্য' : 'Routine information',
            icon: const Icon(Icons.info_outline),
            onPressed: () => showAboutDialog(
              context: context,
              applicationName: 'Campus Barta · Class Routine',
              children: [
                Text(isBangla
                    ? 'ICT বিভাগের ৩০ নভেম্বর ২০২৬ থেকে কার্যকর রুটিন অনুসারে প্রদর্শিত।'
                    : 'Based on the ICT Department routine effective from 30 November 2026.'),
              ],
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isBangla ? 'তোমার ব্যাচ' : 'Select batch',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: _batch,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.groups_outlined),
                    ),
                    items: _batches.map((batch) => DropdownMenuItem(
                      value: batch,
                      child: Text(batch),
                    )).toList(),
                    onChanged: (value) {
                      if (value != null) setState(() => _batch = value);
                    },
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isBangla
                        ? 'ICT বিভাগ · কার্যকর ৩০ নভেম্বর ২০২৬'
                        : 'Department of ICT · Effective 30 November 2026',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.gray),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _days.map((day) => Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(_dayLabel(day, isBangla)),
                  selected: _day == day,
                  onSelected: (_) => setState(() => _day = day),
                  selectedColor: AppColors.primary.withOpacity(.25),
                ),
              )).toList(),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  _dayLabel(_day, isBangla),
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              Text(
                '${classes.length} ${isBangla ? 'টি ক্লাস' : classes.length == 1 ? 'class' : 'classes'}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.gray),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (classes.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Icon(Icons.event_available_outlined, size: 38, color: AppColors.gray),
                    const SizedBox(height: 8),
                    Text(
                      isBangla ? 'আজ কোনো ক্লাস নেই' : 'No classes scheduled',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            )
          else
            ...classes.map((item) => _ClassCard(item: item)),
          const SizedBox(height: 14),
          Text(
            isBangla
                ? 'শিক্ষক ও কক্ষের সংক্ষিপ্ত নাম অফিসিয়াল রুটিন অনুযায়ী রাখা হয়েছে।'
                : 'Teacher initials and room numbers follow the official timetable.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.gray),
          ),
        ],
      ),
    );
  }

  String _dayLabel(String day, bool bn) {
    if (!bn) return day;
    const labels = {
      'Sunday': 'রবিবার',
      'Monday': 'সোমবার',
      'Tuesday': 'মঙ্গলবার',
      'Wednesday': 'বুধবার',
      'Thursday': 'বৃহস্পতিবার',
    };
    return labels[day] ?? day;
  }
}

class _RoutineClass {
  final String time;
  final String course;
  final String teacher;
  final String room;

  const _RoutineClass(this.time, this.course, this.teacher, this.room);
}

class _ClassCard extends StatelessWidget {
  final _RoutineClass item;

  const _ClassCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 4,
              height: 62,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.course, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 5),
                  Text(item.time, style: theme.textTheme.bodyMedium),
                  const SizedBox(height: 5),
                  Wrap(
                    spacing: 14,
                    children: [
                      _Meta(icon: Icons.person_outline, text: item.teacher),
                      _Meta(icon: Icons.location_on_outlined, text: item.room == '—' ? 'Room not listed' : 'Room ${item.room}'),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  final IconData icon;
  final String text;

  const _Meta({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 15, color: AppColors.gray),
      const SizedBox(width: 4),
      Text(text, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.gray)),
    ],
  );
}
