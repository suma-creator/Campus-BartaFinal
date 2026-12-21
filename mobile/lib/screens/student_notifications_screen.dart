import 'package:flutter/material.dart';

import '../services/api_client.dart';

class StudentNotificationsScreen extends StatefulWidget {
  final bool includeAssignments;
  const StudentNotificationsScreen({super.key, this.includeAssignments = true});

  @override
  State<StudentNotificationsScreen> createState() => _StudentNotificationsScreenState();
}

class _StudentNotificationsScreenState extends State<StudentNotificationsScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final requests = <Future<dynamic>>[
        ApiClient.get('/notices'),
        ApiClient.get('/cr-announcements'),
        if (widget.includeAssignments) ApiClient.get('/assignments/student'),
      ];
      final results = await Future.wait(requests);
      final notices = results[0] is Map
          ? (results[0]['notices'] as List? ?? const [])
          : const [];
      final updates = results[1] is Map
          ? (results[1]['announcements'] as List? ?? const [])
          : const [];
      final assignments = widget.includeAssignments && results.length > 2 && results[2] is Map
          ? (results[2]['assignments'] as List? ?? const [])
          : const [];

      final combined = <Map<String, dynamic>>[
        for (final item in notices)
          if (item is Map)
            {
              'title': item['title']?.toString() ?? 'Notice',
              'body': item['body']?.toString() ?? '',
              'kind': 'University notice',
              'author': item['author_name']?.toString() ?? 'Campus Barta',
              'date': item['published_at'] ?? item['created_at'],
              'pinned': item['is_pinned'] == true,
            },
        for (final item in assignments)
          if (item is Map)
            {
              'title': item['title']?.toString() ?? 'New assignment',
              'body': 'Deadline: ${item['deadline'] ?? 'Not specified'}',
              'kind': 'Assignment',
              'author': item['course_title']?.toString() ?? item['code']?.toString() ?? 'Teacher',
              'date': item['published_at'],
              'pinned': false,
            },
        for (final item in updates)
          if (item is Map && item['status'] == 'published')
            {
              'title': item['title']?.toString() ?? 'Class update',
              'body': item['body']?.toString() ?? '',
              'kind': 'Update from your CR',
              'author': item['author_name']?.toString() ?? 'Class representative',
              'date': item['created_at'],
              'pinned': false,
            },
      ];
      combined.sort((a, b) {
        final ad = DateTime.tryParse(a['date']?.toString() ?? '') ?? DateTime(2000);
        final bd = DateTime.tryParse(b['date']?.toString() ?? '') ?? DateTime(2000);
        return bd.compareTo(ad);
      });
      if (mounted) {
        setState(() {
          _items = combined;
          _loading = false;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  String _date(dynamic raw) {
    final value = DateTime.tryParse(raw?.toString() ?? '');
    if (value == null) return '';
    return '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications & Updates'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _loading && _items.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : _error != null && _items.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.cloud_off_outlined, size: 42),
                        const SizedBox(height: 12),
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        FilledButton(onPressed: _load, child: const Text('Try again')),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: _items.isEmpty
                      ? ListView(
                          children: const [
                            SizedBox(height: 120),
                            Icon(Icons.notifications_off_outlined, size: 48, color: Colors.grey),
                            SizedBox(height: 12),
                            Center(child: Text('You are all caught up.')),
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(12),
                          itemCount: _items.length,
                          itemBuilder: (context, index) {
                            final item = _items[index];
                            final kind = item['kind'];
                            return Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              child: ListTile(
                                contentPadding: const EdgeInsets.all(14),
                                leading: CircleAvatar(
                                  child: Icon(kind == 'Update from your CR'
                                      ? Icons.record_voice_over_outlined
                                      : kind == 'Assignment'
                                          ? Icons.assignment_outlined
                                          : Icons.campaign_outlined),
                                ),
                                title: Text(item['title'], style: const TextStyle(fontWeight: FontWeight.w700)),
                                subtitle: Padding(
                                  padding: const EdgeInsets.only(top: 7),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(item['body']),
                                      const SizedBox(height: 8),
                                      Text('$kind • ${item['author']}',
                                          style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w600)),
                                      if (_date(item['date']).isNotEmpty)
                                        Text(_date(item['date']), style: Theme.of(context).textTheme.bodySmall),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
    );
  }
}
