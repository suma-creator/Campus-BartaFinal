import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/api_client.dart';
import '../services/routine_service.dart';
import '../services/app_localizations.dart';
import '../services/language_controller.dart';
import '../theme/app_colors.dart';
import '../theme/theme_controller.dart';
import '../widgets/feature_tile.dart';
import 'login_screen.dart';
import 'directory_screen.dart';
import 'results_screen.dart';
import 'admin_results_screen.dart';
import 'admin_users_screen.dart';
import 'admin_courses_screen.dart';
import 'admin_assignments_screen.dart';
import 'admin_sessional_assignments_screen.dart';
import 'attendance_screen.dart';
import 'teacher_marks_home_screen.dart';
import 'profile_screen.dart';
import 'settings_screen.dart';
import 'notice_board_screen.dart';
import 'class_routine_screen.dart';
import 'academic_calendar_screen.dart';
import 'admin_account_management_screen.dart';
import 'admin_audit_log_screen.dart';
import 'admin_moderation_screen.dart';
import 'cr_announcements_screen.dart';
import 'student_notifications_screen.dart';
import 'clubs_screen.dart';
import 'question_bank_screen.dart';
import 'teacher_classes_screen.dart';
import 'teacher_assignments_screen.dart';
import 'student_assignments_screen.dart';

String _tr(BuildContext context, String value) => AppLocalizations.of(context).translate(value);

void _openSettings(BuildContext context, AppUser user, VoidCallback onLogout) {
  Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => SettingsScreen(user: user, onLogout: onLogout),
  ));
}

List<Widget> _homePreferenceActions(
  BuildContext context,
  AppUser user,
  VoidCallback onLogout,
  VoidCallback onTheme,
) {
  final isBangla = languageController.locale?.languageCode == 'bn';
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return [
    TextButton(
      onPressed: () => languageController.setLanguage(isBangla ? 'en' : 'bn'),
      child: Text(isBangla ? 'BN' : 'EN',
          style: const TextStyle(fontWeight: FontWeight.w800)),
    ),
    IconButton(
      tooltip: _tr(context, 'Change theme'),
      onPressed: onTheme,
      icon: Icon(isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
    ),
    IconButton(
      tooltip: _tr(context, 'Settings'),
      onPressed: () => _openSettings(context, user, onLogout),
      icon: const Icon(Icons.settings_outlined),
    ),
  ];
}


class _Feature {
  final String label;
  final IconData icon;
  const _Feature(this.label, this.icon);
}

class HomeScreen extends StatelessWidget {
  final AppUser user;
  const HomeScreen({super.key, required this.user});

  static const _manageUsers = _Feature('Manage Users', Icons.manage_accounts_outlined);
  static const _publishResults = _Feature('Publish Results', Icons.fact_check_outlined);
  static const _routine = _Feature('Class Routine', Icons.calendar_view_week_outlined);
  static const _directory = _Feature('Directory', Icons.contacts_outlined);
  static const _enterMarks = _Feature('Enter Marks', Icons.edit_note_outlined);
  static const _myClasses = _Feature('My Classes', Icons.class_outlined);
  static const _myResults = _Feature('My Results', Icons.assessment_outlined);
  static const _calendar = _Feature('Calendar', Icons.calendar_month_outlined);
  static const _attendance = _Feature('Attendance', Icons.fact_check_outlined);

  List<_Feature> get _menu {
    switch (user.role) {
      case 'admin':
        return [_manageUsers, _publishResults, _routine, _directory];
      case 'teacher':
        return [_enterMarks, _attendance, _myClasses, _directory];
      default:
        return [_myResults, _attendance, _routine, _calendar, _directory];
    }
  }

  String get _title {
    switch (user.role) {
      case 'admin':
        return 'Admin Dashboard';
      case 'teacher':
        return 'Teacher Home';
      default:
        return 'Student Home';
    }
  }

  Future<void> _logout(BuildContext context) async {
    await AuthService.logout();
    if (!context.mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  void _toggleTheme(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    themeController.setMode(isDark ? ThemeMode.light : ThemeMode.dark);
  }

  void _open(BuildContext context, _Feature item) {
    if (item.label == 'Directory') {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => DirectoryScreen(userRole: user.role)));
    } else if (item.label == 'My Results') {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ResultsScreen()));
    } else if (item.label == 'Class Routine') {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => ClassRoutineScreen(user: user)));
    } else if (item.label == 'Attendance') {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => AttendanceScreen(userRole: user.role)));
    } else if (item.label == 'Calendar') {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => AcademicCalendarScreen(userRole: user.role)));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_tr(context, '${item.label} module is not connected yet.'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (user.role == 'admin') {
      return _AdminDashboard(
        user: user,
        onLogout: () => _logout(context),
        onTheme: () => _toggleTheme(context),
      );
    }
    if (user.role == 'student') {
      return _StudentDashboard(
        user: user,
        onLogout: () => _logout(context),
        onTheme: () => _toggleTheme(context),
      );
    }
    if (user.role == 'teacher') {
      return _TeacherDashboard(
        user: user,
        onLogout: () => _logout(context),
        onTheme: () => _toggleTheme(context),
      );
    }

    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(_tr(context, _title)),
        actions: [
          ..._homePreferenceActions(context, user, () => _logout(context), () => _toggleTheme(context)),
          IconButton(tooltip: _tr(context, 'Logout'), icon: const Icon(Icons.logout), onPressed: () => _logout(context)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${_tr(context, 'Welcome')}, ${user.name}', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 5),
                Text(user.email, style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.gray)),
                const SizedBox(height: 10),
                Chip(label: Text(_tr(context, 'Campus Barta'))),
              ]),
            ),
          ),
          const SizedBox(height: 20),
          Text(_tr(context, 'Quick access'), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.1,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: _menu.map((item) => FeatureTile(
              icon: item.icon,
              label: _tr(context, item.label),
              onTap: () => _open(context, item),
            )).toList(),
          ),
        ],
      ),
    );
  }
}

