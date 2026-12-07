import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/app_localizations.dart';
import '../services/language_controller.dart';
import '../theme/app_colors.dart';
import '../theme/theme_controller.dart';
import 'change_password_screen.dart';
import 'language_selection_screen.dart';
import 'profile_screen.dart';

class SettingsScreen extends StatelessWidget {
  final AppUser user;
  final VoidCallback onLogout;

  const SettingsScreen({
    super.key,
    required this.user,
    required this.onLogout,
  });

  Future<void> _chooseTheme(BuildContext context) async {
    final isBangla = AppLocalizations.of(context).isBangla;
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(isBangla ? 'থিম নির্বাচন' : 'Choose theme',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              for (final mode in ThemeMode.values)
                RadioListTile<ThemeMode>(
                  value: mode,
                  groupValue: themeController.mode,
                  title: Text(mode == ThemeMode.system
                      ? (isBangla ? 'সিস্টেম' : 'System')
                      : mode == ThemeMode.light
                          ? (isBangla ? 'লাইট' : 'Light')
                          : (isBangla ? 'ডার্ক' : 'Dark')),
                  onChanged: (value) {
                    if (value != null) themeController.setMode(value);
                    Navigator.pop(sheetContext);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final isBangla = AppLocalizations.of(context).isBangla;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(isBangla ? 'লগআউট করবেন?' : 'Log out?'),
        content: Text(isBangla
            ? 'আবার প্রবেশ করতে আপনাকে লগইন করতে হবে।'
            : 'You will need to sign in again.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(isBangla ? 'বাতিল' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(isBangla ? 'লগআউট' : 'Log out'),
          ),
        ],
      ),
    );
    if (confirmed == true) onLogout();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final isBangla = strings.isBangla;
    final theme = Theme.of(context);
    final languageName = isBangla ? 'বাংলা' : 'English';
    final themeName = themeController.mode == ThemeMode.system
        ? (isBangla ? 'সিস্টেম' : 'System')
        : themeController.mode == ThemeMode.dark
            ? (isBangla ? 'ডার্ক' : 'Dark')
            : (isBangla ? 'লাইট' : 'Light');

    return Scaffold(
      appBar: AppBar(title: Text(strings.settings)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
        children: [
          _sectionTitle(isBangla ? 'অ্যাকাউন্ট' : 'ACCOUNT', theme),
          _settingsTile(
            context,
            icon: Icons.person_outline,
            title: strings.profile,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => ProfileScreen(user: user),
            )),
          ),
          _settingsTile(
            context,
            icon: Icons.lock_outline,
            title: isBangla ? 'পাসওয়ার্ড পরিবর্তন' : 'Change password',
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => ChangePasswordScreen(user: user),
            )),
          ),
          const SizedBox(height: 22),
          _sectionTitle(isBangla ? 'পছন্দসমূহ' : 'PREFERENCES', theme),
          _settingsTile(
            context,
            icon: Icons.language,
            title: strings.language,
            subtitle: languageName,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => LanguageSelectionScreen(
                onComplete: () => Navigator.of(context).pop(),
              ),
            )),
          ),
          _settingsTile(
            context,
            icon: themeController.mode == ThemeMode.dark
                ? Icons.dark_mode_outlined
                : Icons.light_mode_outlined,
            title: isBangla ? 'থিম' : 'Theme',
            subtitle: themeName,
            onTap: () => _chooseTheme(context),
          ),
          const SizedBox(height: 22),
          _settingsTile(
            context,
            icon: Icons.logout,
            title: isBangla ? 'লগআউট' : 'Log out',
            onTap: () => _confirmLogout(context),
            danger: true,
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title, ThemeData theme) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(title,
            style: theme.textTheme.labelLarge?.copyWith(
              color: AppColors.gray,
              fontWeight: FontWeight.w800,
              letterSpacing: .5,
            )),
      );

  Widget _settingsTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    String? subtitle,
    required VoidCallback onTap,
    bool danger = false,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: Icon(icon, color: danger ? Theme.of(context).colorScheme.error : null),
        title: Text(title,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: danger ? Theme.of(context).colorScheme.error : null,
            )),
        subtitle: subtitle == null ? null : Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}
