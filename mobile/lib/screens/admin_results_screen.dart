import 'package:flutter/material.dart';
import '../services/admin_results_service.dart';
import '../theme/app_colors.dart';

const _filters = <String, String>{
  'all': 'All', 'draft': 'Draft', 'submitted': 'Submitted',
  'published': 'Published', 'correction': 'Correction',
};

Color _statusColor(String status, BuildContext context) {
  if (status == 'published') return Colors.green;
  if (status == 'submitted') return AppColors.primary;
  if (status == 'correction') return Theme.of(context).colorScheme.error;
  return AppColors.gray;
}

class AdminResultsScreen extends StatefulWidget {
  const AdminResultsScreen({super.key});
  @override
  State<AdminResultsScreen> createState() => _AdminResultsScreenState();
}

class _AdminResultsScreenState extends State<AdminResultsScreen> {
  String _filter = 'all';
  bool _loading = true;
  String? _error;
  List<AdminResultSheet> _sheets = [];

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final rows = await AdminResultsService.load(status: _filter == 'all' ? null : _filter);
      if (mounted) setState(() => _sheets = rows);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _preview(AdminResultSheet sheet) async {
    try {
      final data = await AdminResultsService.preview(sheet.id);
      if (!mounted) return;
      await Navigator.push(context, MaterialPageRoute(
        builder: (_) => _ResultPreviewPage(sheet: sheet, data: data, onPublished: _load)));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _correction(AdminResultSheet sheet) async {
    final reason = TextEditingController();
    String component = 'both';
    final approved = await showDialog<bool>(context: context, builder: (dialogContext) =>
      StatefulBuilder(builder: (context, setDialogState) => AlertDialog(
        title: const Text('Authorize correction'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('কোন অংশের marks আবার edit করার অনুমতি দেবেন?'),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            value: component,
            items: const [
              DropdownMenuItem(value: 'teacher', child: Text('Course Teacher')),
              DropdownMenuItem(value: 'examiner', child: Text('Examiner')),
              DropdownMenuItem(value: 'both', child: Text('Both')),
            ],
            onChanged: (v) { if (v != null) setDialogState(() => component = v); }),
          const SizedBox(height: 12),
          TextField(controller: reason, minLines: 3, maxLines: 4,
            decoration: const InputDecoration(labelText: 'Reason (minimum 10 characters)', border: OutlineInputBorder())),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          FilledButton(onPressed: () {
            if (reason.text.trim().length < 10) {
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Reason কমপক্ষে ১০ অক্ষরের হতে হবে।')));
              return;
            }
            Navigator.pop(dialogContext, true);
          }, child: const Text('Authorize')),
        ],
      )));
    if (approved == true) {
      try {
        await AdminResultsService.correction(sheet.id, component: component, reason: reason.text.trim());
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Correction authorized.')));
        await _load();
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
    reason.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Results Management'),
        actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh), tooltip: 'Refresh')]),
      body: Column(children: [
        SizedBox(
          height: 58,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            children: _filters.entries.map((entry) {
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(entry.value),
                  selected: _filter == entry.key,
                  onSelected: (_) {
                    setState(() => _filter = entry.key);
                    _load();
                  },
                ),
              );
            }).toList(),
          ),
        ),
        Expanded(child: RefreshIndicator(onRefresh: _load, child:
          _loading ? ListView(children: const [SizedBox(height: 220), Center(child: CircularProgressIndicator())]) :
          _error != null ? ListView(padding: const EdgeInsets.all(24), children: [
            const SizedBox(height: 70), Icon(Icons.cloud_off_outlined, size: 48, color: theme.colorScheme.error),
            const SizedBox(height: 12), Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 12), Center(child: FilledButton(onPressed: _load, child: const Text('Try again'))),
          ]) :
          _sheets.isEmpty ? ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(28), children: [
            const SizedBox(height: 75), Icon(Icons.inbox_outlined, size: 52, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(height: 12), const Text('No result sheets found', textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
            const SizedBox(height: 5), Text('এই filter-এ কোনো result sheet পাওয়া যায়নি।',
              textAlign: TextAlign.center, style: TextStyle(color: AppColors.gray)),
          ]) :
          ListView.separated(physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 24), itemCount: _sheets.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final s = _sheets[index];
              final color = _statusColor(s.status, context);
              return Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(
                crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(s.code, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                      Text(s.title, style: theme.textTheme.bodyMedium),
                    ])),
                    Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(color: color.withOpacity(.14), borderRadius: BorderRadius.circular(20)),
                      child: Text(_filters[s.status] ?? s.status,
                        style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12))),
                  ]),
                  const SizedBox(height: 12),
                  Wrap(spacing: 7, runSpacing: 7, children: [
                    _Pill('Batch: ' + s.batch), _Pill('Semester: ' + s.semesterNo.toString()),
                    _Pill('Teacher: ' + s.teacherStatus), _Pill('Examiner: ' + s.examinerStatus),
                  ]),
                  const SizedBox(height: 10),
                  Row(children: [
                    if (s.readyToPreview)
                      Expanded(child: OutlinedButton.icon(onPressed: () => _preview(s),
                        icon: const Icon(Icons.preview_outlined), label: const Text('Preview')))
                    else
                      Expanded(child: Text('দুই পক্ষের submission সম্পূর্ণ হয়নি',
                        style: theme.textTheme.bodySmall?.copyWith(color: AppColors.gray))),
                    if (s.status == 'submitted' || s.status == 'published') ...[
                      const SizedBox(width: 8),
                      Expanded(child: TextButton.icon(onPressed: () => _correction(s),
                        icon: const Icon(Icons.edit_note), label: const Text('Correction'))),
                    ],
                  ]),
                ])));
            },
          ),
        )),
      ]),
    );
  }
}

