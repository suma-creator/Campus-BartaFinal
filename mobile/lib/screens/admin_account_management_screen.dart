import 'package:flutter/material.dart';

import '../services/api_client.dart';

class AdminAccountManagementScreen extends StatefulWidget {
  const AdminAccountManagementScreen({super.key});

  @override
  State<AdminAccountManagementScreen> createState() =>
      _AdminAccountManagementScreenState();
}

class _AdminAccountManagementScreenState
    extends State<AdminAccountManagementScreen> {
  String _role = 'student';
  bool _showDeleted = false;
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _users = [];

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  Future<void> _loadUsers() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await ApiClient.get(
        '/admin/users?role=$_role${_showDeleted ? '&include_deleted=true' : ''}',
      );
      if (data is! Map || data['users'] is! List) {
        throw ApiException('Invalid users response.');
      }
      if (!mounted) return;
      setState(() {
        _users = (data['users'] as List)
            .map((item) => Map<String, dynamic>.from(item as Map))
            .toList();
      });
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _permanentlyDelete(Map<String, dynamic> user) async {
    final name = user['name']?.toString() ?? 'this account';
    final confirmation = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Permanently delete login account?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Delete the login account for $name permanently? The official name, Student/Teacher ID and academic history (results, marks, GPA/CGPA, attendance and assignments) will remain. Email, contact/profile details and the old login identity will be deleted. The old account cannot be restored.',
              ),
              const SizedBox(height: 12),
              const Text('Type DELETE to confirm.'),
              const SizedBox(height: 8),
              TextField(
                controller: confirmation,
                autofocus: true,
                onChanged: (_) => setDialogState(() {}),
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  hintText: 'DELETE',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: confirmation.text.trim() == 'DELETE'
                  ? () => Navigator.pop(dialogContext, true)
                  : null,
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
              ),
              child: const Text('Permanently delete'),
            ),
          ],
        ),
      ),
    );
    confirmation.dispose();
    if (confirmed != true) return;

    try {
      await ApiClient.post(
        '/admin/users/${user['id']}/permanent-delete',
        body: const {},
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Login deleted permanently. Academic records preserved.'),
        ),
      );
      await _loadUsers();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString())),
        );
        await _loadUsers();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Student & Teacher Accounts')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'student', label: Text('Students')),
                ButtonSegment(value: 'teacher', label: Text('Teachers')),
              ],
              selected: {_role},
              onSelectionChanged: (value) {
                setState(() => _role = value.first);
                _loadUsers();
              },
            ),
          ),
          SwitchListTile(
            title: const Text('Show deleted accounts'),
            value: _showDeleted,
            onChanged: (value) {
              setState(() => _showDeleted = value);
              _loadUsers();
            },
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Card(
                color: Theme.of(context).colorScheme.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.onErrorContainer)),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: _loading ? null : _loadUsers,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Retry'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? const SizedBox.shrink()
                    : _users.isEmpty
                        ? const Center(child: Text('No accounts found.'))
                        : RefreshIndicator(
                        onRefresh: _loadUsers,
                        child: ListView.separated(
                          padding: const EdgeInsets.all(12),
                          itemCount: _users.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final user = _users[index];
                            final deleted = user['deleted_at'] != null;
                            final permanentlyDeleted = user['permanently_deleted'] == true;
                            final subtitle = [
                              user['login_id']?.toString() ?? '',
                              user['email']?.toString() ?? '',
                              if (user['batch'] != null) user['batch'].toString(),
                              deleted
                                  ? (permanentlyDeleted ? 'Login permanently deleted · academic record retained' : 'Deletion pending · retry required')
                                  : user['status']?.toString() ?? '',
                            ].where((value) => value.isNotEmpty).join(' • ');
                            return Card(
                              child: ListTile(
                                leading: CircleAvatar(
                                  child: Icon(_role == 'student' ? Icons.school_outlined : Icons.person_outline),
                                ),
                                title: Text(user['name']?.toString() ?? 'Unnamed account'),
                                subtitle: Text(subtitle),
                                trailing: permanentlyDeleted
                                    ? const Icon(Icons.lock_outline, color: Colors.grey)
                                    : IconButton(
                                        tooltip: deleted ? 'Retry permanent deletion' : 'Permanently delete login',
                                        icon: Icon(
                                          deleted ? Icons.refresh : Icons.delete_forever_outlined,
                                          color: Theme.of(context).colorScheme.error,
                                        ),
                                        onPressed: () => _permanentlyDelete(user),
                                      ),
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