class _AdminDashboard extends StatefulWidget {
  final AppUser user;
  final VoidCallback onLogout;
  final VoidCallback onTheme;

  const _AdminDashboard({
    required this.user,
    required this.onLogout,
    required this.onTheme,
  });

  @override
  State<_AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<_AdminDashboard> {
  int _selectedTab = 0;
  Map<String, int> _attention = {};
  bool _attentionLoading = true;
  String? _attentionError;

  @override
  void initState() {
    super.initState();
    _loadAttention();
  }

  Future<void> _refreshDashboard() async {
    if (mounted) setState(() => _attentionLoading = true);
    await _loadAttention();
  }

  Future<void> _loadAttention() async {
    try {
      final response = await ApiClient.get('/admin/needs-attention');
      if (!mounted || response is! Map) return;
      setState(() {
        _attention = {
          'pending_results': int.tryParse(response['pending_results'].toString()) ?? 0,
          'pending_resources': int.tryParse(response['pending_resources'].toString()) ?? 0,
          'resource_reports': int.tryParse(response['resource_reports'].toString()) ?? 0,
        };
        _attentionLoading = false;
        _attentionError = null;
      });
    } catch (error) {
      if (mounted) setState(() {
        _attentionLoading = false;
        _attentionError = error.toString();
      });
    }
  }

  static const List<_Feature> _adminFeatures = [
    _Feature('Users', Icons.people_alt_outlined),
    _Feature('Roles', Icons.admin_panel_settings_outlined),
    _Feature('Courses', Icons.menu_book_outlined),
    _Feature('Assignments', Icons.assignment_ind_outlined),
    _Feature('Routine', Icons.calendar_view_week_outlined),
    _Feature('Calendar', Icons.calendar_month_outlined),
    _Feature('Results', Icons.fact_check_outlined),
    _Feature('Notices', Icons.campaign_outlined),
    _Feature('CR Announcements', Icons.record_voice_over_outlined),
    _Feature('Clubs', Icons.groups_outlined),
    _Feature('Question Bank', Icons.menu_book_outlined),
    _Feature('Moderation', Icons.shield_outlined),
    _Feature('Audit Log', Icons.history),
  ];

  void _openNotices() {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NoticeBoardScreen(isAdmin: true)));
  }

  void _showModuleMessage(String module) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(_tr(context, '$module module will be connected to the backend next.'))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 4,
        leading: Builder(
          builder: (context) => IconButton(
            tooltip: _tr(context, 'Open menu'),
            icon: const Icon(Icons.menu),
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_tr(context, 'Admin')),
            Text(
              'Controller of Examination Office',
              style: theme.textTheme.labelSmall?.copyWith(color: AppColors.white.withOpacity(.72)),
            ),
          ],
        ),
        actions: [
          ..._homePreferenceActions(context, widget.user, widget.onLogout, widget.onTheme),
          IconButton(
            tooltip: _tr(context, 'Refresh dashboard'),
            onPressed: _attentionLoading ? null : _refreshDashboard,
            icon: const Icon(Icons.refresh_rounded),
          ),
          IconButton(
            tooltip: _tr(context, 'My profile'),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => ProfileScreen(user: widget.user),
            )),
            icon: const Icon(Icons.account_circle_outlined),
          ),
          IconButton(
            tooltip: _tr(context, 'Logout'),
            onPressed: widget.onLogout,
            icon: const Icon(Icons.logout),
          ),
          const SizedBox(width: 4),
        ],
      ),
      drawer: Drawer(
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                color: AppColors.charcoal,
                padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const CircleAvatar(
                      radius: 29,
                      backgroundColor: AppColors.primary,
                      child: Icon(Icons.admin_panel_settings_outlined,
                          color: AppColors.charcoal, size: 32),
                    ),
                    const SizedBox(height: 12),
                    Text(widget.user.name,
                        style: theme.textTheme.titleMedium?.copyWith(
                            color: AppColors.white, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 3),
                    Text(widget.user.email,
                        style: theme.textTheme.bodySmall?.copyWith(
                            color: AppColors.white.withOpacity(.75))),
                    const SizedBox(height: 8),
                    Text(_tr(context, 'Administrator'),
                        style: theme.textTheme.labelSmall?.copyWith(
                            color: AppColors.primary, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    ListTile(
                      leading: const Icon(Icons.dashboard_outlined),
                      title: Text(_tr(context, 'Dashboard')),
                      onTap: () => Navigator.pop(context),
                    ),
                    ListTile(
                      leading: const Icon(Icons.manage_accounts_outlined),
                      title: Text(_tr(context, 'Account Management')),
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => const AdminUsersScreen()));
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.menu_book_outlined),
                      title: Text(_tr(context, 'Course Management')),
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => const AdminCoursesScreen()));
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.assignment_ind_outlined),
                      title: Text(_tr(context, 'Teacher Assignment')),
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => const AdminAssignmentsScreen()));
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.fact_check_outlined),
                      title: Text(_tr(context, 'Result Management')),
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => const AdminResultsScreen()));
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.assignment_turned_in_outlined),
                      title: const Text('Sessional Component Assignment'),
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => const AdminSessionalAssignmentsScreen()));
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.contacts_outlined),
                      title: Text(_tr(context, 'Directory')),
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => DirectoryScreen(userRole: widget.user.role)));
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.groups_outlined),
                      title: const Text('Student Clubs'),
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ClubsScreen(role: 'admin')));
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.calendar_month_outlined),
                      title: Text(_tr(context, 'Academic Calendar')),
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.of(context).push(MaterialPageRoute(builder: (_) => AcademicCalendarScreen(userRole: widget.user.role)));
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.campaign_outlined),
                      title: Text(_tr(context, 'Notices')),
                      onTap: () {
                        Navigator.pop(context);
                        _openNotices();
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.shield_outlined),
                      title: const Text('Moderation'),
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminModerationScreen()));
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.history),
                      title: const Text('Audit Log'),
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminAuditLogScreen()));
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.record_voice_over_outlined),
                      title: Text(_tr(context, 'CR Announcements')),
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const CrAnnouncementsScreen(userRole: 'admin'),
                        ));
                      },
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.settings_outlined),
                title: Text(_tr(context, 'Settings')),
                onTap: () {
                  Navigator.pop(context);
                  _openSettings(context, widget.user, widget.onLogout);
                },
              ),
              ListTile(
                leading: const Icon(Icons.account_circle_outlined),
                title: Text(_tr(context, 'My Profile')),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => ProfileScreen(user: widget.user)));
                },
              ),

              ListTile(
                leading: const Icon(Icons.logout),
                title: Text(_tr(context, 'Logout')),
                onTap: () {
                  Navigator.pop(context);
                  widget.onLogout();
                },
              ),
            ],
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
          children: [
            Text(
              'Welcome, ${widget.user.name}',
              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              _tr(context, 'University administration at a glance'),
              style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.gray),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(child: _AdminStatCard(value: _attentionLoading ? '…' : (_attention['pending_results'] ?? 0).toString(), label: _tr(context, 'Pending results'), icon: Icons.pending_actions_outlined, onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminResultsScreen())))),
                SizedBox(width: 10),
                Expanded(child: _AdminStatCard(value: _attentionLoading ? '…' : (_attention['pending_resources'] ?? 0).toString(), label: _tr(context, 'Approvals'), icon: Icons.approval_outlined, onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminModerationScreen())))),
                SizedBox(width: 10),
                Expanded(child: _AdminStatCard(value: _attentionLoading ? '…' : (_attention['resource_reports'] ?? 0).toString(), label: _tr(context, 'Reports'), icon: Icons.bar_chart_outlined, onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminModerationScreen())))),
              ],
            ),
            const SizedBox(height: 22),
            _SectionHeading(title: _tr(context, 'Manage'), trailing: '${_adminFeatures.length} modules'),
            const SizedBox(height: 12),
            GridView.builder(
              itemCount: _adminFeatures.length,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                crossAxisSpacing: 9,
                mainAxisSpacing: 10,
                childAspectRatio: .82,
              ),
              itemBuilder: (context, index) {
                final feature = _adminFeatures[index];
                return _AdminFeatureTile(
                  feature: feature,
                  onTap: () {
                    if (feature.label == 'Results') {
                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminResultsScreen()));
                    } else if (feature.label == 'Roles') {
                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminAccountManagementScreen()));
                    } else if (feature.label == 'Moderation') {
                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminModerationScreen()));
                    } else if (feature.label == 'Audit Log') {
                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminAuditLogScreen()));
                    } else if (feature.label == 'Users') {
                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminUsersScreen()));
                    } else if (feature.label == 'Courses') {
                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminCoursesScreen()));
                    } else if (feature.label == 'Assignments') {
                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminAssignmentsScreen()));
                    } else if (feature.label == 'Notices') {
                      _openNotices();
                    } else if (feature.label == 'CR Announcements') {
                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CrAnnouncementsScreen(userRole: 'admin')));
                    } else if (feature.label == 'Routine') {
                      Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => ClassRoutineScreen(user: widget.user),
                      ));
                    } else if (feature.label == 'Calendar') {
                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => AcademicCalendarScreen(userRole: widget.user.role)));
                    } else if (feature.label == 'Clubs') {
                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ClubsScreen(role: 'admin')));
                    } else if (feature.label == 'Question Bank') {
                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const QuestionBankScreen(role: 'admin')));
                    } else {
                      _showModuleMessage(feature.label);
                    }
                  },
                );
              },
            ),
            const SizedBox(height: 22),
            _SectionHeading(title: _tr(context, 'Needs attention'), trailing: 'Live queue'),
            const SizedBox(height: 10),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.fact_check_outlined),
                    title: const Text('Pending results / corrections'),
                    trailing: Text((_attention['pending_results'] ?? 0).toString(), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminResultsScreen())),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.menu_book_outlined),
                    title: const Text('Question Bank approvals'),
                    trailing: Text((_attention['pending_resources'] ?? 0).toString(), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminModerationScreen())),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.flag_outlined),
                    title: const Text('Reported resources'),
                    trailing: Text((_attention['resource_reports'] ?? 0).toString(), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminModerationScreen())),
                  ),
                  if (_attentionError != null)
                    Padding(padding: const EdgeInsets.all(12), child: Text(_attentionError!, style: TextStyle(color: theme.colorScheme.error))),
                  Align(alignment: Alignment.centerRight, child: TextButton.icon(
                    onPressed: () { _loadAttention(); Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminModerationScreen())); },
                    icon: const Icon(Icons.refresh), label: const Text('Refresh / Open queue'),
                  )),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Card(
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0x1FE8A835),
                  child: Icon(Icons.history, color: AppColors.charcoal),
                ),
                title: Text(_tr(context, 'Audit log')),
                subtitle: Text(_tr(context, 'Track who changed academic records')),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminAuditLogScreen())),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedTab,
        onDestinationSelected: (index) {
          setState(() => _selectedTab = index);
          if (index == 2) {
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminResultsScreen()));
          } else if (index == 4) {
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminModerationScreen()));
          } else if (index == 1) {
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminAccountManagementScreen()));
          } else if (index == 3) {
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => const QuestionBankScreen(role: 'admin')));
          } else if (index != 0) {
            const tabs = ['Home', 'Users', 'Results', 'Content', 'More'];
            _showModuleMessage(tabs[index]);
          }
        },
        destinations: [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: _tr(context, 'Home')),
          NavigationDestination(icon: Icon(Icons.people_outline), selectedIcon: Icon(Icons.people), label: _tr(context, 'Users')),
          NavigationDestination(icon: Icon(Icons.fact_check_outlined), selectedIcon: Icon(Icons.fact_check), label: _tr(context, 'Results')),
          NavigationDestination(icon: Icon(Icons.folder_outlined), selectedIcon: Icon(Icons.folder), label: _tr(context, 'Content')),
          NavigationDestination(icon: Icon(Icons.grid_view_rounded), selectedIcon: Icon(Icons.grid_view), label: _tr(context, 'More')),
        ],
      ),
    );
  }
}

