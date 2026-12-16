import 'dart:convert';

import 'package:flutter/material.dart';

import '../services/api_client.dart';

class AdminAuditLogScreen extends StatefulWidget {
  const AdminAuditLogScreen({super.key});

  @override
  State<AdminAuditLogScreen> createState() => _AdminAuditLogScreenState();
}

class _AdminAuditLogScreenState extends State<AdminAuditLogScreen> {
  final _search = TextEditingController();
  List<Map<String, dynamic>> _logs = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final query = Uri(queryParameters: {
        'search': _search.text.trim(),
        'limit': '100',
      }).query;
      final response = await ApiClient.get('/admin/audit-logs?$query');
      if (response is! Map || response['logs'] is! List) {
        throw ApiException('Invalid audit log response.');
      }
      if (!mounted) return;
      setState(() {
        _logs = (response['logs'] as List)
            .map((item) => Map<String, dynamic>.from(item as Map))
            .toList();
      });
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _date(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (date == null) return 'Unknown time';
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}  ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  String _json(dynamic value) {
    if (value == null) return '—';
    try {
      return const JsonEncoder.withIndent('  ').convert(value is String ? jsonDecode(value) : value);
    } catch (_) {
      return value.toString();
    }
  }

  void _showDetails(Map<String, dynamic> log) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(log['action']?.toString() ?? 'Audit event'),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Actor: ${log['actor_name'] ?? 'System'}'),
                Text('Entity: ${log['entity'] ?? '—'} • ${log['entity_id'] ?? '—'}'),
                Text('Time: ${_date(log['created_at'])}'),
                const SizedBox(height: 12),
                const Text('Previous value', style: TextStyle(fontWeight: FontWeight.bold)),
                SelectableText(_json(log['old_value'])),
                const SizedBox(height: 12),
                const Text('New value', style: TextStyle(fontWeight: FontWeight.bold)),
                SelectableText(_json(log['new_value'])),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Audit Log'),
        actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _search,
              onSubmitted: (_) => _load(),
              decoration: InputDecoration(
                hintText: 'Search actor, action or record',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(onPressed: _load, icon: const Icon(Icons.search)),
                border: const OutlineInputBorder(),
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Text(_error!, textAlign: TextAlign.center),
                      ))
                    : _logs.isEmpty
                        ? const Center(child: Text('No audit events found.'))
                        : RefreshIndicator(
                            onRefresh: _load,
                            child: ListView.separated(
                              padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
                              itemCount: _logs.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 6),
                              itemBuilder: (context, index) {
                                final log = _logs[index];
                                return Card(
                                  child: ListTile(
                                    leading: const CircleAvatar(child: Icon(Icons.history)),
                                    title: Text(log['action']?.toString() ?? 'Event'),
                                    subtitle: Text(
                                      '${log['actor_name'] ?? 'System'} • ${log['entity'] ?? 'record'} • ${_date(log['created_at'])}',
                                    ),
                                    trailing: const Icon(Icons.chevron_right),
                                    onTap: () => _showDetails(log),
                                  ),
                                );
                              },
                            ),
                          ),
          ),
        ],
      ),
    );
  }
}