class _Pill extends StatelessWidget {
  final String text;
  const _Pill(this.text);
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(8)),
    child: Text(text, style: Theme.of(context).textTheme.labelSmall));
}

class _ResultPreviewPage extends StatefulWidget {
  final AdminResultSheet sheet;
  final Map<String, dynamic> data;
  final Future<void> Function() onPublished;
  const _ResultPreviewPage({required this.sheet, required this.data, required this.onPublished});
  @override
  State<_ResultPreviewPage> createState() => _ResultPreviewPageState();
}

class _ResultPreviewPageState extends State<_ResultPreviewPage> {
  bool _publishing = false;

  Future<void> _publish() async {
    final yes = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('Publish result?'),
      content: const Text('প্রকাশের পর শিক্ষার্থীরা published result দেখতে পারবে। আপনি কি নিশ্চিত?'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Publish')),
      ]));
    if (yes != true) return;
    setState(() => _publishing = true);
    try {
      await AdminResultsService.publish(widget.sheet.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Result published successfully.')));
      await widget.onPublished();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final results = (widget.data['results'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final issues = (widget.data['issues'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final canPublish = widget.sheet.canPublish && issues.isEmpty && results.isNotEmpty;
    return Scaffold(appBar: AppBar(title: const Text('Result Preview')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.sheet.code + ' • ' + widget.sheet.title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 5),
          Text('Batch: ' + widget.sheet.batch + ' | Semester: ' + widget.sheet.semesterNo.toString()),
          const SizedBox(height: 5), Text(results.length.toString() + ' student result(s) ready for review'),
        ]))),
        if (issues.isNotEmpty) Card(color: Theme.of(context).colorScheme.errorContainer,
          child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Incomplete data: ' + issues.length.toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            for (final issue in issues.take(20))
              Padding(padding: const EdgeInsets.only(bottom: 4),
                child: Text((issue['login_id'] ?? 'Sheet').toString() + ': ' + (issue['problem'] ?? 'Issue').toString())),
            if (issues.length > 20) Text('আরও ' + (issues.length - 20).toString() + 'টি issue রয়েছে।'),
          ]))),
        const SizedBox(height: 8),
        for (final row in results) Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(row['name'].toString() + ' • ' + row['login_id'].toString(),
              style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(spacing: 12, runSpacing: 7, children: row['components'] is Map
              ? _sessionalMetrics(Map<String, dynamic>.from(row['components'] as Map), row)
              : _theoryMetrics(row)),
          ]))),
        const SizedBox(height: 12),
        if (widget.sheet.canPublish) FilledButton.icon(
          onPressed: (!canPublish || _publishing) ? null : _publish,
          icon: _publishing ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.publish),
          label: Text(_publishing ? 'Publishing...' : 'Publish results')),
        if (issues.isNotEmpty) const Padding(padding: EdgeInsets.only(top: 8),
          child: Text('সব issue সমাধান না হওয়া পর্যন্ত result publish করা যাবে না।', textAlign: TextAlign.center)),
      ]));
  }

  List<Widget> _theoryMetrics(Map<String, dynamic> row) => [
    _Metric('CT best 3', '${row['ct_best3']}/60'),
    _Metric('Attendance', '${row['attendance_marks']}/30'),
    _Metric('Part A', '${row['part_a']}/105'),
    _Metric('Part B', '${row['part_b']}/105'),
    _Metric('Total', '${row['total_300']}/300'),
    _Metric('Score', '${row['score_100']}/100'),
    _Metric('Grade', '${row['grade']} (${row['grade_point']})'),
  ];

  List<Widget> _sessionalMetrics(Map<String, dynamic> components, Map<String, dynamic> row) {
    const labels = {
      'assignment': 'Assignment', 'lab_report': 'Lab report', 'lab_test': 'Lab test',
      'presentation': 'Presentation', 'attendance': 'Attendance', 'lab_quiz': 'Lab quiz',
      'lab_final': 'Lab final', 'viva': 'Viva',
    };
    const maxMarks = {
      'assignment': 30, 'lab_report': 30, 'lab_test': 30, 'presentation': 30,
      'attendance': 30, 'lab_quiz': 30, 'lab_final': 120, 'viva': 30,
    };
    return [
      for (final entry in labels.entries)
        _Metric(entry.value, '${components[entry.key] ?? 0}/${maxMarks[entry.key]}'),
      _Metric('Total', '${row['total_300']}/300'),
      _Metric('Score', '${row['score_100']}/100'),
      _Metric('Grade', '${row['grade']} (${row['grade_point']})'),
    ];
  }
}

class _Metric extends StatelessWidget {
  final String label, value;
  const _Metric(this.label, this.value);
  @override
  Widget build(BuildContext context) => SizedBox(width: 105, child: Column(
    crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: AppColors.gray)),
      Text(value, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
    ]));
}