class _AdminStatCard extends StatelessWidget {
  final String value;
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  const _AdminStatCard({required this.value, required this.label, required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: AppColors.primary, size: 20),
            const SizedBox(height: 9),
            Text(value, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 3),
            Text(label, maxLines: 2, style: theme.textTheme.labelSmall?.copyWith(color: AppColors.gray, height: 1.2)),
          ],
        ),
      ),
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  final String title;
  final String? trailing;

  const _SectionHeading({required this.title, this.trailing});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(child: Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
        if (trailing != null) Text(trailing!, style: theme.textTheme.labelSmall?.copyWith(color: AppColors.gray)),
      ],
    );
  }
}

class _AdminFeatureTile extends StatelessWidget {
  final _Feature feature;
  final VoidCallback onTap;

  const _AdminFeatureTile({required this.feature, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: theme.dividerColor),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(feature.icon, color: AppColors.primary, size: 25),
              const SizedBox(height: 7),
              Text(
                _tr(context, feature.label),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700, height: 1.15),
              ),
            ],
          ),
        ),
      ),
    );
  }
}


/// Student home screen following the approved Campus Barta screen reference.
class _StudentDashboard extends StatefulWidget {
  final AppUser user;
  final VoidCallback onLogout;
  final VoidCallback onTheme;

