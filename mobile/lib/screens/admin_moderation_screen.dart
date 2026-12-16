import 'package:flutter/material.dart';

import '../services/api_client.dart';

class AdminModerationScreen extends StatefulWidget {
  const AdminModerationScreen({super.key});

  @override
  State<AdminModerationScreen> createState() => _AdminModerationScreenState();
}

class _AdminModerationScreenState extends State<AdminModerationScreen> {
  List<Map<String, dynamic>> _pending = [];
  List<Map<String, dynamic>> _reports = [];
  bool _loading = true;
  String? _error;
  final Set<String> _working = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await ApiClient.get('/admin/moderation');
      if (response is! Map) throw ApiException('Invalid moderation response.');
      if (!mounted) return;
      setState(() {
        _pending = ((response['pending_resources'] as List?) ?? [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        _reports = ((response['reports'] as List?) ?? [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
      });
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _review(Map<String, dynamic> item, String status) async {
    final id = item['id'].toString();
    setState(() => _working.add(id));
    try {
      await ApiClient.post('/question-bank/$id/review', body: {'status': status});
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(status == 'approved' ? 'Resource approved.' : 'Resource rejected.')),
      );
      await _load();
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) setState(() => _working.remove(id));
    }
  }

  Future<void> _dismiss(Map<String, dynamic> report) async {
    final id = report['id'].toString();
    setState(() => _working.add(id));
    try {
      await ApiClient.post('/admin/moderation/reports/$id/dismiss', body: const {});
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Report resolved.')));
      await _load();
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) setState(() => _working.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Content Moderation'),
        actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(_error!, textAlign: TextAlign.center),
                ))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Text('Pending uploads (${_pending.length})',
                          style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 8),
                      if (_pending.isEmpty)
                        const Card(child: ListTile(
                          leading: Icon(Icons.check_circle_outline),
                          title: Text('No resources waiting for approval'),
                        )),
                      ..._pending.map((item) => Card(
                        child: ListTile(
                          title: Text(item['title']?.toString() ?? 'Untitled resource'),
                          subtitle: Text('${item['resource_type'] ?? ''} • ${item['course_code'] ?? '—'} • ${item['file_name'] ?? 'External link'}'),
                          isThreeLine: true,
                          trailing: PopupMenuButton<String>(
                            onSelected: (value) => _review(item, value),
                            itemBuilder: (_) => const [
                              PopupMenuItem(value: 'approved', child: Text('Approve')),
                              PopupMenuItem(value: 'rejected', child: Text('Reject')),
                            ],
                          ),
                        ),
                      )),
                      const SizedBox(height: 22),
                      Text('User reports (${_reports.length})',
                          style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 8),
                      if (_reports.isEmpty)
                        const Card(child: ListTile(
                          leading: Icon(Icons.inbox_outlined),
                          title: Text('No open reports'),
                        )),
                      ..._reports.map((report) => Card(
                        child: ListTile(
                          leading: const Icon(Icons.flag_outlined),
                          title: Text(report['title']?.toString() ?? 'Reported resource'),
                          subtitle: Text('By ${report['reporter_name'] ?? 'Unknown'} • ${report['reason'] ?? ''}'),
                          isThreeLine: true,
                          trailing: IconButton(
                            tooltip: 'Resolve report',
                            onPressed: _working.contains(report['id'].toString())
                                ? null
                                : () => _dismiss(report),
                            icon: const Icon(Icons.done),
                          ),
                        ),
                      )),
                    ],
                  ),
                ),
    );
  }
}
