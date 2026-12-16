import 'package:flutter/material.dart';
import '../services/directory_service.dart';
import '../services/app_localizations.dart';

class DirectoryScreen extends StatefulWidget {
  final String userRole;
  const DirectoryScreen({super.key, this.userRole = 'student'});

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

  bool get _isAdmin => widget.userRole == 'admin';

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
      if (_departments.isEmpty) {
        final departments = await DirectoryService.departments();
        final ict = departments.where((d) => d.code.toUpperCase() == 'ICT');
        _departments = departments;
        // Start with ICT; users can switch department if needed.
        _selectedDept ??= ict.isNotEmpty ? ict.first.id : null;
      }
      final faculty = await DirectoryService.faculty(
        departmentId: _selectedDept,
        search: _search.text.trim(),
      );
      if (!mounted) return;
      setState(() => _faculty = faculty);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _showFacultyForm({Faculty? faculty}) async {
    final name = TextEditingController(text: faculty?.name ?? '');
    final designation = TextEditingController(text: faculty?.designation ?? '');
    final email = TextEditingController(text: faculty?.email ?? '');
    final phone = TextEditingController(text: faculty?.phone ?? '');
    final room = TextEditingController(text: faculty?.room ?? '');
    String? departmentId = _selectedDept ??
        (_departments.isNotEmpty ? _departments.first.id : null);
    if (faculty != null) {
      for (final department in _departments) {
        if (department.name == faculty.departmentName) {
          departmentId = department.id;
          break;
        }
      }
    }

    final formKey = GlobalKey<FormState>();
    bool saving = false;
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: Text(faculty == null ? 'Add Faculty' : 'Edit Faculty'),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        controller: name,
                        decoration: const InputDecoration(labelText: 'Full name *'),
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'Name is required' : null,
                      ),
                      TextFormField(
                        controller: designation,
                        decoration: const InputDecoration(labelText: 'Designation *'),
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'Designation is required' : null,
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        value: departmentId,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Department *'),
                        items: _departments.map((d) => DropdownMenuItem(
                          value: d.id,
                          child: Text('${d.code} — ${d.name}', overflow: TextOverflow.ellipsis),
                        )).toList(),
                        onChanged: (v) => setDialogState(() => departmentId = v),
                        validator: (v) => v == null ? 'Select a department' : null,
                      ),
                      TextFormField(controller: email, decoration: const InputDecoration(labelText: 'Email (optional)'), keyboardType: TextInputType.emailAddress),
                      TextFormField(controller: phone, decoration: const InputDecoration(labelText: 'Phone (optional)'), keyboardType: TextInputType.phone),
                      TextFormField(controller: room, decoration: const InputDecoration(labelText: 'Room (optional)')),
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              TextButton(onPressed: saving ? null : () => Navigator.pop(dialogContext), child: const Text('Cancel')),
              FilledButton(
                onPressed: saving ? null : () async {
                  if (!formKey.currentState!.validate()) return;
                  setDialogState(() => saving = true);
                  try {
                    final data = {
                      'name': name.text.trim(),
                      'designation': designation.text.trim(),
                      'departmentId': departmentId!,
                      'email': email.text.trim().isEmpty ? null : email.text.trim(),
                      'phone': phone.text.trim().isEmpty ? null : phone.text.trim(),
                      'room': room.text.trim().isEmpty ? null : room.text.trim(),
                    };
                    if (faculty == null) {
                      await DirectoryService.createFaculty(
                        name: data['name'] as String,
                        designation: data['designation'] as String,
                        departmentId: data['departmentId'] as String,
                        email: data['email'] as String?,
                        phone: data['phone'] as String?,
                        room: data['room'] as String?,
                      );
                    } else {
                      await DirectoryService.updateFaculty(
                        id: faculty.id,
                        name: data['name'] as String,
                        designation: data['designation'] as String,
                        departmentId: data['departmentId'] as String,
                        email: data['email'] as String?,
                        phone: data['phone'] as String?,
                        room: data['room'] as String?,
                      );
                    }
                    if (!dialogContext.mounted) return;
                    Navigator.pop(dialogContext);
                    await _load();
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(faculty == null ? 'Faculty added.' : 'Faculty updated.')),
                      );
                    }
                  } catch (e) {
                    setDialogState(() => saving = false);
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                  }
                },
                child: saving
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Save'),
              ),
            ],
          ),
        ),
      );
    } finally {
      name.dispose();
      designation.dispose();
      email.dispose();
      phone.dispose();
      room.dispose();
    }
  }

  Future<void> _deleteFaculty(Faculty faculty) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete faculty?'),
        content: Text('Are you sure you want to delete ${faculty.name} from the directory?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton.tonal(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await DirectoryService.deleteFaculty(faculty.id);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Faculty deleted.')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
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
            Text(f.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(f.designation, style: const TextStyle(fontSize: 16)),
            const SizedBox(height: 16),
            ListTile(leading: const Icon(Icons.apartment), title: Text(f.departmentName), contentPadding: EdgeInsets.zero),
            if (f.room != null && f.room!.isNotEmpty)
              ListTile(leading: const Icon(Icons.meeting_room), title: Text(f.room!), contentPadding: EdgeInsets.zero),
            if (f.email != null && f.email!.isNotEmpty)
              ListTile(leading: const Icon(Icons.email), title: Text(f.email!), contentPadding: EdgeInsets.zero),
            if (f.phone != null && f.phone!.isNotEmpty)
              ListTile(leading: const Icon(Icons.phone), title: Text(f.phone!), contentPadding: EdgeInsets.zero),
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
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.translate('Directory')),
        actions: [
          if (_isAdmin)
            IconButton(
              tooltip: 'Add faculty',
              onPressed: _departments.isEmpty ? null : () => _showFacultyForm(),
              icon: const Icon(Icons.person_add_alt_1),
            ),
        ],
      ),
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
                  onPressed: () { _search.clear(); _load(); },
                ),
              ),
            ),
          ),
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: _departments.map((d) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                child: ChoiceChip(
                  label: Text(d.code),
                  selected: _selectedDept == d.id,
                  onSelected: (_) {
                    setState(() => _selectedDept = d.id);
                    _load();
                  },
                ),
              )).toList(),
            ),
          ),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.red)),
              const SizedBox(height: 12),
              ElevatedButton(onPressed: _load, child: Text(strings.retry)),
            ],
          ),
        ),
      );
    }
    if (_faculty.isEmpty) return Center(child: Text(strings.translate('No teachers found')));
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
            trailing: _isAdmin
                ? PopupMenuButton<String>(
                    onSelected: (value) {
                      if (value == 'edit') _showFacultyForm(faculty: f);
                      if (value == 'delete') _deleteFaculty(f);
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'edit', child: Text('Edit')),
                      PopupMenuItem(value: 'delete', child: Text('Delete')),
                    ],
                  )
                : const Icon(Icons.chevron_right),
            onTap: () => _showDetails(f),
          ),
        );
      },
    );
  }
}