  const _StudentDashboard({
    required this.user,
    required this.onLogout,
    required this.onTheme,
  });

  @override
  State<_StudentDashboard> createState() => _StudentDashboardState();
}

class _StudentDashboardState extends State<_StudentDashboard> {
  int _selectedTab = 0;
  List<RoutineEntry> _todayRoutine = [];
  bool _routineLoading = true;
  String? _routineError;
  List<Map<String, dynamic>> _classUpdates = [];
  bool _updatesLoading = true;
  String? _updatesError;

  @override
  void initState() {
    super.initState();
    _loadTodayRoutine();
    _loadClassUpdates();
  }

  Future<void> _refreshDashboard() async {
    await Future.wait([_loadTodayRoutine(), _loadClassUpdates()]);
  }

  Future<void> _loadClassUpdates() async {
    try {
      final response = await ApiClient.get('/cr-announcements');
      final rows = (response is Map ? response['announcements'] : null) as List? ?? [];
      final published = rows.whereType<Map>()
          .map((row) => Map<String, dynamic>.from(row))
          .where((row) => row['status'] == 'published').toList();
      if (mounted) setState(() { _classUpdates = published.take(3).toList(); _updatesLoading = false; _updatesError = null; });
    } catch (e) {
      if (mounted) setState(() { _updatesError = e.toString(); _updatesLoading = false; });
    }
  }

  Future<void> _loadTodayRoutine() async {
    try {
      final entries = await RoutineService.getEntries();
      final today = DateTime.now().weekday % 7;
      entries.removeWhere((entry) => entry.dayOfWeek != today);
      entries.sort((a, b) => a.startsAt.compareTo(b.startsAt));
      if (mounted) setState(() { _todayRoutine = entries; _routineLoading = false; _routineError = null; });
    } catch (e) {
      if (mounted) setState(() { _routineError = e.toString(); _routineLoading = false; });
    }
  }

