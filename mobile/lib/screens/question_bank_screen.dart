import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import '../services/api_client.dart';
import '../theme/app_colors.dart';

class QuestionBankScreen extends StatefulWidget {
  final String userRole;
  const QuestionBankScreen({super.key, required this.userRole});

  @override
  State<QuestionBankScreen> createState() => _QuestionBankScreenState();
}

class _QuestionBankScreenState extends State<QuestionBankScreen> {
  List<Map<String, dynamic>> _resources = [];
  List<Map<String, dynamic>> _courses = [];
  bool _loading = true;
  bool _uploading = false;
  String _query = '';
  String _type = '';
  String? _error;

  bool get _canReview => widget.userRole == 'admin' || widget.userRole == 'teacher';
  bool get _bn => Localizations.localeOf(context).languageCode == 'bn';

  static const _types = <String, String>{
    'previous_question': 'Previous questions',
    'lecture_note': 'Lecture notes',
    'slides': 'Slides',
    'lab_manual': 'Lab manuals',
    'assignment': 'Assignments',
    'reference': 'Reference materials',
  };

  String _label(String en, String bn) => _bn ? bn : en;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final results = await Future.wait([
        ApiClient.get('/api/resources'),
        ApiClient.get('/api/resources/courses'),
      ]);
      if (!mounted) return;
      setState(() {
        _resources = ((results[0]['resources'] as List?) ?? [])
            .whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        _courses = ((results[1]['courses'] as List?) ?? [])
            .whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = e.toString(); _loading = false; });
    }
  }

  Future<void> _upload() async {
    if (_courses.isEmpty) {
      _message(_label('No course is available for your account.', 'আপনার অ্যাকাউন্টে কোনো কোর্স পাওয়া যায়নি।'));
      return;
    }
    final title = TextEditingController();
    final year = TextEditingController(text: DateTime.now().year.toString());
    String courseId = _courses.first['id'].toString();
    String type = 'previous_question';
    bool permission = false;
    final form = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(_label('Upload study resource', 'স্টাডি রিসোর্স আপলোড')),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: title, decoration: InputDecoration(labelText: _label('Title', 'শিরোনাম'))),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: courseId,
                isExpanded: true,
                decoration: InputDecoration(labelText: _label('Course', 'কোর্স')),
                items: _courses.map((c) => DropdownMenuItem(
                  value: c['id'].toString(),
                  child: Text('${c['code']} · ${c['title']}', overflow: TextOverflow.ellipsis),
                )).toList(),
                onChanged: (v) { if (v != null) setDialogState(() => courseId = v); },
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: type,
                decoration: InputDecoration(labelText: _label('Resource type', 'রিসোর্সের ধরন')),
                items: _types.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
                onChanged: (v) { if (v != null) setDialogState(() => type = v); },
              ),
              const SizedBox(height: 10),
              TextField(controller: year, keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: _label('Exam / academic year (optional)', 'পরীক্ষা/শিক্ষাবর্ষ (ঐচ্ছিক)'))),
              const SizedBox(height: 10),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: permission,
                onChanged: (v) => setDialogState(() => permission = v ?? false),
                title: Text(_label('I have permission to share this material.', 'এই উপকরণ শেয়ার করার অনুমতি আমার আছে।'),
                  style: Theme.of(context).textTheme.bodySmall),
                controlAffinity: ListTileControlAffinity.leading,
              ),
              Text(_label('PDF, JPG or PNG · Maximum 10 MB · New uploads need approval.',
                  'PDF, JPG বা PNG · সর্বোচ্চ ১০ MB · আপলোডের পর অনুমোদন প্রয়োজন।'),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.gray)),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(_label('Cancel', 'বাতিল'))),
            FilledButton(
              onPressed: permission && title.text.trim().length >= 3
                ? () => Navigator.pop(dialogContext, {
                    'title': title.text.trim(), 'course_id': courseId, 'resource_type': type,
                    'academic_year': year.text.trim(), 'share_permission': 'true',
                  })
                : null,
              child: Text(_label('Choose file', 'ফাইল নির্বাচন')),
            ),
          ],
        ),
      ),
    );
    title.dispose();
    year.dispose();
    if (form == null || !mounted) return;

    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
      withData: true,
    );
    if (picked == null || picked.files.isEmpty) return;
    final file = picked.files.first;
    final Uint8List? bytes = file.bytes;
    if (bytes == null) {
      _message(_label('Could not read the selected file.', 'নির্বাচিত ফাইলটি পড়া যায়নি।'));
      return;
    }
    setState(() => _uploading = true);
    try {
      await ApiClient.postFile('/api/resources/upload',
        bytes: bytes, filename: file.name, fields: form);
      if (!mounted) return;
      _message(_label('Uploaded. It will appear after approval.', 'আপলোড হয়েছে। অনুমোদনের পর দেখা যাবে।'));
      await _load();
    } catch (e) {
      if (mounted) _message(e.toString());
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _download(Map<String, dynamic> item) async {
    try {
      final bytes = await ApiClient.getBytes('/api/resources/${item['id']}/file');
      final directory = await getApplicationDocumentsDirectory();
      final safeName = (item['original_filename'] ?? 'resource.pdf').toString().replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
      final file = File('${directory.path}/$safeName');
      await file.writeAsBytes(bytes, flush: true);
      await OpenFilex.open(file.path);
    } catch (e) {
      if (mounted) _message(e.toString());
    }
  }

  Future<void> _review(Map<String, dynamic> item, String status) async {
    try {
      await ApiClient.put('/api/resources/${item['id']}/review',
        body: {'status': status});
      await _load();
    } catch (e) {
      if (mounted) _message(e.toString());
    }
  }

  void _message(String value) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  List<Map<String, dynamic>> get _visible {
    final q = _query.trim().toLowerCase();
    return _resources.where((r) {
      final matchesType = _type.isEmpty || r['resource_type'] == _type;
      final text = '${r['title']} ${r['course_code']} ${r['course_title']}'.toLowerCase();
      return matchesType && (q.isEmpty || text.contains(q));
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(_label('Question Bank', 'প্রশ্নব্যাংক')),
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh), tooltip: _label('Refresh', 'রিফ্রেশ')),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _uploading ? null : _upload,
        icon: _uploading
          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
          : const Icon(Icons.upload_file),
        label: Text(_uploading ? _label('Uploading…', 'আপলোড হচ্ছে…') : _label('Upload', 'আপলোড')),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: _label('Search title or course', 'শিরোনাম বা কোর্স খুঁজুন'),
              border: const OutlineInputBorder(),
            ),
          ),
        ),
        SizedBox(
          height: 52,
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            scrollDirection: Axis.horizontal,
            children: [
              Padding(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                child: ChoiceChip(label: Text(_label('All', 'সব')), selected: _type.isEmpty, onSelected: (_) => setState(() => _type = ''))),
              ..._types.entries.map((e) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                child: ChoiceChip(label: Text(e.value), selected: _type == e.key, onSelected: (_) => setState(() => _type = e.key)),
              )),
            ],
          ),
        ),
        Expanded(
          child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
              ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(
                  mainAxisSize: MainAxisSize.min, children: [
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    OutlinedButton(onPressed: _load, child: Text(_label('Try again', 'আবার চেষ্টা করুন'))),
                  ])))
              : _visible.isEmpty
                ? Center(child: Text(_label('No resources found yet.', 'এখনো কোনো রিসোর্স পাওয়া যায়নি।')))
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
                      itemCount: _visible.length,
                      itemBuilder: (context, index) {
                        final item = _visible[index];
                        final pending = item['status'] == 'pending';
                        final statusText = pending ? _label('Pending review', 'অনুমোদনের অপেক্ষায়') : item['status'] == 'rejected' ? _label('Rejected', 'বাতিল') : _label('Approved', 'অনুমোদিত');
                        return Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Row(children: [
                                const Icon(Icons.picture_as_pdf_outlined, color: AppColors.primary),
                                const SizedBox(width: 8),
                                Expanded(child: Text(item['title']?.toString() ?? '',
                                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
                                if (pending) Chip(label: Text(statusText)),
                              ]),
                              const SizedBox(height: 6),
                              Text('${item['course_code'] ?? ''} · ${item['course_title'] ?? ''}'),
                              Text('${_types[item['resource_type']] ?? item['resource_type']} · ${item['academic_year'] ?? ''}',
                                style: theme.textTheme.bodySmall?.copyWith(color: AppColors.gray)),
                              const SizedBox(height: 10),
                              Row(children: [
                                if (item['status'] == 'approved' || item['uploaded_by'] == null)
                                  OutlinedButton.icon(onPressed: () => _download(item), icon: const Icon(Icons.download), label: Text(_label('Open / Download', 'খুলুন / ডাউনলোড'))),
                                if (_canReview && pending) ...[
                                  const Spacer(),
                                  IconButton(onPressed: () => _review(item, 'rejected'), icon: const Icon(Icons.close, color: Colors.red), tooltip: _label('Reject', 'বাতিল')),
                                  IconButton(onPressed: () => _review(item, 'approved'), icon: const Icon(Icons.check_circle, color: Colors.green), tooltip: _label('Approve', 'অনুমোদন')),
                                ],
                              ]),
                            ]),
                          ),
                        );
                      },
                    ),
                  ),
        ),
      ]),
    );
  }
}
