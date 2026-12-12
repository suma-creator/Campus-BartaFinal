import 'package:flutter/material.dart';

import '../services/api_client.dart';
import '../theme/app_colors.dart';

class NoticesScreen extends StatefulWidget {
  final String userRole;
  const NoticesScreen({super.key, required this.userRole});

  @override
  State<NoticesScreen> createState() => _NoticesScreenState();
}

class _NoticesScreenState extends State<NoticesScreen> {
  List<Map<String, dynamic>> _notices = [];
  bool _loading = true;
  String? _error;

  bool get _isAdmin => widget.userRole == 'admin';
  bool get _bn => Localizations.localeOf(context).languageCode == 'bn';

  String _category(String value) {
    if (!_bn) {
      switch (value) {
        case 'academic': return 'Academic';
        case 'exam': return 'Exam';
        case 'admission': return 'Admission';
        default: return 'General';
      }
    }
    switch (value) {
      case 'academic': return 'একাডেমিক';
      case 'exam': return 'পরীক্ষা';
      case 'admission': return 'ভর্তি';
      default: return 'সাধারণ';
    }
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final data = await ApiClient.get('/notices');
      if (data is! Map || data['notices'] is! List) {
        throw ApiException('Notice data পাওয়া যায়নি।');
      }
      if (!mounted) return;
      setState(() => _notices = (data['notices'] as List)
          .map((item) => Map<String, dynamic>.from(item as Map)).toList());
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _createNotice() async {
    final title = TextEditingController();
    final body = TextEditingController();
    final batch = TextEditingController();
    String category = 'general';
    bool pinned = false;
    bool published = true;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(_bn ? 'নতুন নোটিশ প্রকাশ' : 'Publish a notice'),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextField(controller: title, maxLength: 160,
                  decoration: InputDecoration(labelText: _bn ? 'শিরোনাম' : 'Title')),
                const SizedBox(height: 8),
                TextField(controller: body, minLines: 4, maxLines: 8, maxLength: 10000,
                  decoration: InputDecoration(labelText: _bn ? 'বিস্তারিত' : 'Details')),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: category,
                  decoration: InputDecoration(labelText: _bn ? 'ধরন' : 'Category'),
                  items: ['academic', 'exam', 'admission', 'general']
                      .map((v) => DropdownMenuItem(value: v, child: Text(_category(v)))).toList(),
                  onChanged: (v) => setDialogState(() => category = v ?? 'general'),
                ),
                const SizedBox(height: 8),
                TextField(controller: batch,
                  decoration: InputDecoration(
                    labelText: _bn ? 'নির্দিষ্ট Batch (ঐচ্ছিক)' : 'Target batch (optional)',
                    hintText: 'e.g. 2022-23',
                  )),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(_bn ? 'পিন করে রাখুন' : 'Pin this notice'),
                  value: pinned,
                  onChanged: (v) => setDialogState(() => pinned = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(_bn ? 'এখনই প্রকাশ করুন' : 'Publish immediately'),
                  value: published,
                  onChanged: (v) => setDialogState(() => published = v),
                ),
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(_bn ? 'বাতিল' : 'Cancel')),
            FilledButton(onPressed: () {
              if (title.text.trim().length >= 3 && body.text.trim().length >= 5) {
                Navigator.pop(dialogContext, true);
              }
            }, child: Text(_bn ? 'সংরক্ষণ' : 'Save')),
          ],
        ),
      ),
    );

    if (saved == true) {
      try {
        await ApiClient.post('/notices', body: {
          'title': title.text.trim(),
          'body': body.text.trim(),
          'category': category,
          'target_batch': batch.text.trim().isEmpty ? null : batch.text.trim(),
          'is_pinned': pinned,
          'is_published': published,
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(_bn ? 'নোটিশ সংরক্ষণ হয়েছে।' : 'Notice saved.'),
          ));
          await _load();
        }
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())));
      }
    }
    title.dispose();
    body.dispose();
    batch.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(_bn ? 'নোটিশ বোর্ড' : 'Notice Board'),
        actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))],
      ),
      floatingActionButton: _isAdmin
          ? FloatingActionButton.extended(
              onPressed: _createNotice,
              icon: const Icon(Icons.add),
              label: Text(_bn ? 'নোটিশ দিন' : 'Add notice'),
            )
          : null,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    OutlinedButton(onPressed: _load,
                      child: Text(_bn ? 'আবার চেষ্টা করুন' : 'Retry')),
                  ]),
                ))
              : _notices.isEmpty
                  ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.campaign_outlined, size: 48, color: AppColors.gray),
                      const SizedBox(height: 12),
                      Text(_bn ? 'এখনো কোনো নোটিশ নেই' : 'No notices yet'),
                    ]))
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
                        itemCount: _notices.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final notice = _notices[index];
                          final published = notice['is_published'] == true;
                          return Card(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                                  Chip(label: Text(_category(notice['category']?.toString() ?? 'general'))),
                                  if (notice['is_pinned'] == true)
                                    const Chip(avatar: Icon(Icons.push_pin, size: 15), label: Text('Pinned')),
                                  if (_isAdmin && !published)
                                    const Chip(label: Text('Draft')),
                                  if (notice['target_batch'] != null)
                                    Chip(label: Text('Batch ${notice['target_batch']}')),
                                ]),
                                const SizedBox(height: 6),
                                Text(notice['title']?.toString() ?? '',
                                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                                const SizedBox(height: 8),
                                Text(notice['body']?.toString() ?? ''),
                                const SizedBox(height: 10),
                                Text(
                                  '${notice['author_name'] ?? 'Campus Barta'} · ${(notice['created_at'] ?? '').toString().split('T').first}',
                                  style: theme.textTheme.labelSmall?.copyWith(color: AppColors.gray),
                                ),
                              ]),
                            ),
                          );
                        },
                      ),
                    ),
    );
  }
}