  void _showComingSoon(String feature) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(_tr(context, '$feature will be available in a future update.'))),
    );
  }

  void _openNotices() {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NoticeBoardScreen(isAdmin: false)));
  }

  void _openCrAnnouncements() {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CrAnnouncementsScreen(userRole: 'student')));
  }

  void _openNotifications() {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const StudentNotificationsScreen()));
  }

  void _openResults() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const ResultsScreen()),
    );
  }

  void _openAttendance() {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AttendanceScreen(userRole: 'student')));
  }

  void _openCalendar() {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AcademicCalendarScreen(userRole: 'student')));
  }


  void _openDirectory() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => DirectoryScreen(userRole: widget.user.role)),
    );
  }

  void _openMore() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.account_circle_outlined),
                title: Text(_tr(context, 'My Profile')),
                subtitle: Text(widget.user.email),
                onTap: () {
                  Navigator.pop(sheetContext);
                  Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => ProfileScreen(user: widget.user),
                  ));
                },
              ),
              const Divider(),
              _MoreMenuTile(
                icon: Icons.menu_book_outlined,
                title: _tr(context, 'Question Bank'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => const QuestionBankScreen(role: 'student')));
                },
              ),
              _MoreMenuTile(
                icon: Icons.calendar_month_outlined,
                title: _tr(context, 'Academic Calendar'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _showComingSoon('Academic Calendar');
                },
              ),
              _MoreMenuTile(
                icon: Icons.groups_outlined,
                title: _tr(context, 'Clubs'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _showComingSoon('Clubs');
                },
              ),
              _MoreMenuTile(
                icon: Icons.settings_outlined,
                title: _tr(context, 'Settings'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _openSettings(context, widget.user, widget.onLogout);
                },
              ),
              _MoreMenuTile(
                icon: Icons.logout,
                title: _tr(context, 'Log out'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  widget.onLogout();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _selectTab(int index) {
    setState(() => _selectedTab = index);
    switch (index) {
      case 0:
        break;
      case 1:
        setState(() => _selectedTab = 0);
        Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => ClassRoutineScreen(user: widget.user),
        ));
        break;
      case 2:
        setState(() => _selectedTab = 0);
        _openResults();
        break;
      case 3:
        setState(() => _selectedTab = 0);
        _openNotices();
        break;
      case 4:
        setState(() => _selectedTab = 0);
        _openMore();
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 4,
        leading: Builder(
          builder: (context) => IconButton(
            tooltip: _tr(context, 'Open menu'),
            icon: const Icon(Icons.menu),
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.user.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              _tr(context, 'Student · Campus Barta'),
              style: theme.textTheme.labelSmall?.copyWith(
                color: AppColors.white.withOpacity(.75),
              ),
            ),
          ],
        ),
        actions: [
          ..._homePreferenceActions(context, widget.user, widget.onLogout, widget.onTheme),
          IconButton(
            tooltip: _tr(context, 'Refresh dashboard'),
            onPressed: (_routineLoading || _updatesLoading) ? null : _refreshDashboard,
            icon: const Icon(Icons.refresh_rounded),
          ),
          IconButton(
            tooltip: _tr(context, 'Notifications'),
            onPressed: _openNotifications,
            icon: const Icon(Icons.notifications_none_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      drawer: Drawer(
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                color: AppColors.charcoal,
                padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const CircleAvatar(
                      radius: 28,
                      backgroundColor: AppColors.primary,
                      child: Icon(
                        Icons.person_outline,
                        color: AppColors.charcoal,
                        size: 32,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      widget.user.name,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: AppColors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      widget.user.email,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.white.withOpacity(.72),
                      ),
                    ),
                  ],
                ),
              ),
              ListTile(
                leading: const Icon(Icons.home_outlined),
                title: Text(_tr(context, 'Home')),
                onTap: () => Navigator.pop(context),
              ),
              ListTile(
                leading: const Icon(Icons.account_circle_outlined),
                title: Text(_tr(context, 'My Profile')),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => ProfileScreen(user: widget.user),
                  ));
                },
              ),
              ListTile(
                leading: const Icon(Icons.assessment_outlined),
                title: Text(_tr(context, 'Results')),
                onTap: () {
                  Navigator.pop(context);
                  _openResults();
                },
              ),
              ListTile(
                leading: const Icon(Icons.fact_check_outlined),
                title: Text(_tr(context, 'Attendance')),
                onTap: () {
                  Navigator.pop(context);
                  _openAttendance();
                },
              ),
              ListTile(
                leading: const Icon(Icons.contacts_outlined),
                title: Text(_tr(context, 'Directory')),
                onTap: () {
                  Navigator.pop(context);
                  _openDirectory();
                },
              ),
              const Spacer(),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.settings_outlined),
                title: Text(_tr(context, 'Settings')),
                onTap: () {
                  Navigator.pop(context);
                  _openSettings(context, widget.user, widget.onLogout);
                },
              ),
              ListTile(
                leading: const Icon(Icons.logout),
                title: Text(_tr(context, 'Log out')),
                onTap: () {
                  Navigator.pop(context);
                  widget.onLogout();
                },
              ),
            ],
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
          children: [
            Text(
              "Today's classes",
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            if (_routineLoading)
              const Card(child: Padding(padding: EdgeInsets.all(18), child: Center(child: CircularProgressIndicator())))
            else if (_routineError != null)
              Card(child: ListTile(
                leading: const Icon(Icons.cloud_off_outlined),
                title: const Text('Could not load today’s classes'),
                subtitle: Text(_routineError!),
                trailing: IconButton(onPressed: _loadTodayRoutine, icon: const Icon(Icons.refresh)),
              ))
            else if (_todayRoutine.isEmpty)
              const Card(child: Padding(
                padding: EdgeInsets.all(18),
                child: Row(children: [
                  Icon(Icons.event_available_outlined, color: AppColors.gray),
                  SizedBox(width: 12),
                  Expanded(child: Text('No classes scheduled for today.')),
                ]),
              ))
            else
              ..._todayRoutine.map((entry) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0x1FE8A835),
                    child: Icon(Icons.menu_book_outlined, color: AppColors.charcoal),
                  ),
                  title: Text(entry.courseCode, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('${entry.startsAt} – ${entry.endsAt}'
                    '${(entry.teacherInitials ?? '').isEmpty ? '' : ' • ${entry.teacherInitials}'}'
                    '${(entry.room ?? '').isEmpty ? '' : ' • Room ${entry.room}'}'),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => ClassRoutineScreen(user: widget.user),
                  )),
                ),
              )),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(15),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const Icon(Icons.campaign_outlined, color: AppColors.primary),
                    const SizedBox(width: 10),
                    const Expanded(child: Text('Class updates', style: TextStyle(fontWeight: FontWeight.w700))),
                    TextButton(onPressed: _openCrAnnouncements, child: const Text('See all')),
                  ]),
                  if (_updatesLoading)
                    const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator()))
                  else if (_updatesError != null)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Could not load class updates'),
                      subtitle: Text(_updatesError!),
                      trailing: IconButton(onPressed: _loadClassUpdates, icon: const Icon(Icons.refresh)),
                    )
                  else if (_classUpdates.isEmpty)
                    const Padding(padding: EdgeInsets.only(top: 6), child: Text('No class updates yet.', style: TextStyle(color: AppColors.gray, fontSize: 12)))
                  else
                    for (final update in _classUpdates) ...[
                      const Divider(height: 14),
                      InkWell(
                        onTap: _openCrAnnouncements,
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(update['title']?.toString() ?? 'Class update', style: const TextStyle(fontWeight: FontWeight.w600)),
                          const SizedBox(height: 4),
                          Text(update['body']?.toString() ?? '', maxLines: 3, overflow: TextOverflow.ellipsis),
                          const SizedBox(height: 4),
                          Text(update['author_name']?.toString() ?? 'Class representative', style: const TextStyle(color: AppColors.gray, fontSize: 11)),
                          if (DateTime.tryParse(update['created_at']?.toString() ?? '') != null) ...[
                            const SizedBox(height: 5),
                            Row(mainAxisSize: MainAxisSize.min, children: [
                              const Icon(Icons.calendar_today_outlined, size: 12, color: AppColors.gray),
                              const SizedBox(width: 5),
                              Text(
                                () {
                                  final date = DateTime.parse(update['created_at'].toString()).toLocal();
                                  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
                                  return '${date.day} ${months[date.month - 1]} ${date.year}';
                                }(),
                                style: const TextStyle(color: AppColors.gray, fontSize: 11),
                              ),
                            ]),
                          ],
                        ]),
                      ),
                    ],
                ]),
              ),
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Quick access',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  'Explore',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: AppColors.gray,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 4,
              crossAxisSpacing: 9,
              mainAxisSpacing: 10,
              childAspectRatio: .82,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                _StudentActionTile(
                  icon: Icons.bar_chart_rounded,
                  label: _tr(context, 'Results'),
                  onTap: _openResults,
                ),
                _StudentActionTile(
                  icon: Icons.fact_check_outlined,
                  label: _tr(context, 'Attendance'),
                  onTap: _openAttendance,
                ),
                _StudentActionTile(
                  icon: Icons.assignment_outlined,
                  label: _tr(context, 'Assignments'),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const StudentAssignmentsScreen())),
                ),
                _StudentActionTile(
                  icon: Icons.volume_up_outlined,
                  label: _tr(context, 'Notices'),
                  onTap: _openNotices,
                ),
                _StudentActionTile(
                  icon: Icons.record_voice_over_outlined,
                  label: _tr(context, 'CR Announcements'),
                  onTap: _openCrAnnouncements,
                ),
                _StudentActionTile(
                  icon: Icons.menu_book_outlined,
                  label: _tr(context, 'Question Bank'),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const QuestionBankScreen(role: 'student'))),
                ),
                _StudentActionTile(
                  icon: Icons.calendar_month_outlined,
                  label: _tr(context, 'Calendar'),
                  onTap: _openCalendar,
                ),
                _StudentActionTile(
                  icon: Icons.contacts_outlined,
                  label: _tr(context, 'Directory'),
                  onTap: _openDirectory,
                ),
                _StudentActionTile(
                  icon: Icons.groups_outlined,
                  label: _tr(context, 'Clubs'),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ClubsScreen(role: 'student'))),
                ),
              ],
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedTab,
        onDestinationSelected: _selectTab,
        destinations: [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: _tr(context, 'Home'),
          ),
          NavigationDestination(
            icon: Icon(Icons.schedule_outlined),
            selectedIcon: Icon(Icons.schedule),
            label: _tr(context, 'Routine'),
          ),
          NavigationDestination(
            icon: Icon(Icons.description_outlined),
            selectedIcon: Icon(Icons.description),
            label: _tr(context, 'Results'),
          ),
          NavigationDestination(
            icon: Icon(Icons.campaign_outlined),
            selectedIcon: Icon(Icons.campaign),
            label: _tr(context, 'Notices'),
          ),
          NavigationDestination(
            icon: Icon(Icons.grid_view_outlined),
            selectedIcon: Icon(Icons.grid_view_rounded),
            label: _tr(context, 'More'),
          ),
        ],
      ),
    );
  }
}

