
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/api_client.dart';
import '../services/app_localizations.dart';
import '../theme/app_colors.dart';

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
  final _batch = TextEditingController(text: '2022-23');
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

      final temporaryPassword =
          user['temporary_password']?.toString() ?? '';

      if (temporaryPassword.isEmpty) {
        throw ApiException(
          'Account তৈরি হয়েছে, কিন্তু Backend temporary password ফেরত দেয়নি। '
          'আবার account তৈরি করবেন না। Backend response পরীক্ষা করুন।',
        );
      }

      if (!mounted) return;

      setState(() {
        _createdCredentials = {
          'login_id': loginId,
          'password': temporaryPassword,
          'name': user['name']?.toString() ??
              _name.text.trim(),
          'email': user['email']?.toString() ??
              _email.text.trim(),
          'role': _isStudent ? 'Student' : 'Teacher',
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

  String _credentialsMessage(Map<String, String> credentials) {
    return '''
আসসালামু আলাইকুম / নমস্কার,

আপনার Campus Barta account সফলভাবে তৈরি করা হয়েছে।

নাম: ${credentials['name']}
পদবি: ${credentials['role']}

Login ID: ${credentials['login_id']}
Temporary Password: ${credentials['password']}

প্রথমবার Login করার পর অবশ্যই আপনার Password পরিবর্তন করবেন।

ধন্যবাদান্তে,
Campus Barta প্রশাসন
''';
  }

  Future<void> _copyCredentials() async {
    final credentials = _createdCredentials;
    if (credentials == null) return;

    await Clipboard.setData(
      ClipboardData(
        text: _credentialsMessage(credentials),
      ),
    );

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Login credentials copied successfully.'),
      ),
    );
  }

  Future<void> _shareViaWhatsApp() async {
    final credentials = _createdCredentials;
    if (credentials == null) return;

    final message = _credentialsMessage(credentials);

    final uri = Uri.parse(
      'https://wa.me/?text=${Uri.encodeComponent(message)}',
    );

    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );

      if (!launched && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('WhatsApp open করা যায়নি।'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('WhatsApp open করতে সমস্যা হয়েছে: $e'),
          ),
        );
      }
    }
  }

  Future<void> _shareViaEmail() async {
    final credentials = _createdCredentials;
    if (credentials == null) return;

    final email = credentials['email'] ?? '';

    if (email.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('ইমেইল ঠিকানা পাওয়া যায়নি।'),
        ),
      );
      return;
    }

    final message = _credentialsMessage(credentials);

    final uri = Uri(
      scheme: 'mailto',
      path: email,
      queryParameters: {
        'subject': 'Your Campus Barta Account Credentials',
        'body': message,
      },
    );

    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );

      if (!launched && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('ইমেইল অ্যাপ খোলা যায়নি।'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('ইমেইল অ্যাপ খুলতে সমস্যা হয়েছে: $e'),
          ),
        );
      }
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
            Row(
              children: [
                const Icon(Icons.verified, color: Colors.green),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Account Credentials',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text('Name: ${credentials['name']}'),
            Text('Role: ${credentials['role']}'),
            Text('Email: ${credentials['email']}'),
            const SizedBox(height: 10),
            const Text(
              'Login ID',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            SelectableText(
              credentials['login_id']!,
              style: const TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 10),
            const Text(
              'Temporary Password',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            SelectableText(
              credentials['password']!,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'এই password শুধু এইবার দেখানো হচ্ছে। নিরাপদে সংরক্ষণ করুন। '
              'প্রথম Login-এর পর User-কে password পরিবর্তন করতে হবে।',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 16),

            // Copy Credentials
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _copyCredentials,
                icon: const Icon(Icons.copy),
                label: const Text('Copy Credentials'),
              ),
            ),
            const SizedBox(height: 8),

            // WhatsApp Share
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _shareViaWhatsApp,
                icon: const Icon(Icons.chat),
                label: const Text('Share via WhatsApp'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF25D366),
                  foregroundColor: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 8),

            // Email Share
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _shareViaEmail,
                icon: const Icon(Icons.email_outlined),
                label: const Text('Share via Email'),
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
                          'এই প্রজেক্টে শুধু ICT Department ও 2022-23 Batch-এর Student/ICT Teacher account তৈরি করা যাবে। Student প্রথম login-এ temporary password পরিবর্তন করবে।',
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
                                  'Batch / Session (fixed for this project)',
                                  readOnly: true,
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
