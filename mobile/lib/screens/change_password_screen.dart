import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/app_localizations.dart';
import '../theme/app_colors.dart';
import 'home_screen.dart';
import 'login_screen.dart';

class ChangePasswordScreen extends StatefulWidget {
  final AppUser user;
  const ChangePasswordScreen({super.key, required this.user});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscure = true;
  bool _saving = false;
  String? _error;

  Future<void> _submit() async {
    final password = _password.text;
    if (password.length < 8) {
      setState(() => _error = AppLocalizations.of(context).passwordTooShort);
      return;
    }
    if (password != _confirm.text) {
      setState(() => _error = AppLocalizations.of(context).passwordsMismatch);
      return;
    }
    setState(() { _saving = true; _error = null; });
    try {
      final user = widget.user.status == 'invited'
          ? await AuthService.completeInvitation(password)
          : await AuthService.changePassword(password);
      if (!mounted) return;
      if (user.mustChangePassword) {
        setState(() => _error = AppLocalizations.of(context).passwordUpdateUnconfirmed);
        return;
      }
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => HomeScreen(user: user)),
        (route) => false,
      );
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _logout() async {
    await AuthService.logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  @override
  void dispose() { _password.dispose(); _confirm.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = AppLocalizations.of(context);
    return PopScope(
      canPop: false,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: Text(strings.secureAccount),
          actions: [IconButton(tooltip: strings.logout, onPressed: _saving ? null : _logout, icon: const Icon(Icons.logout))],
        ),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Icon(Icons.lock_reset_outlined, size: 52, color: AppColors.primary),
                      const SizedBox(height: 16),
                      Text(strings.changeTemporaryPassword, textAlign: TextAlign.center, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 8),
                      Text(strings.isBangla ? 'স্বাগতম, ${widget.user.name}। অ্যাকাউন্টের নিরাপত্তার জন্য Campus Barta ব্যবহারের আগে একটি নতুন পাসওয়ার্ড তৈরি করুন।' : 'Welcome, ${widget.user.name}. For account security, create a new password before using Campus Barta.', textAlign: TextAlign.center, style: theme.textTheme.bodyMedium),
                      const SizedBox(height: 22),
                      TextField(controller: _password, obscureText: _obscure, decoration: InputDecoration(labelText: strings.newPassword, prefixIcon: const Icon(Icons.lock_outline), suffixIcon: IconButton(onPressed: () => setState(() => _obscure = !_obscure), icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined)))),
                      const SizedBox(height: 14),
                      TextField(controller: _confirm, obscureText: _obscure, onSubmitted: (_) => _saving ? null : _submit(), decoration: InputDecoration(labelText: strings.confirmNewPassword, prefixIcon: Icon(Icons.lock_reset_outlined))),
                      const SizedBox(height: 8),
                      Text(strings.passwordMinLength, style: theme.textTheme.bodySmall?.copyWith(color: AppColors.gray)),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
                      ],
                      const SizedBox(height: 20),
                      SizedBox(height: 50, child: FilledButton(onPressed: _saving ? null : _submit, child: _saving ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : Text(strings.changePasswordContinue))),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