class _StudentActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _StudentActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: theme.dividerColor),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 25, color: AppColors.primary),
              const SizedBox(height: 8),
              Text(
                _tr(context, label),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  height: 1.1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MoreMenuTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  const _MoreMenuTile({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: AppColors.primary),
      title: Text(title),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}

/// Teacher dashboard with direct access to teaching and attendance tools.
class _TeacherDashboard extends StatefulWidget {
  final AppUser user;
  final VoidCallback onLogout;
  final VoidCallback onTheme;

  const _TeacherDashboard({
    required this.user,
    required this.onLogout,
    required this.onTheme,
  });

  @override
  State<_TeacherDashboard> createState() => _TeacherDashboardState();
}

class _TeacherDashboardState extends State<_TeacherDashboard> {
  int _selectedTab = 0;
  List<RoutineEntry> _todayRoutine = [];
  bool _routineLoading = true;
  String? _routineError;

  @override
  void initState() {
    super.initState();
    _loadTodayRoutine();
  }

  Future<void> _refreshDashboard() => _loadTodayRoutine();

  Future<void> _loadTodayRoutine() async {
    try {
      final entries = await RoutineService.getEntries();
      final today = DateTime.now().weekday % 7;
      entries.removeWhere((entry) => entry.dayOfWeek != today);
      entries.sort((a, b) => a.startsAt.compareTo(b.startsAt));
      if (mounted) {
        setState(() {
          _todayRoutine = entries;
          _routineLoading = false;
          _routineError = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _routineError = e.toString();
          _routineLoading = false;
        });
      }
    }
  }

  void _openNotices() {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NoticeBoardScreen(isAdmin: false)));
  }

  void _openCrAnnouncements() {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CrAnnouncementsScreen(userRole: 'teacher')));
  }

  void _openAssignments() { Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TeacherAssignmentsScreen())); }

  void _openTeacherNotifications() { Navigator.of(context).push(MaterialPageRoute(builder: (_) => const StudentNotificationsScreen(includeAssignments: false))); }


  void _openAttendance() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const AttendanceScreen(userRole: 'teacher'),
      ),
    );
  }

  void _openSessionalMarks() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const TeacherMarksHomeScreen()),
    );
  }

  void _openDirectory() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => DirectoryScreen(userRole: widget.user.role)),
    );
  }

  void _openMyClasses() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const TeacherClassesScreen()),
    );
  }

  void _more() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.account_circle_outlined),
              title: Text(_tr(context, 'My Profile')),
              subtitle: Text(widget.user.email),
              onTap: () {
                Navigator.pop(sheetContext);
                Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => ProfileScreen(user: widget.user),
                ));
              },
            ),
            ListTile(
              leading: const Icon(Icons.record_voice_over_outlined),
              title: Text(_tr(context, 'CR Announcements')),
              onTap: () { Navigator.pop(sheetContext); _openCrAnnouncements(); },
            ),
            ListTile(
              leading: const Icon(Icons.menu_book_outlined),
              title: const Text('Question Bank'),
              onTap: () { Navigator.pop(sheetContext); Navigator.of(context).push(MaterialPageRoute(builder: (_) => const QuestionBankScreen(role: 'teacher'))); },
            ),
            ListTile(
              leading: const Icon(Icons.contacts_outlined),
              title: Text(_tr(context, 'Directory')),
              onTap: () {
                Navigator.pop(sheetContext);
                _openDirectory();
              },
            ),
            ListTile(
              leading: const Icon(Icons.settings_outlined),
              title: Text(_tr(context, 'Settings')),
              onTap: () {
                Navigator.pop(sheetContext);
                _openSettings(context, widget.user, widget.onLogout);
              },
            ),
            ListTile(
              leading: const Icon(Icons.logout),
              title: Text(_tr(context, 'Log out')),
              onTap: () {
                Navigator.pop(sheetContext);
                widget.onLogout();
              },
            ),
          ],
        ),
      ),
    );
  }

  void _selectTab(int index) {
    setState(() => _selectedTab = index);
    if (index == 1) {
      setState(() => _selectedTab = 0);
      _openAttendance();
    } else if (index == 2) {
      setState(() => _selectedTab = 0);
      _openSessionalMarks();
    } else if (index == 3) {
      setState(() => _selectedTab = 0);
      _openDirectory();
    } else if (index == 4) {
      setState(() => _selectedTab = 0);
      _more();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 4,
        leading: Builder(
          builder: (context) => IconButton(
            tooltip: _tr(context, 'Open menu'),
            icon: const Icon(Icons.menu),
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.user.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              _tr(context, 'Teacher · Campus Barta'),
              style: theme.textTheme.labelSmall?.copyWith(
                color: AppColors.white.withOpacity(.75),
              ),
            ),
          ],
        ),
        actions: [
          ..._homePreferenceActions(context, widget.user, widget.onLogout, widget.onTheme),
          IconButton(
            tooltip: _tr(context, 'Refresh dashboard'),
            onPressed: _routineLoading ? null : _refreshDashboard,
            icon: const Icon(Icons.refresh_rounded),
          ),
          IconButton(
            tooltip: _tr(context, 'Notifications'),
            onPressed: _openTeacherNotifications,
            icon: const Icon(Icons.notifications_none_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      drawer: Drawer(
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                color: AppColors.charcoal,
                padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const CircleAvatar(
                      radius: 28,
                      backgroundColor: AppColors.primary,
                      child: Icon(
                        Icons.school_outlined,
                        color: AppColors.charcoal,
                        size: 30,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      widget.user.name,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: AppColors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      widget.user.email,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.white.withOpacity(.72),
                      ),
                    ),
                  ],
                ),
              ),
              ListTile(
                leading: const Icon(Icons.home_outlined),
                title: Text(_tr(context, 'Home')),
                onTap: () => Navigator.pop(context),
              ),
              ListTile(
                leading: const Icon(Icons.fact_check_outlined),
                title: Text(_tr(context, 'Attendance')),
                onTap: () {
                  Navigator.pop(context);
                  _openAttendance();
                },
              ),
              ListTile(
                leading: const Icon(Icons.upload_file_outlined),
                title: const Text('Marks'),
                onTap: () {
                  Navigator.pop(context);
                  _openSessionalMarks();
                },
              ),
              ListTile(
                leading: const Icon(Icons.contacts_outlined),
                title: Text(_tr(context, 'Directory')),
                onTap: () {
                  Navigator.pop(context);
                  _openDirectory();
                },
              ),
              const Spacer(),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.settings_outlined),
                title: Text(_tr(context, 'Settings')),
                onTap: () {
                  Navigator.pop(context);
                  _openSettings(context, widget.user, widget.onLogout);
                },
              ),
              ListTile(
                leading: const Icon(Icons.logout),
                title: Text(_tr(context, 'Log out')),
                onTap: () {
                  Navigator.pop(context);
                  widget.onLogout();
                },
              ),
            ],
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
          children: [
            Text(
              _tr(context, 'Your teaching space'),
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              _tr(context, 'Manage classes and keep track of your students.'),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppColors.gray,
              ),
            ),
            const SizedBox(height: 18),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      const Icon(Icons.calendar_today_outlined, color: AppColors.primary),
                      const SizedBox(width: 10),
                      Expanded(child: Text("Today's classes",
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800))),
                      IconButton(
                        tooltip: 'Refresh schedule',
                        onPressed: _loadTodayRoutine,
                        icon: const Icon(Icons.refresh),
                      ),
                    ]),
                    if (_routineLoading)
                      const Padding(
                        padding: EdgeInsets.all(12),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (_routineError != null)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.cloud_off_outlined),
                        title: const Text('Could not load today’s classes'),
                        subtitle: Text(_routineError!),
                      )
                    else if (_todayRoutine.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 10),
                        child: Text('No assigned classes scheduled for today.'),
                      )
                    else
                      ..._todayRoutine.map((entry) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const CircleAvatar(
                          backgroundColor: Color(0x1FE8A835),
                          child: Icon(Icons.menu_book_outlined, color: AppColors.charcoal),
                        ),
                        title: Text(entry.courseCode,
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text('${entry.startsAt} – ${entry.endsAt}'
                          '${(entry.room ?? '').isEmpty ? '' : ' • Room ${entry.room}'}'
                          '${(entry.batch).isEmpty ? '' : ' • ${entry.batch}'}'),
                      )),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _TeacherSummaryCard(
                    icon: Icons.groups_outlined,
                    title: _tr(context, 'My classes'),
                    subtitle: _tr(context, 'Assigned courses'),
                    onTap: _openMyClasses,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _TeacherSummaryCard(
                    icon: Icons.fact_check_outlined,
                    title: _tr(context, 'Attendance'),
                    subtitle: _tr(context, 'Take attendance'),
                    onTap: _openAttendance,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Text(
              'Quick access',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 4,
              crossAxisSpacing: 9,
              mainAxisSpacing: 10,
              childAspectRatio: .82,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                _StudentActionTile(
                  icon: Icons.fact_check_outlined,
                  label: _tr(context, 'Attendance'),
                  onTap: _openAttendance,
                ),
                _StudentActionTile(
                  icon: Icons.edit_note_outlined,
                  label: _tr(context, 'Marks'),
                  onTap: _openSessionalMarks,
                ),
                _StudentActionTile(
                  icon: Icons.groups_outlined,
                  label: _tr(context, 'My Classes'),
                  onTap: _openMyClasses,
                ),
                _StudentActionTile(
                  icon: Icons.contacts_outlined,
                  label: _tr(context, 'Directory'),
                  onTap: _openDirectory,
                ),
                _StudentActionTile(
                  icon: Icons.campaign_outlined,
                  label: _tr(context, 'Notices'),
                  onTap: _openNotices,
                ),
                _StudentActionTile(
                  icon: Icons.calendar_month_outlined,
                  label: _tr(context, 'Calendar'),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AcademicCalendarScreen(userRole: 'teacher'))),
                ),
                _StudentActionTile(
                  icon: Icons.notifications_none_outlined,
                  label: _tr(context, 'Assignments'),
                  onTap: _openAssignments,
                ),
                _StudentActionTile(
                  icon: Icons.campaign_outlined,
                  label: _tr(context, 'Updates'),
                  onTap: _openCrAnnouncements,
                ),
                _StudentActionTile(
                  icon: Icons.notifications_active_outlined,
                  label: _tr(context, 'Notifications'),
                  onTap: _openTeacherNotifications,
                ),
                _StudentActionTile(
                  icon: Icons.settings_outlined,
                  label: _tr(context, 'Settings'),
                  onTap: () => _openSettings(context, widget.user, widget.onLogout),
                ),
              ],
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedTab,
        onDestinationSelected: _selectTab,
        destinations: [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: _tr(context, 'Home'),
          ),
          NavigationDestination(
            icon: Icon(Icons.fact_check_outlined),
            selectedIcon: Icon(Icons.fact_check),
            label: _tr(context, 'Attendance'),
          ),
          NavigationDestination(
            icon: Icon(Icons.class_outlined),
            selectedIcon: Icon(Icons.class_rounded),
            label: _tr(context, 'Classes'),
          ),
          NavigationDestination(
            icon: Icon(Icons.contacts_outlined),
            selectedIcon: Icon(Icons.contacts),
            label: _tr(context, 'Directory'),
          ),
          NavigationDestination(
            icon: Icon(Icons.grid_view_outlined),
            selectedIcon: Icon(Icons.grid_view_rounded),
            label: _tr(context, 'More'),
          ),
        ],
      ),
    );
  }
}

class _TeacherSummaryCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _TeacherSummaryCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: AppColors.primary, size: 25),
              const SizedBox(height: 12),
              Text(
                title,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.gray,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

