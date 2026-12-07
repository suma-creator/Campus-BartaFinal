
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/api_client.dart';
import '../services/app_localizations.dart';
import '../theme/app_colors.dart';
import 'admin_account_management_screen.dart';

class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  final _formKey = GlobalKey<FormState>();
  final _loginId = TextEditingController();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _batch = TextEditingController();
  final _semester = TextEditingController(text: '5');
  final _designation = TextEditingController();

  bool _isStudent = true;
  bool _loading = true;
  bool _saving = false;

  String? _error;
  String? _success;

  Map<String, String>? _createdCredentials;

  List<Map<String, dynamic>> _departments = [];
  List<Map<String, dynamic>> _courses = [];
  String? _departmentId;

  final Set<String> _selectedCourses = {};

  List<Map<String, dynamic>> _students = [];
  final Set<String> _selectedStudents = {};
  bool _loadingStudents = false;

  @override
  void initState() {
    super.initState();
    _loadDepartments();
  }

  Future<void> _loadDepartments() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final data = await ApiClient.get('/admin/departments');

      if (data is! Map || data['departments'] is! List) {
        throw ApiException('Invalid departments response.');
      }

      final items = (data['departments'] as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();

      if (!mounted) return;

      setState(() {
        _departments = items;
        _departmentId =
            items.isEmpty ? null : items.first['id'].toString();
      });

      if (_departmentId != null) {
        await _loadCourses(_departmentId!);
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadCourses(String departmentId) async {
    try {
      final data = await ApiClient.get(
        '/admin/courses?department_id=$departmentId',
      );

      if (data is! Map || data['courses'] is! List) {
        throw ApiException('Invalid courses response.');
      }

      final items = (data['courses'] as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();

      if (!mounted) return;

      setState(() {
        _courses = items;
        _selectedCourses.removeWhere(
          (id) => !items.any(
            (course) => course['id'].toString() == id,
          ),
        );
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Future<void> _loadStudents() async {
    setState(() {
      _loadingStudents = true;
      _error = null;
      _students = [];
      _selectedStudents.clear();
    });

    try {
      final batch = Uri.encodeQueryComponent(_batch.text.trim());

      final data = await ApiClient.get(
        '/admin/users/students?batch=$batch',
      );

      if (data is! Map || data['students'] is! List) {
        throw ApiException('Invalid student roster response.');
      }

      if (!mounted) return;

      setState(() {
        _students = (data['students'] as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loadingStudents = false);
    }
  }

  Future<void> _enrollSelectedStudents() async {
    if (_selectedStudents.isEmpty || _selectedCourses.isEmpty) {
      setState(() {
        _error =
            'এক বা একাধিক Student এবং অন্তত একটি course select করুন।';
      });
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
      _success = null;
    });

    var completed = 0;

    try {
      for (final studentId in _selectedStudents) {
        await ApiClient.post(
          '/admin/users/$studentId/enrollments',
          body: {
            'course_ids': _selectedCourses.toList(),
          },
        );

        completed++;
      }

      if (!mounted) return;

      setState(() {
        _success =
            '$completed জন Student-কে selected course-গুলোতে enroll করা হয়েছে।';
        _selectedStudents.clear();
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error =
              '$completed জনের enrollment হয়েছে; পরের request-এ সমস্যা: $e';
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _createAccount() async {
    if (!_formKey.currentState!.validate()) return;

    if (_departmentId == null) {
      setState(() {
        _error = 'আগে একটি Department তৈরি করতে হবে।';
      });
      return;
    }

    if (_isStudent && _selectedCourses.isEmpty) {
      setState(() {
        _error = 'Student-এর অন্তত একটি course select করুন।';
      });
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
      _success = null;
      _createdCredentials = null;
    });

    try {
      final body = <String, dynamic>{
        'login_id': _loginId.text.trim(),
        'name': _name.text.trim(),
        'email': _email.text.trim(),
        'department_id': _departmentId,
      };

      if (_isStudent) {
        body['batch'] = _batch.text.trim();
        body['current_semester'] =
            int.parse(_semester.text.trim());
      } else {
        body['designation'] = _designation.text.trim();
      }

      final endpoint = _isStudent
          ? '/admin/users/students'
          : '/admin/users/teachers';

      final data = await ApiClient.post(
        endpoint,
        body: body,
      );

      final user = data is Map && data['user'] is Map
          ? Map<String, dynamic>.from(data['user'] as Map)
          : <String, dynamic>{};

      final loginId = user['login_id']?.toString() ??
          _loginId.text.trim();

      final temporaryPassword = user['temporary_password']?.toString();
      if (user['status']?.toString() != 'active' ||
          user['must_change_password'] != true ||
          temporaryPassword == null || temporaryPassword.isEmpty) {
        throw ApiException(
          'Account was created but temporary login credentials were not returned. '
          'Do not create the account again; contact the administrator.',
        );
      }

      if (!mounted) return;
      setState(() {
        _createdCredentials = {
          'login_id': loginId,
          'name': user['name']?.toString() ?? _name.text.trim(),
          'email': user['email']?.toString() ?? _email.text.trim(),
          'role': _isStudent ? 'Student' : 'Teacher',
          'temporary_password': temporaryPassword,
        };
      });

      var enrollmentMessage = '';

      if (_isStudent) {
        try {
          await ApiClient.post(
            '/admin/users/${user['id']}/enrollments',
            body: {
              'course_ids': _selectedCourses.toList(),
            },
          );

          enrollmentMessage =
              '\nSelected course-গুলোতে enrollment সম্পন্ন হয়েছে।';
        } catch (enrollmentError) {
          enrollmentMessage =
              '\nAccount তৈরি হয়েছে, কিন্তু course enrollment হয়নি: $enrollmentError';
        }
      }

      if (!mounted) return;

      setState(() {
        _success =
            '${_isStudent ? 'Student' : 'Teacher'} account সফলভাবে তৈরি হয়েছে.'
            '$enrollmentMessage';
      });

      _loginId.clear();
      _name.clear();
      _email.clear();
      _designation.clear();

      if (_isStudent) {
        _selectedCourses.clear();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString());
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _accountMessage(Map<String, String> credentials) {
    return 'আসসালামু আলাইকুম,\n\n'
        'আপনার Campus Barta account তৈরি করা হয়েছে।\n\n'
        'Name: ${credentials['name']}\n'
        'Role: ${credentials['role']}\n\n'
        'Login ID: ${credentials['login_id']}\n'
        'Temporary Password: ${credentials['temporary_password']}\n\n'
        'প্রথমবার Login করার পর অবশ্যই আপনার password পরিবর্তন করবেন।\n\n'
        'ধন্যবাদ।\n'
        'Campus Barta';
  }

  Future<void> _openEmail() async {
    final credentials = _createdCredentials;
    if (credentials == null) return;

    final recipient = credentials['email']?.trim() ?? '';
    final atIndex = recipient.indexOf('@');
    final dotIndex = recipient.lastIndexOf('.');
    if (atIndex <= 0 || dotIndex <= atIndex + 1 || dotIndex == recipient.length - 1 || recipient.contains(' ')) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('সঠিক Email address পাওয়া যায়নি।')),
        );
      }
      return;
    }

    // queryParameters safely encodes Bangla text, spaces and line breaks once.
    final uri = Uri(
      scheme: 'mailto',
      path: recipient,
      queryParameters: {
        'subject': 'Campus Barta Account Details',
        'body': _accountMessage(credentials),
      },
    );

    try {
      final opened = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Email app খুলতে পারেনি। Copy message দিয়ে manually পাঠান।'),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Email app চালু করা যায়নি। Copy message দিয়ে manually পাঠান।'),
          ),
        );
      }
    }
  }

  Future<void> _openWhatsApp() async {
    final credentials = _createdCredentials;
    if (credentials == null) return;
    final message = _accountMessage(credentials);
    final uri = Uri.parse(
      'https://wa.me/?text=${Uri.encodeComponent(message)}',
    );
    final opened = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('WhatsApp খুলতে পারেনি। Message copy করে পাঠান।')),
      );
    }
  }

  Widget _credentialsCard(ThemeData theme) {
    final credentials = _createdCredentials;
    if (credentials == null) return const SizedBox.shrink();
    return Card(
      color: AppColors.primary.withOpacity(.10),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const Icon(Icons.check_circle_outline, color: Colors.green),
              const SizedBox(width: 8),
              Expanded(child: Text('Account created successfully',
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
            ]),
            const SizedBox(height: 12),
            Text('Name: ${credentials['name']}'),
            Text('Role: ${credentials['role']}'),
            const SizedBox(height: 8),
            const Text('Login ID', style: TextStyle(fontWeight: FontWeight.w700)),
            SelectableText(credentials['login_id']!),
            const SizedBox(height: 8),
            const Text('Temporary Password', style: TextStyle(fontWeight: FontWeight.w700)),
            SelectableText(credentials['temporary_password']!),
            const SizedBox(height: 10),
            const Text(
              'প্রথমবার Login করার পর Student/Teacher-কে অবশ্যই password পরিবর্তন করতে হবে।',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _openEmail,
                icon: const Icon(Icons.email_outlined),
                label: const Text('Send account details via Email'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _openWhatsApp,
                icon: const Icon(Icons.chat),
                label: const Text('Send account details via WhatsApp'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () async {
                  await Clipboard.setData(
                    ClipboardData(text: _accountMessage(credentials)),
                  );
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Account message copied')),
                    );
                  }
                },
                icon: const Icon(Icons.copy),
                label: const Text('Copy message'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _loginId.dispose();
    _name.dispose();
    _email.dispose();
    _batch.dispose();
    _semester.dispose();
    _designation.dispose();
    super.dispose();
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    bool readOnly = false,
    TextInputType? keyboard,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        controller: controller,
        readOnly: readOnly,
        keyboardType: keyboard,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        validator: validator ??
            (value) => value == null || value.trim().isEmpty
                ? '$label is required'
                : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          strings.translate('Manage User Accounts'),
        ),
        actions: [
          IconButton(
            tooltip: 'Manage existing accounts',
            icon: const Icon(Icons.manage_accounts_outlined),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const AdminAccountManagementScreen(),
            )),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          strings.translate('Create account'),
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'শুধু Admin account তৈরি করতে পারবেন। Create করার পর Login ID ও temporary password Email বা WhatsApp-এ manually পাঠাতে পারবেন।',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppColors.gray,
                          ),
                        ),
                        const SizedBox(height: 16),
                        SegmentedButton<bool>(
                          segments: [
                            ButtonSegment(
                              value: true,
                              label: Text(
                                strings.translate('Student'),
                              ),
                              icon: const Icon(Icons.school_outlined),
                            ),
                            ButtonSegment(
                              value: false,
                              label: Text(
                                strings.translate('Teacher'),
                              ),
                              icon: const Icon(Icons.person_outline),
                            ),
                          ],
                          selected: {_isStudent},
                          onSelectionChanged: (value) {
                            setState(() {
                              _isStudent = value.first;
                              _error = null;
                              _success = null;
                            });
                          },
                        ),
                        const SizedBox(height: 16),
                        Form(
                          key: _formKey,
                          child: Column(
                            children: [
                              _field(
                                _loginId,
                                _isStudent ? 'Student ID' : 'Teacher ID',
                              ),
                              _field(_name, 'Full name'),
                              _field(
                                _email,
                                'University email',
                                keyboard: TextInputType.emailAddress,
                                validator: (v) =>
                                    v == null ||
                                            !RegExp(
                                              r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                                            ).hasMatch(v.trim())
                                        ? 'Valid email required'
                                        : null,
                              ),
                              DropdownButtonFormField<String>(
                                value: _departmentId,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Department',
                                  border: OutlineInputBorder(),
                                ),
                                items: _departments.map((d) {
                                  return DropdownMenuItem(
                                    value: d['id'].toString(),
                                    child: Text(
                                      '${d['code']} — ${d['name']}',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  );
                                }).toList(),
                                onChanged: (value) {
                                  if (value == null) return;

                                  setState(() {
                                    _departmentId = value;
                                    _courses = [];
                                    _selectedCourses.clear();
                                  });

                                  _loadCourses(value);
                                },
                              ),
                              const SizedBox(height: 14),
                              if (_isStudent) ...[
                                _field(
                                  _batch,
                                  'Batch / Session',
                                ),
                                _field(
                                  _semester,
                                  'Current semester (1–8)',
                                  keyboard: TextInputType.number,
                                  validator: (v) {
                                    final n = int.tryParse(v ?? '');
                                    return n == null || n < 1 || n > 8
                                        ? 'Enter semester from 1 to 8'
                                        : null;
                                  },
                                ),
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    strings.translate('Enroll in courses'),
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                if (_courses.isEmpty)
                                  const Align(
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      'এই Department-এ কোনো course পাওয়া যায়নি।',
                                    ),
                                  )
                                else
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 4,
                                    children: _courses.map((course) {
                                      final id = course['id'].toString();
                                      final selected =
                                          _selectedCourses.contains(id);

                                      return FilterChip(
                                        label: Text(
                                          '${course['code']} · Sem ${course['semester_no']}',
                                        ),
                                        selected: selected,
                                        onSelected: (value) {
                                          setState(() {
                                            if (value) {
                                              _selectedCourses.add(id);
                                            } else {
                                              _selectedCourses.remove(id);
                                            }
                                          });
                                        },
                                      );
                                    }).toList(),
                                  ),
                              ] else
                                _field(_designation, 'Designation'),
                            ],
                          ),
                        ),
                        if (_isStudent) ...[
                          const Divider(height: 32),
                          Text(
                            strings.translate('Enroll existing students'),
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'যাদের account আগে থেকেই তৈরি আছে, তাদের batch অনুযায়ী course-এ enroll করুন।',
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: _loadingStudents || _saving
                                ? null
                                : _loadStudents,
                            icon: _loadingStudents
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.people_outline),
                            label: Text(
                              _loadingStudents
                                  ? 'Loading students...'
                                  : 'Load students in ${_batch.text.trim()}',
                            ),
                          ),
                          if (_students.isNotEmpty) ...[
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                '${_selectedStudents.length} of ${_students.length} selected',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: AppColors.gray,
                                ),
                              ),
                            ),
                            ..._students.map((student) {
                              final id = student['id'].toString();

                              return CheckboxListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                value: _selectedStudents.contains(id),
                                title: Text(
                                  student['name']?.toString() ?? '',
                                ),
                                subtitle: Text(
                                  student['login_id']?.toString() ?? '',
                                ),
                                onChanged: (checked) {
                                  setState(() {
                                    if (checked == true) {
                                      _selectedStudents.add(id);
                                    } else {
                                      _selectedStudents.remove(id);
                                    }
                                  });
                                },
                              );
                            }),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed:
                                    _saving ? null : _enrollSelectedStudents,
                                icon: const Icon(Icons.playlist_add_check),
                                label: Text(
                                  strings.translate(
                                    'Enroll selected students in selected courses',
                                  ),
                                ),
                              ),
                            ),
                          ] else if (!_loadingStudents)
                            const Text(
                              'এই batch-এ কোনো active Student account পাওয়া যায়নি।',
                            ),
                        ],
                        if (_error != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            _error!,
                            style: TextStyle(
                              color: theme.colorScheme.error,
                            ),
                          ),
                        ],
                        if (_success != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            _success!,
                            style: const TextStyle(
                              color: Colors.green,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: FilledButton.icon(
                            onPressed: _saving ? null : _createAccount,
                            icon: _saving
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.person_add_alt_1),
                            label: Text(
                              _saving
                                  ? 'Creating...'
                                  : 'Create ${_isStudent ? 'Student' : 'Teacher'} Account',
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        _credentialsCard(theme),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
).hasMatch(recipient)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('সঠিক Email address পাওয়া যায়নি।')),
        );
      }
      return;
    }

    // Use queryParameters so spaces, Bangla text, line breaks and symbols
    // are encoded exactly once by Uri (manual encoding can double-encode %).
    final uri = Uri(
      scheme: 'mailto',
      path: recipient,
      queryParameters: {
        'subject': 'Campus Barta Account Details',
        'body': _accountMessage(credentials),
      },
    );

    try {
      final opened = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Email app খুলতে পারেনি। Copy message দিয়ে manually পাঠান।'),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Email app চালু করা যায়নি। Copy message দিয়ে manually পাঠান।'),
          ),
        );
      }
    }
  }

  Future<void> _openWhatsApp() async {
    final credentials = _createdCredentials;
    if (credentials == null) return;
    final message = _accountMessage(credentials);
    final uri = Uri.parse(
      'https://wa.me/?text=${Uri.encodeComponent(message)}',
    );
    final opened = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('WhatsApp খুলতে পারেনি। Message copy করে পাঠান।')),
      );
    }
  }

  Widget _credentialsCard(ThemeData theme) {
    final credentials = _createdCredentials;
    if (credentials == null) return const SizedBox.shrink();
    return Card(
      color: AppColors.primary.withOpacity(.10),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const Icon(Icons.check_circle_outline, color: Colors.green),
              const SizedBox(width: 8),
              Expanded(child: Text('Account created successfully',
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
            ]),
            const SizedBox(height: 12),
            Text('Name: ${credentials['name']}'),
            Text('Role: ${credentials['role']}'),
            const SizedBox(height: 8),
            const Text('Login ID', style: TextStyle(fontWeight: FontWeight.w700)),
            SelectableText(credentials['login_id']!),
            const SizedBox(height: 8),
            const Text('Temporary Password', style: TextStyle(fontWeight: FontWeight.w700)),
            SelectableText(credentials['temporary_password']!),
            const SizedBox(height: 10),
            const Text(
              'প্রথমবার Login করার পর Student/Teacher-কে অবশ্যই password পরিবর্তন করতে হবে।',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _openEmail,
                icon: const Icon(Icons.email_outlined),
                label: const Text('Send account details via Email'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _openWhatsApp,
                icon: const Icon(Icons.chat),
                label: const Text('Send account details via WhatsApp'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () async {
                  await Clipboard.setData(
                    ClipboardData(text: _accountMessage(credentials)),
                  );
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Account message copied')),
                    );
                  }
                },
                icon: const Icon(Icons.copy),
                label: const Text('Copy message'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _loginId.dispose();
    _name.dispose();
    _email.dispose();
    _batch.dispose();
    _semester.dispose();
    _designation.dispose();
    super.dispose();
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    bool readOnly = false,
    TextInputType? keyboard,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        controller: controller,
        readOnly: readOnly,
        keyboardType: keyboard,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        validator: validator ??
            (value) => value == null || value.trim().isEmpty
                ? '$label is required'
                : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          strings.translate('Manage User Accounts'),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          strings.translate('Create account'),
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'শুধু Admin account তৈরি করতে পারবেন। Create করার পর Login ID ও temporary password Email বা WhatsApp-এ manually পাঠাতে পারবেন।',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppColors.gray,
                          ),
                        ),
                        const SizedBox(height: 16),
                        SegmentedButton<bool>(
                          segments: [
                            ButtonSegment(
                              value: true,
                              label: Text(
                                strings.translate('Student'),
                              ),
                              icon: const Icon(Icons.school_outlined),
                            ),
                            ButtonSegment(
                              value: false,
                              label: Text(
                                strings.translate('Teacher'),
                              ),
                              icon: const Icon(Icons.person_outline),
                            ),
                          ],
                          selected: {_isStudent},
                          onSelectionChanged: (value) {
                            setState(() {
                              _isStudent = value.first;
                              _error = null;
                              _success = null;
                            });
                          },
                        ),
                        const SizedBox(height: 16),
                        Form(
                          key: _formKey,
                          child: Column(
                            children: [
                              _field(
                                _loginId,
                                _isStudent ? 'Student ID' : 'Teacher ID',
                              ),
                              _field(_name, 'Full name'),
                              _field(
                                _email,
                                'University email',
                                keyboard: TextInputType.emailAddress,
                                validator: (v) =>
                                    v == null ||
                                            !RegExp(
                                              r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                                            ).hasMatch(v.trim())
                                        ? 'Valid email required'
                                        : null,
                              ),
                              DropdownButtonFormField<String>(
                                value: _departmentId,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Department',
                                  border: OutlineInputBorder(),
                                ),
                                items: _departments.map((d) {
                                  return DropdownMenuItem(
                                    value: d['id'].toString(),
                                    child: Text(
                                      '${d['code']} — ${d['name']}',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  );
                                }).toList(),
                                onChanged: (value) {
                                  if (value == null) return;

                                  setState(() {
                                    _departmentId = value;
                                    _courses = [];
                                    _selectedCourses.clear();
                                  });

                                  _loadCourses(value);
                                },
                              ),
                              const SizedBox(height: 14),
                              if (_isStudent) ...[
                                _field(
                                  _batch,
                                  'Batch / Session',
                                ),
                                _field(
                                  _semester,
                                  'Current semester (1–8)',
                                  keyboard: TextInputType.number,
                                  validator: (v) {
                                    final n = int.tryParse(v ?? '');
                                    return n == null || n < 1 || n > 8
                                        ? 'Enter semester from 1 to 8'
                                        : null;
                                  },
                                ),
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    strings.translate('Enroll in courses'),
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                if (_courses.isEmpty)
                                  const Align(
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      'এই Department-এ কোনো course পাওয়া যায়নি।',
                                    ),
                                  )
                                else
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 4,
                                    children: _courses.map((course) {
                                      final id = course['id'].toString();
                                      final selected =
                                          _selectedCourses.contains(id);

                                      return FilterChip(
                                        label: Text(
                                          '${course['code']} · Sem ${course['semester_no']}',
                                        ),
                                        selected: selected,
                                        onSelected: (value) {
                                          setState(() {
                                            if (value) {
                                              _selectedCourses.add(id);
                                            } else {
                                              _selectedCourses.remove(id);
                                            }
                                          });
                                        },
                                      );
                                    }).toList(),
                                  ),
                              ] else
                                _field(_designation, 'Designation'),
                            ],
                          ),
                        ),
                        if (_isStudent) ...[
                          const Divider(height: 32),
                          Text(
                            strings.translate('Enroll existing students'),
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'যাদের account আগে থেকেই তৈরি আছে, তাদের batch অনুযায়ী course-এ enroll করুন।',
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: _loadingStudents || _saving
                                ? null
                                : _loadStudents,
                            icon: _loadingStudents
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.people_outline),
                            label: Text(
                              _loadingStudents
                                  ? 'Loading students...'
                                  : 'Load students in ${_batch.text.trim()}',
                            ),
                          ),
                          if (_students.isNotEmpty) ...[
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                '${_selectedStudents.length} of ${_students.length} selected',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: AppColors.gray,
                                ),
                              ),
                            ),
                            ..._students.map((student) {
                              final id = student['id'].toString();

                              return CheckboxListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                value: _selectedStudents.contains(id),
                                title: Text(
                                  student['name']?.toString() ?? '',
                                ),
                                subtitle: Text(
                                  student['login_id']?.toString() ?? '',
                                ),
                                onChanged: (checked) {
                                  setState(() {
                                    if (checked == true) {
                                      _selectedStudents.add(id);
                                    } else {
                                      _selectedStudents.remove(id);
                                    }
                                  });
                                },
                              );
                            }),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed:
                                    _saving ? null : _enrollSelectedStudents,
                                icon: const Icon(Icons.playlist_add_check),
                                label: Text(
                                  strings.translate(
                                    'Enroll selected students in selected courses',
                                  ),
                                ),
                              ),
                            ),
                          ] else if (!_loadingStudents)
                            const Text(
                              'এই batch-এ কোনো active Student account পাওয়া যায়নি।',
                            ),
                        ],
                        if (_error != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            _error!,
                            style: TextStyle(
                              color: theme.colorScheme.error,
                            ),
                          ),
                        ],
                        if (_success != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            _success!,
                            style: const TextStyle(
                              color: Colors.green,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: FilledButton.icon(
                            onPressed: _saving ? null : _createAccount,
                            icon: _saving
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.person_add_alt_1),
                            label: Text(
                              _saving
                                  ? 'Creating...'
                                  : 'Create ${_isStudent ? 'Student' : 'Teacher'} Account',
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        _credentialsCard(theme),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
