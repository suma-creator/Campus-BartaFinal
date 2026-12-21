import 'package:flutter/material.dart';
import '../services/academic_calendar_service.dart';
import '../services/app_localizations.dart';
import '../theme/app_colors.dart';

class AcademicCalendarScreen extends StatefulWidget {
  final String userRole;
  const AcademicCalendarScreen({super.key, required this.userRole});

  @override
  State<AcademicCalendarScreen> createState() => _AcademicCalendarScreenState();
}

class _AcademicCalendarScreenState extends State<AcademicCalendarScreen> {
  bool get admin => widget.userRole == 'admin';
  String tr(String value) => AppLocalizations.of(context).translate(value);

  bool loading = true;
  String? error;
  List<CalendarEvent> events = [];
  DateTime selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final result = await AcademicCalendarService.load(month: selectedMonth);
      if (mounted) setState(() => events = result);
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  String dateLabel(DateTime value) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${value.day} ${months[value.month - 1]} ${value.year}';
  }

  String monthLabel(DateTime value) {
    const months = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December'
    ];
    return '${months[value.month - 1]} ${value.year}';
  }

  bool sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  bool eventCoversDate(CalendarEvent event, DateTime day) {
    final start = DateTime.parse(event.startsOn);
    final end = DateTime.parse(event.endsOn);
    final value = DateTime(day.year, day.month, day.day);
    return !value.isBefore(DateTime(start.year, start.month, start.day)) &&
        !value.isAfter(DateTime(end.year, end.month, end.day));
  }

  List<CalendarEvent> eventsForDate(DateTime day) =>
      events.where((event) => eventCoversDate(event, day)).toList();

  void changeMonth(int delta) {
    setState(() {
      selectedMonth = DateTime(selectedMonth.year, selectedMonth.month + delta);
      selectedDate = DateTime(selectedMonth.year, selectedMonth.month, 1);
    });
    load();
  }

  Future<void> chooseMonth() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: selectedMonth,
      firstDate: DateTime(2020),
      lastDate: DateTime(2040),
      initialDatePickerMode: DatePickerMode.year,
    );
    if (picked != null) {
      setState(() {
        selectedMonth = DateTime(picked.year, picked.month);
        selectedDate = DateTime(picked.year, picked.month, 1);
      });
      await load();
    }
  }

  Color eventColor(String type) => switch (type) {
        'exam' => Colors.deepOrange,
        'admission' => Colors.purple,
        'registration' => Colors.blue,
        'holiday' => Colors.green,
        _ => AppColors.primary,
      };

  Future<void> edit([CalendarEvent? old]) async {
    final title = TextEditingController(text: old?.title ?? '');
    final desc = TextEditingController(text: old?.description ?? '');
    final place = TextEditingController(text: old?.location ?? '');
    var type = old?.eventType ?? 'academic';
    var start = DateTime.tryParse(old?.startsOn ?? '') ?? selectedDate;
    var end = DateTime.tryParse(old?.endsOn ?? '') ?? start;
    var allDay = old?.allDay ?? true;
    var published = old?.isPublished ?? false;
    final formKey = GlobalKey<FormState>();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) {
          Future<void> pickDate(bool isStart) async {
            final picked = await showDatePicker(
              context: ctx,
              initialDate: isStart ? start : end,
              firstDate: DateTime(2020),
              lastDate: DateTime(2040),
            );
            if (picked != null) {
              refresh(() {
                if (isStart) {
                  start = picked;
                  if (end.isBefore(start)) end = start;
                } else {
                  end = picked.isBefore(start) ? start : picked;
                }
              });
            }
          }

          return AlertDialog(
            title: Text(tr(old == null ? 'Add calendar event' : 'Edit calendar event')),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        controller: title,
                        maxLength: 160,
                        decoration: InputDecoration(labelText: tr('Event title')),
                        validator: (value) => value == null || value.trim().length < 2
                            ? tr('Enter an event title')
                            : null,
                      ),
                      DropdownButtonFormField<String>(
                        value: type,
                        decoration: InputDecoration(labelText: tr('Event type')),
                        items: ['academic', 'exam', 'admission', 'registration', 'holiday', 'other']
                            .map((value) => DropdownMenuItem(
                                  value: value,
                                  child: Text(tr(value[0].toUpperCase() + value.substring(1))),
                                ))
                            .toList(),
                        onChanged: (value) => refresh(() => type = value ?? 'academic'),
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('${tr('Starts')}: ${dateLabel(start)}'),
                        trailing: const Icon(Icons.calendar_today),
                        onTap: () => pickDate(true),
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('${tr('Ends')}: ${dateLabel(end)}'),
                        trailing: const Icon(Icons.event),
                        onTap: () => pickDate(false),
                      ),
                      TextFormField(
                        controller: place,
                        decoration: InputDecoration(labelText: tr('Location (optional)')),
                      ),
                      TextFormField(
                        controller: desc,
                        maxLines: 3,
                        maxLength: 3000,
                        decoration: InputDecoration(labelText: tr('Description (optional)')),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: allDay,
                        title: Text(tr('All-day event')),
                        onChanged: (value) => refresh(() => allDay = value),
                      ),
                      if (admin)
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          value: published,
                          title: Text(tr('Publish to students and teachers')),
                          onChanged: (value) => refresh(() => published = value),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(tr('Cancel')),
              ),
              FilledButton(
                onPressed: () {
                  if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
                },
                child: Text(tr('Save')),
              ),
            ],
          );
        },
      ),
    );

    if (ok != true) return;
    final event = CalendarEvent(
      id: old?.id ?? '',
      title: title.text.trim(),
      description: desc.text.trim().isEmpty ? null : desc.text.trim(),
      location: place.text.trim().isEmpty ? null : place.text.trim(),
      eventType: type,
      startsOn: start.toIso8601String().substring(0, 10),
      endsOn: end.toIso8601String().substring(0, 10),
      allDay: allDay,
      isPublished: published,
    );

    try {
      await AcademicCalendarService.save(event, create: old == null);
      if (mounted) {
        setState(() => selectedDate = start);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('Calendar event saved.'))),
        );
        await load();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> remove(CalendarEvent event) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Delete event?')),
        content: Text(event.title),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('Delete')),
          ),
        ],
      ),
    );
    if (yes == true) {
      try {
        await AcademicCalendarService.delete(event.id);
        await load();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
        }
      }
    }
  }

  Widget buildMonthGrid(BuildContext context) {
    const weekdays = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];
    final firstDay = DateTime(selectedMonth.year, selectedMonth.month, 1);
    final daysInMonth = DateTime(selectedMonth.year, selectedMonth.month + 1, 0).day;
    final leadingDays = firstDay.weekday % 7;
    final cellCount = ((leadingDays + daysInMonth + 6) ~/ 7) * 7;
    final today = DateTime.now();
    final theme = Theme.of(context);

    return Column(
      children: [
        Row(
          children: weekdays
              .map((day) => Expanded(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Text(
                          day,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ))
              .toList(),
        ),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: cellCount,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            childAspectRatio: 0.88,
          ),
          itemBuilder: (context, index) {
            final dayNumber = index - leadingDays + 1;
            if (dayNumber < 1 || dayNumber > daysInMonth) {
              return const SizedBox.shrink();
            }
            final day = DateTime(selectedMonth.year, selectedMonth.month, dayNumber);
            final dayEvents = eventsForDate(day);
            final isSelected = sameDay(day, selectedDate);
            final isToday = sameDay(day, today);
            final colors = dayEvents.map((event) => eventColor(event.eventType)).toList();

            return Padding(
              padding: const EdgeInsets.all(2),
              child: Material(
                color: isSelected
                    ? theme.colorScheme.primary
                    : isToday
                        ? theme.colorScheme.primary.withOpacity(0.09)
                        : Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: isToday && !isSelected
                      ? BorderSide(color: theme.colorScheme.primary, width: 1.2)
                      : BorderSide.none,
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => setState(() => selectedDate = day),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '$dayNumber',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: isSelected || isToday ? FontWeight.w800 : FontWeight.w500,
                          color: isSelected ? theme.colorScheme.onPrimary : null,
                        ),
                      ),
                      const SizedBox(height: 4),
                      SizedBox(
                        height: 5,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: colors.take(3).map((color) => Container(
                            width: 5,
                            height: 5,
                            margin: const EdgeInsets.symmetric(horizontal: 1),
                            decoration: BoxDecoration(
                              color: isSelected ? theme.colorScheme.onPrimary : color,
                              shape: BoxShape.circle,
                            ),
                          )).toList(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget eventTile(CalendarEvent event) {
    final color = eventColor(event.eventType);
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        leading: Container(
          width: 42,
          height: 48,
          decoration: BoxDecoration(
            color: color.withOpacity(.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(Icons.event, color: color),
        ),
        title: Text(event.title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(event.startsOn == event.endsOn
                ? dateLabel(DateTime.parse(event.startsOn))
                : '${dateLabel(DateTime.parse(event.startsOn))} – ${dateLabel(DateTime.parse(event.endsOn))}'),
            Text(
              tr(event.eventType[0].toUpperCase() + event.eventType.substring(1)),
              style: TextStyle(color: color, fontWeight: FontWeight.w600),
            ),
            if (event.location != null) Text(event.location!),
            if (event.description != null) Text(event.description!),
            if (admin && !event.isPublished) Text(tr('Draft / not published')),
          ],
        ),
        trailing: admin
            ? PopupMenuButton<String>(
                onSelected: (value) => value == 'edit' ? edit(event) : remove(event),
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'edit', child: Text(tr('Edit'))),
                  PopupMenuItem(value: 'delete', child: Text(tr('Delete'))),
                ],
              )
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selectedEvents = eventsForDate(selectedDate);
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Academic Calendar')),
        actions: [
          IconButton(
            tooltip: tr('Today'),
            onPressed: () {
              final now = DateTime.now();
              setState(() {
                selectedMonth = DateTime(now.year, now.month);
                selectedDate = now;
              });
              load();
            },
            icon: const Icon(Icons.today),
          ),
          IconButton(onPressed: load, icon: const Icon(Icons.refresh)),
        ],
      ),
      floatingActionButton: admin
          ? FloatingActionButton.extended(
              onPressed: () => edit(),
              icon: const Icon(Icons.add),
              label: Text(tr('Add event')),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
          children: [
            if (loading) const LinearProgressIndicator(),
            if (error != null)
              MaterialBanner(
                content: Text('${tr('Could not refresh calendar')}: $error'),
                leading: const Icon(Icons.cloud_off_outlined),
                actions: [
                  TextButton(onPressed: load, child: Text(tr('Retry'))),
                ],
              ),
            Card(
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 12),
                child: Column(
                  children: [
                    Row(
                      children: [
                        IconButton(
                          tooltip: tr('Previous month'),
                          onPressed: () => changeMonth(-1),
                          icon: const Icon(Icons.chevron_left),
                        ),
                        Expanded(
                          child: InkWell(
                            onTap: chooseMonth,
                            borderRadius: BorderRadius.circular(8),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    monthLabel(selectedMonth),
                                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                          fontWeight: FontWeight.w800,
                                        ),
                                  ),
                                  const SizedBox(width: 4),
                                  const Icon(Icons.arrow_drop_down),
                                ],
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: tr('Next month'),
                          onPressed: () => changeMonth(1),
                          icon: const Icon(Icons.chevron_right),
                        ),
                      ],
                    ),
                    buildMonthGrid(context),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: Text(
                    dateLabel(selectedDate),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
                Text(
                  '${selectedEvents.length} ${tr('events')}',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (selectedEvents.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 28),
                child: Column(
                  children: [
                    Icon(Icons.event_available_outlined,
                        size: 38, color: Theme.of(context).colorScheme.onSurfaceVariant),
                    const SizedBox(height: 8),
                    Text(tr('No events on this date.')),
                  ],
                ),
              )
            else
              ...selectedEvents.map(eventTile),
            const SizedBox(height: 12),
            Row(
              children: [
                _legendDot(eventColor('academic'), tr('Academic')),
                const SizedBox(width: 12),
                _legendDot(eventColor('exam'), tr('Exam')),
                const SizedBox(width: 12),
                _legendDot(eventColor('holiday'), tr('Holiday')),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _legendDot(Color color, String label) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(label, style: Theme.of(context).textTheme.labelSmall),
        ],
      );
}
