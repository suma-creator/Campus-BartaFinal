
import 'dart:async';
import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/app_localizations.dart';
import '../theme/app_colors.dart';
import '../theme/theme_controller.dart';
import '../widgets/app_logo.dart';
import 'home_screen.dart';
import 'change_password_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _identifier = TextEditingController();
  final _password = TextEditingController();

  bool _loading = false;
  bool _sendingReset = false;
  bool _obscurePassword = true;

  String? _error;
  String? _statusMessage;

  Timer? _wakeUpTimer;

  Future<void> _login() async {
    if (_identifier.text.trim().isEmpty || _password.text.isEmpty) {
      setState(() {
        _error =
            'Please enter your Student ID or Email and Password.';
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
      _statusMessage = AppLocalizations.of(context).connecting;
    });

    _wakeUpTimer?.cancel();

    _wakeUpTimer = Timer(const Duration(seconds: 5), () {
      if (mounted && _loading) {
        setState(() {
          _statusMessage =
              AppLocalizations.of(context).wakingServer;
        });
      }
    });

    try {
      final user = await AuthService.login(
        _identifier.text.trim(),
        _password.text,
      );

      if (!mounted) return;

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => user.mustChangePassword
              ? ChangePasswordScreen(user: user)
              : HomeScreen(user: user),
        ),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString();
      });
    } finally {
      _wakeUpTimer?.cancel();

      if (mounted) {
        setState(() {
          _loading = false;
          _statusMessage = null;
        });
      }
    }
  }

  Future<void> _forgotPassword() async {
    final identifier = _identifier.text.trim();

    if (identifier.isEmpty) {
      setState(() {
        _error =
            'Enter your registered Login ID or university email.';
      });
      return;
    }

    setState(() {
      _sendingReset = true;
      _error = null;
      _statusMessage = null;
    });

    try {
      await AuthService.sendPasswordResetEmail(identifier);

      if (!mounted) return;

      setState(() {
        _statusMessage =
            AppLocalizations.of(context).recoverySent;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          _sendingReset = false;
        });
      }
    }
  }

  void _toggleTheme() {
    final isDark =
        Theme.of(context).brightness == Brightness.dark;

    themeController.setMode(
      isDark ? ThemeMode.light : ThemeMode.dark,
    );
  }

  @override
  void dispose() {
    _wakeUpTimer?.cancel();
    _identifier.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = AppLocalizations.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Align(
              alignment: Alignment.topCenter,
              child: Container(
                height: 230,
                decoration: const BoxDecoration(
                  color: AppColors.charcoal,
                  borderRadius: BorderRadius.vertical(
                    bottom: Radius.circular(34),
                  ),
                ),
              ),
            ),

            Positioned(
              top: 4,
              right: 8,
              child: IconButton(
                tooltip: strings.changeTheme,
                onPressed: _toggleTheme,
                color: AppColors.white,
                icon: Icon(
                  isDark
                      ? Icons.light_mode_outlined
                      : Icons.dark_mode_outlined,
                ),
              ),
            ),

            Center(
              child: SingleChildScrollView(
                padding:
                    const EdgeInsets.fromLTRB(22, 36, 22, 28),
                child: ConstrainedBox(
                  constraints:
                      const BoxConstraints(maxWidth: 440),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const AppLogo(size: 94),

                      const SizedBox(height: 14),

                      const Text(
                        'Campus Barta',
                        style: TextStyle(
                          color: AppColors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          letterSpacing: .2,
                        ),
                      ),

                      const SizedBox(height: 5),

                      Text(
                        'Your campus, connected.',
                        style: TextStyle(
                          color: AppColors.white.withOpacity(.76),
                          fontSize: 14,
                        ),
                      ),

                      const SizedBox(height: 34),

                      Card(
                        elevation: 2,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(
                            20, 24, 20, 22,
                          ),
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                strings.welcomeBack,
                                style: theme.textTheme.headlineSmall
                                    ?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),

                              const SizedBox(height: 5),

                              Text(
                                strings.signInSubtitle,
                                style: theme.textTheme.bodyMedium
                                    ?.copyWith(
                                  color: AppColors.gray,
                                ),
                              ),

                              const SizedBox(height: 24),

                              // Student ID or Email
                              TextField(
                                controller: _identifier,
                                keyboardType: TextInputType.text,
                                textInputAction:
                                    TextInputAction.next,
                                autocorrect: false,
                                decoration: const InputDecoration(
                                  labelText: 'University ID / Email',
                                  hintText:
                                      'Enter your University ID or Email',
                                  prefixIcon: Icon(
                                    Icons.person_outline,
                                  ),
                                ),
                              ),

                              const SizedBox(height: 16),

                              // Password
                              TextField(
                                controller: _password,
                                obscureText: _obscurePassword,
                                textInputAction:
                                    TextInputAction.done,
                                onSubmitted: (_) =>
                                    _loading ? null : _login(),
                                decoration: InputDecoration(
                                  labelText: strings.password,
                                  prefixIcon: const Icon(
                                    Icons.lock_outline,
                                  ),
                                  suffixIcon: IconButton(
                                    tooltip: _obscurePassword
                                        ? strings.showPassword
                                        : strings.hidePassword,
                                    onPressed: () {
                                      setState(() {
                                        _obscurePassword =
                                            !_obscurePassword;
                                      });
                                    },
                                    icon: Icon(
                                      _obscurePassword
                                          ? Icons.visibility_outlined
                                          : Icons
                                              .visibility_off_outlined,
                                    ),
                                  ),
                                ),
                              ),

                              // Forgot Password
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed:
                                      (_loading || _sendingReset)
                                          ? null
                                          : _forgotPassword,
                                  child: _sendingReset
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child:
                                              CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : Text(
                                          strings.forgotPassword,
                                        ),
                                ),
                              ),

                              // Error Message
                              if (_error != null) ...[
                                const SizedBox(height: 4),

                                Container(
                                  padding:
                                      const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: theme
                                        .colorScheme.error
                                        .withOpacity(.08),
                                    borderRadius:
                                        BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    _error!,
                                    style: TextStyle(
                                      color:
                                          theme.colorScheme.error,
                                    ),
                                  ),
                                ),
                              ],

                              // Status Message
                              if (_statusMessage != null) ...[
                                const SizedBox(height: 8),

                                Text(
                                  _statusMessage!,
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodySmall
                                      ?.copyWith(
                                    color:
                                        theme.colorScheme.primary,
                                  ),
                                ),
                              ],

                              const SizedBox(height: 14),

                              // Login Button
                              SizedBox(
                                height: 52,
                                child: ElevatedButton(
                                  onPressed:
                                      _loading ? null : _login,
                                  child: _loading
                                      ? const SizedBox(
                                          width: 22,
                                          height: 22,
                                          child:
                                              CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Text(strings.login),
                                            const SizedBox(width: 8),
                                            const Icon(
                                              Icons
                                                  .arrow_forward_rounded,
                                            ),
                                          ],
                                        ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 18),

                      Text(
                        'Chandpur Science and Technology University',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: isDark
                              ? AppColors.darkSecondaryText
                              : AppColors.gray,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
