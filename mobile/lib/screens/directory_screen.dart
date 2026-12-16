import 'package:flutter/material.dart';
import '../services/directory_service.dart';
import '../services/app_localizations.dart';

class DirectoryScreen extends StatefulWidget {
  const DirectoryScreen({super.key});

  @override
  State<DirectoryScreen> createState() => _DirectoryScreenState();
}

class _DirectoryScreenState extends State<DirectoryScreen> {
  AppLocalizations get strings => AppLocalizations.of(context);

  final _search = TextEditingController();
  List<Department> _departments = [];
  List<Faculty> _faculty = [];
  String? _selectedDept;
  bool _loading = true;
  String? _error;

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
      if (_departments.isEmpty) {
        _departments = await DirectoryService.departments();
      }
      final fac = await DirectoryService.faculty(
        departmentId: _selectedDept,
        search: _search.text.trim(),
      );
      if (!mounted) return;
      setState(() => _faculty = fac);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showDetails(Faculty f) {
    showModalBottomSheet(
      context: context,
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(f.name,
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(f.designation, style: const TextStyle(fontSize: 16)),
            const SizedBox(height: 16),
            ListTile(
              leading: const Icon(Icons.apartment),
              title: Text(f.departmentName),
              contentPadding: EdgeInsets.zero,
            ),
            if (f.room != null && f.room!.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.meeting_room),
                title: Text(f.room!),
                contentPadding: EdgeInsets.zero,
              ),
            if (f.email != null && f.email!.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.email),
                title: Text(f.email!),
                contentPadding: EdgeInsets.zero,
              ),
            if (f.phone != null && f.phone!.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.phone),
                title: Text(f.phone!),
                contentPadding: EdgeInsets.zero,
              ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(strings.translate('Directory'))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _load(),
              decoration: InputDecoration(
                hintText: strings.translate('Search teacher by name'),
                prefixIcon: const Icon(Icons.search),
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    _search.clear();
                    _load();
                  },
                ),
              ),
            ),
          ),
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                  child: ChoiceChip(
                    label: Text(strings.translate('All')),
                    selected: _selectedDept == null,
                    onSelected: (_) {
                      _selectedDept = null;
                      _load();
                    },
                  ),
                ),
                ..._departments.map(
                  (d) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                    child: ChoiceChip(
                      label: Text(d.code),
                      selected: _selectedDept == d.id,
                      onSelected: (_) {
                        _selectedDept = d.id;
                        _load();
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.red)),
              const SizedBox(height: 12),
              ElevatedButton(onPressed: _load, child: Text(strings.retry)),
            ],
          ),
        ),
      );
    }
    if (_faculty.isEmpty) {
      return Center(child: Text(AppLocalizations.of(context).translate('No teachers found')));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: _faculty.length,
      itemBuilder: (_, i) {
        final f = _faculty[i];
        return Card(
          child: ListTile(
            leading: CircleAvatar(child: Text(f.name.isNotEmpty ? f.name[0] : '?')),
            title: Text(f.name),
            subtitle: Text('${f.designation}  •  ${f.departmentCode}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _showDetails(f),
          ),
        );
      },
    );
  }
}