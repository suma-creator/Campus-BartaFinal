import 'package:flutter/material.dart';

import '../services/api_client.dart';

class AcademicCalendarScreen extends StatefulWidget {
  final String userRole;

  const AcademicCalendarScreen({super.key, required this.userRole});

  @override
  State<AcademicCalendarScreen> createState() => _AcademicCalendarScreenState();
}

class _AcademicCalendarScreenState extends State<AcademicCalendarScreen> {
  List<Map<String, dynamic>> events = [];
  bool loading = true;
  String? error;

  bool get admin => widget.userRole == 'admin';
  bool get bn => Localizations.localeOf(context).languageCode == 'bn';

  String tr(String en, String bangla) => bn ? bangla : en;

  static const categories = <String, String>{
    'academic': 'Academic',
    'exam': 'Exam',
    'admission': 'Admission',
    'holiday': 'Holiday',
    'event': 'Campus event',
    'other': 'Other',
  };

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
      final data = await ApiClient.get('/calendar');
      if (!mounted) return;
      setState(() {
        events = ((data['events'] as List?) ?? [])
            .map((event) => Map<String, dynamic>.from(event as Map))
            .toList();
      });
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> createEvent() async {
    final title = TextEditingController();
    final description = TextEditingController();
    final venue = TextEditingController();
    final batch = TextEditingController();

    DateTime date = DateTime.now().add(const Duration(days: 1));
    TimeOfDay time = const TimeOfDay(hour: 9, minute: 0);
    String category = 'academic';
    bool allDay = false;
    bool published = true;

    final payload = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(tr('Add calendar event', 'ক্যালেন্ডারে ইভেন্ট যোগ করুন')),
              content: SizedBox(
                width: 460,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: title,
                        decoration: InputDecoration(labelText: tr('Title', 'শিরোনাম')),
                      ),
                      TextField(
                        controller: description,
                        maxLines: 3,
                        decoration: InputDecoration(labelText: tr('Description', 'বিবরণ')),
                      ),
                      DropdownButtonFormField<String>(
                        initialValue: category,
                        decoration: InputDecoration(labelText: tr('Category', 'ধরন')),
                        items: categories.entries
                            .map((entry) => DropdownMenuItem(
                                  value: entry.key,
                                  child: Text(entry.value),
                                ))
                            .toList(),
                        onChanged: (value) {
                          setDialogState(() => category = value ?? 'academic');
                        },
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '${tr('Date', 'তারিখ')}: ${date.day}/${date.month}/${date.year}',
                        ),
                        trailing: const Icon(Icons.calendar_month),
                        onTap: () async {
                          final selected = await showDatePicker(
                            context: dialogContext,
                            initialDate: date,
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2100),
                          );
                          if (selected != null) {
                            setDialogState(() => date = selected);
                          }
                        },
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(tr('All day', 'সারাদিন')),
                        value: allDay,
                        onChanged: (value) {
                          setDialogState(() => allDay = value);
                        },
                      ),
                      if (!allDay)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text('${tr('Time', 'সময়')}: ${time.format(context)}'),
                          trailing: const Icon(Icons.schedule),
                          onTap: () async {
                            final selected = await showTimePicker(
                              context: dialogContext,
                              initialTime: time,
                            );
                            if (selected != null) {
                              setDialogState(() => time = selected);
                            }
                          },
                        ),
                      TextField(
                        controller: venue,
                        decoration: InputDecoration(
                          labelText: tr('Venue (optional)', 'স্থান (ঐচ্ছিক)'),
                        ),
                      ),
                      TextField(
                        controller: batch,
                        decoration: InputDecoration(
                          labelText: tr('Target batch (optional)', 'নির্দিষ্ট ব্যাচ (ঐচ্ছিক)'),
                        ),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(tr('Publish now', 'এখনই প্রকাশ করুন')),
                        value: published,
                        onChanged: (value) {
                          setDialogState(() => published = value);
                        },
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: Text(tr('Cancel', 'বাতিল')),
                ),
                FilledButton(
                  onPressed: title.text.trim().length < 3
                      ? null
                      : () {
                          Navigator.pop(dialogContext, {
                            'title': title.text.trim(),
                            'description': description.text.trim(),
                            'category': category,
                            'starts_at': DateTime(
                              date.year,
                              date.month,
                              date.day,
                              allDay ? 0 : time.hour,
                              allDay ? 0 : time.minute,
                            ).toUtc().toIso8601String(),
                            'is_all_day': allDay,
                            'venue': venue.text.trim().isEmpty ? null : venue.text.trim(),
                            'target_batch':
                                batch.text.trim().isEmpty ? null : batch.text.trim(),
                            'is_published': published,
                          });
                        },
                  child: Text(tr('Save', 'সংরক্ষণ')),
                ),
              ],
            );
          },
        );
      },
    );

    if (payload != null) {
      try {
        await ApiClient.post('/calendar', body: payload);
        await load();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.toString())),
          );
        }
      }
    }

    title.dispose();
    description.dispose();
    venue.dispose();
    batch.dispose();
  }

  Future<void> remove(String id) async {
    try {
      await ApiClient.delete('/calendar/$id');
      await load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Academic Calendar', 'একাডেমিক ক্যালেন্ডার')),
        actions: [
          IconButton(onPressed: load, icon: const Icon(Icons.refresh)),
        ],
      ),
      floatingActionButton: admin
          ? FloatingActionButton.extended(
              onPressed: createEvent,
              icon: const Icon(Icons.add),
              label: Text(tr('Add event', 'ইভেন্ট যোগ করুন')),
            )
          : null,
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? Center(child: Text(error!))
              : events.isEmpty
                  ? Center(child: Text(tr('No upcoming events.', 'সামনে কোনো ইভেন্ট নেই।')))
                  : RefreshIndicator(
                      onRefresh: load,
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: events.length,
                        itemBuilder: (context, index) {
                          final event = events[index];
                          final date = DateTime.parse(event['starts_at'].toString()).toLocal();
                          final month = [
                            'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
                            'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
                          ][date.month - 1];
                          final category = categories[event['category']] ?? 'Other';

                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: ListTile(
                              leading: Container(
                                width: 50,
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.primaryContainer,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      date.day.toString(),
                                      style: Theme.of(context).textTheme.titleLarge,
                                    ),
                                    Text(month, style: Theme.of(context).textTheme.labelSmall),
                                  ],
                                ),
                              ),
                              title: Text(
                                event['title'].toString(),
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                              subtitle: Text(
                                '$category · ${event['is_all_day'] == true ? tr('All day', 'সারাদিন') : TimeOfDay.fromDateTime(date).format(context)}'
                                '${event['venue'] == null ? '' : '\n${event['venue']}'}'
                                '${event['target_batch'] == null ? '' : ' · Batch ${event['target_batch']}'}',
                              ),
                              isThreeLine:
                                  event['venue'] != null || event['target_batch'] != null,
                              trailing: admin
                                  ? IconButton(
                                      icon: const Icon(Icons.delete_outline),
                                      onPressed: () => remove(event['id'].toString()),
                                    )
                                  : null,
                            ),
                          );
                        },
                      ),
                    ),
    );
  }
}
