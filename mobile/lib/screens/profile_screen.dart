import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/app_localizations.dart';
import '../theme/app_colors.dart';
import 'language_selection_screen.dart';

/// Role-aware profile presentation. Profile editing is currently UI-only;
/// persistence will be connected when the profile update API is available.
class ProfileScreen extends StatefulWidget {
  final AppUser user;
  const ProfileScreen({super.key, required this.user});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _editing = false;
  late final TextEditingController _name;
  late final TextEditingController _email;
  late final TextEditingController _phone;
  late final TextEditingController _designation;
  late final TextEditingController _officeRoom;
  late final TextEditingController _education;
  late final TextEditingController _research;
  late final TextEditingController _officeHours;

  bool get _isTeacher => widget.user.role == 'teacher';
  bool get _isStudent => widget.user.role == 'student';

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.user.name);
    _email = TextEditingController(text: widget.user.email);
    _phone = TextEditingController();
    _designation = TextEditingController();
    _officeRoom = TextEditingController();
    _education = TextEditingController();
    _research = TextEditingController();
    _officeHours = TextEditingController();
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _designation.dispose();
    _officeRoom.dispose();
    _education.dispose();
    _research.dispose();
    _officeHours.dispose();
    super.dispose();
  }

  String get _roleLabel => _isTeacher ? 'Teacher' : _isStudent ? 'Student' : 'Administrator';

  Widget _field(String label, TextEditingController controller, {bool enabled = true, int lines = 1}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        controller: controller,
        enabled: _editing && enabled,
        maxLines: lines,
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(.35),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(13),
            borderSide: BorderSide(color: Theme.of(context).dividerColor),
          ),
        ),
      ),
    );
  }

  Widget _section(String title, List<Widget> children) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 16),
          ...children,
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = AppLocalizations.of(context);
    final initials = widget.user.name.trim().isEmpty
        ? 'CB'
        : widget.user.name.trim().split(RegExp(r'\s+')).take(2).map((p) => p[0]).join().toUpperCase();

    return Scaffold(
      appBar: AppBar(
        title: Text(strings.profile),
        actions: [
          TextButton.icon(
            onPressed: () {
              if (_editing) {
                setState(() => _editing = false);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Profile UI saved locally for this session. Server sync is not connected yet.')),
                );
              } else {
                setState(() => _editing = true);
              }
            },
            icon: Icon(_editing ? Icons.check_rounded : Icons.edit_outlined),
            label: Text(_editing ? 'Done' : 'Edit'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(color: AppColors.charcoal, borderRadius: BorderRadius.circular(22)),
            child: Column(children: [
              CircleAvatar(
                radius: 42,
                backgroundColor: AppColors.primary,
                child: Text(initials, style: const TextStyle(color: AppColors.charcoal, fontSize: 25, fontWeight: FontWeight.w900)),
              ),
              const SizedBox(height: 12),
              Text(widget.user.name, textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge?.copyWith(color: AppColors.white, fontWeight: FontWeight.w800)),
              const SizedBox(height: 5),
              Text(widget.user.email, textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(color: AppColors.white.withOpacity(.75))),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
                decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(30)),
                child: Text(_roleLabel, style: const TextStyle(color: AppColors.charcoal, fontWeight: FontWeight.w800)),
              ),
            ]),
          ),
          const SizedBox(height: 18),
          Card(
            margin: const EdgeInsets.only(bottom: 16),
            child: ListTile(
              leading: const Icon(Icons.translate),
              title: Text(strings.language),
              subtitle: Text(strings.changeLanguage),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const LanguageSelectionScreen()),
              ),
            ),
          ),
          _section('Personal information', [
            _field('Full name', _name),
            _field('University email', _email, enabled: false),
            _field('Phone number', _phone),
          ]),
          if (_isStudent)
            _section('Academic information', [
              _readOnlyInfo('Student ID', widget.user.loginId ?? 'Not available'),
              _readOnlyInfo('Department ID', widget.user.departmentId ?? 'Not available'),
              _readOnlyInfo('Batch / Session', widget.user.batch ?? 'Not available'),
              _readOnlyInfo('Current semester', widget.user.currentSemester?.toString() ?? 'Not available'),
              _readOnlyInfo('Section', widget.user.section ?? 'Not available'),
            ]),
          if (_isTeacher)
            _section('Professional information', [
              _field('Designation', _designation),
              _field('Office room', _officeRoom),
              _field('Education', _education, lines: 2),
              _field('Research interests', _research, lines: 3),
              _field('Office hours', _officeHours),
            ]),
          if (!_isStudent && !_isTeacher)
            _section('Account information', [
              _readOnlyInfo('Account ID', widget.user.id),
              _readOnlyInfo('Access level', _roleLabel),
            ]),
          if (_editing)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                'Note: Profile changes are currently a UI preview. They are not uploaded to the server.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(color: AppColors.gray),
              ),
            ),
        ],
      ),
    );
  }

  Widget _readOnlyInfo(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 13),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: AppColors.gray)),
      const SizedBox(height: 4),
      Text(value, style: Theme.of(context).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
    ]),
  );
}
