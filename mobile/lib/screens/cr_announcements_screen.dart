import 'package:flutter/material.dart';

import '../services/app_localizations.dart';
import '../services/cr_announcements_service.dart';

class CrAnnouncementsScreen extends StatefulWidget {
  final String userRole;

  const CrAnnouncementsScreen({super.key, required this.userRole});

  @override
  State<CrAnnouncementsScreen> createState() => _CrAnnouncementsScreenState();
}

class _CrAnnouncementsScreenState extends State<CrAnnouncementsScreen> {
  bool loading = true;
  bool canPost = false;
  String? error;
  List<CrAnnouncement> items = [];
  List<CrRepresentative> reps = [];

  bool get admin => widget.userRole == 'admin';

  String tr(String value) =>
      AppLocalizations.of(context).translate(value);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final data = await CrAnnouncementsService.load();
      final representatives = admin
          ? await CrAnnouncementsService.representatives()
          : <CrRepresentative>[];
      if (mounted) {
        setState(() {
          canPost = data['canPost'] as bool;
          items = data['items'] as List<CrAnnouncement>;
          reps = representatives;
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _compose({CrAnnouncement? existing}) async {
    final title = TextEditingController(text: existing?.title ?? '');
    final body = TextEditingController(text: existing?.body ?? '');
    final formKey = GlobalKey<FormState>();

    final submitted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr(existing == null ? 'Post class update' : 'Edit class update')),
        content: SizedBox(
          width: 440,
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: title,
                    maxLength: 160,
                    decoration: InputDecoration(labelText: tr('Title')),
                    validator: (value) =>
                        value == null || value.trim().length < 3
                            ? 'Enter at least 3 characters'
                            : null,
                  ),
                  TextFormField(
                    controller: body,
                    minLines: 5,
                    maxLines: 9,
                    maxLength: 6000,
                    decoration:
                        InputDecoration(labelText: tr('Announcement details')),
                    validator: (value) =>
                        value == null || value.trim().isEmpty
                            ? 'Details are required'
                            : null,
                  ),
                  const SizedBox(height: 8),
                  Text(tr(
                    'This update will be visible to your own batch and section immediately. Keep it accurate and relevant.',
                  )),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(tr('Cancel')),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(dialogContext, true);
              }
            },
            child: Text(tr(existing == null ? 'Publish class update' : 'Save changes')),
          ),
        ],
      ),
    );

    if (submitted == true) {
      try {
        if (existing == null) {
          await CrAnnouncementsService.submit(title: title.text.trim(), body: body.text.trim());
        } else {
          await CrAnnouncementsService.update(existing.id, title: title.text.trim(), body: body.text.trim());
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(tr(existing == null ? 'Class update published.' : 'Class update updated.'))),
          );
        }
        await _load();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.toString())),
          );
        }
      }
    }
    title.dispose();
    body.dispose();
  }

  Future<void> _appoint() async {
    final id = TextEditingController();
    final appointed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('Appoint CR representative')),
        content: TextField(
          controller: id,
          decoration: InputDecoration(labelText: tr('Student ID / Login ID')),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(tr('Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(tr('Appoint')),
          ),
        ],
      ),
    );

    if (appointed == true && id.text.trim().isNotEmpty) {
      try {
        await CrAnnouncementsService.appoint(id.text.trim());
        await _load();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.toString())),
          );
        }
      }
    }
    id.dispose();
  }

  Future<void> _review(CrAnnouncement item, String status) async {
    try {
      await CrAnnouncementsService.review(item.id, status);
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  Future<void> _removeRep(CrRepresentative rep) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Remove CR appointment?')),
        content: Text('${rep.name} will immediately lose CR posting permission.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('Remove CR'))),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await CrAnnouncementsService.removeRepresentative(rep.id);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${rep.name} is no longer a CR.')),
      );
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _delete(CrAnnouncement item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('Delete class update?')),
        content: Text(tr('Are you sure you want to delete this class update? This action cannot be undone.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(tr('Cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(dialogContext).colorScheme.error),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(tr('Delete')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await CrAnnouncementsService.delete(item.id);
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  String _date(DateTime? date) =>
      date == null ? '' : '${date.day}/${date.month}/${date.year}';

  Widget _buildBody() {
    if (loading && items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (error != null && items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(onPressed: _load, child: Text(tr('Retry'))),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (admin) _buildRepresentativesCard(),
          if (!admin && canPost)
            Card(
              color: Theme.of(context).colorScheme.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [const Icon(Icons.verified_user_outlined), const SizedBox(width: 8), Expanded(child: Text(tr('Class Representative Workspace'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)))]),
                  const SizedBox(height: 8),
                  Text(tr('You are an appointed CR. You can publish class updates for your own batch and section, and edit or remove your own updates.')),
                  const SizedBox(height: 8),
                  Align(alignment: Alignment.centerRight, child: FilledButton.icon(onPressed: () => _compose(), icon: const Icon(Icons.add), label: Text(tr('Post class update')))),
                ]),
              ),
            ),
          if (!admin && !canPost)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(tr(
                  'CR announcements are submitted by appointed class representatives. You can read published announcements here.',
                )),
              ),
            ),
          if (admin && items.any((item) => item.status == 'pending'))
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 8),
              child: Text(
                tr('Pending review'),
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.all(30),
              child: Center(child: Text(tr('No CR announcements yet.'))),
            ),
          for (final item in items) _buildAnnouncementCard(item),
        ],
      ),
    );
  }

  Widget _buildRepresentativesCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    tr('CR Representatives'),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
                FilledButton.icon(
                  onPressed: _appoint,
                  icon: const Icon(Icons.person_add_alt_1),
                  label: Text(tr('Appoint')),
                ),
              ],
            ),
            if (reps.isEmpty)
              Text(tr('No CR representatives appointed yet.')),
            for (final rep in reps)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(rep.name),
                subtitle: Text(
                  '${rep.loginId} • ${rep.batch} • ${rep.departmentName}',
                ),
                trailing: IconButton(
                  tooltip: tr('Remove appointment'),
                  onPressed: () => _removeRep(rep),
                  icon: const Icon(Icons.person_remove_alt_1),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildAnnouncementCard(CrAnnouncement item) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    item.title,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                Chip(label: Text(item.status.toUpperCase())),
              ],
            ),
            Text(
              '${item.authorName} • ${item.batch ?? ''} • ${_date(item.createdAt)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 9),
            Text(item.body),
            if (admin && item.status == 'pending')
              Align(
                alignment: Alignment.centerRight,
                child: Wrap(
                  children: [
                    TextButton(
                      onPressed: () => _review(item, 'rejected'),
                      child: Text(tr('Reject')),
                    ),
                    FilledButton(
                      onPressed: () => _review(item, 'published'),
                      child: Text(tr('Approve & publish')),
                    ),
                  ],
                ),
              ),
            if (item.canEdit && !admin)
              Align(alignment: Alignment.centerRight, child: Wrap(children: [
                TextButton.icon(onPressed: () => _compose(existing: item), icon: const Icon(Icons.edit_outlined), label: Text(tr('Edit'))),
                TextButton.icon(onPressed: () => _delete(item), icon: const Icon(Icons.delete_outline), label: Text(tr('Delete'))),
              ])),
            if (admin && item.status != 'pending')
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => _delete(item),
                  child: Text(tr('Delete')),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('CR Announcements')),
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
      ),
      floatingActionButton: canPost && !admin
          ? FloatingActionButton.extended(
              onPressed: _compose,
              icon: const Icon(Icons.add),
              label: Text(tr('New announcement')),
            )
          : null,
      body: _buildBody(),
    );
  }
}
