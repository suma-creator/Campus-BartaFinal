import 'dart:async';
﻿import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'screens/change_password_screen.dart';
import 'screens/home_screen.dart';
import 'screens/language_selection_screen.dart';
import 'screens/login_screen.dart';
import 'screens/settings_screen.dart';
import 'services/api_client.dart';
import 'services/app_localizations.dart';
import 'services/auth_service.dart';
import 'services/language_controller.dart';
import 'theme/app_theme.dart';
import 'theme/theme_controller.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabaseAnonKey,
    authOptions: const FlutterAuthClientOptions(
      authFlowType: AuthFlowType.implicit,
    ),
  );

  await themeController.load();
  await languageController.load();

  ApiClient.onSessionExpired = () {
    navigatorKey.currentState?.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  };

  runApp(const CampusBartaApp());
}

class CampusBartaApp extends StatefulWidget {
  const CampusBartaApp({super.key});

  @override
  State<CampusBartaApp> createState() => _CampusBartaAppState();
}

class _CampusBartaAppState extends State<CampusBartaApp> {
  StreamSubscription<AuthState>? _authSubscription;

  @override
  void initState() {
    super.initState();
    // Supabase Flutter processes invitation deep links and emits signedIn.
    // Rebuild the app so the restored invited profile opens password setup.
    _authSubscription = Supabase.instance.client.auth.onAuthStateChange.listen(
      (state) {
        if (!mounted) return;
        if (state.event == AuthChangeEvent.signedIn ||
            state.event == AuthChangeEvent.initialSession ||
            state.event == AuthChangeEvent.passwordRecovery) {
          setState(() {});
        }
      },
    );
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: languageController,
      builder: (context, _) {
        return ListenableBuilder(
          listenable: themeController,
          builder: (context, _) {
            return MaterialApp(
              title: 'Campus Barta',
              navigatorKey: navigatorKey,
              debugShowCheckedModeBanner: false,
              builder: (context, child) => Stack(
                fit: StackFit.expand,
                children: [
                  child ?? const SizedBox.shrink(),
                  Positioned(
                    top: MediaQuery.paddingOf(context).top + 4,
                    right: 8,
                    child: const _GlobalPreferencesControls(),
                  ),
                ],
              ),
              theme: AppTheme.light,
              darkTheme: AppTheme.dark,
              themeMode: themeController.mode,
              locale: languageController.locale,
              supportedLocales: const [Locale('en'), Locale('bn')],
              localizationsDelegates: const [
                AppLocalizationsDelegate(),
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: languageController.locale == null
                  ? const LanguageSelectionScreen(isFirstLaunch: true)
                  : FutureBuilder<AppUser?>(
                      future: AuthService.savedUser(),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState != ConnectionState.done) {
                          return const Scaffold(
                            body: Center(child: CircularProgressIndicator()),
                          );
                        }

                        if (snapshot.hasError) {
                          return Scaffold(
                            body: Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.wifi_off, size: 48),
                                    const SizedBox(height: 16),
                                    Text(AppLocalizations.of(context).unableToConnect,
                                        textAlign: TextAlign.center),
                                    const SizedBox(height: 16),
                                    ElevatedButton(
                                      onPressed: () => (context as Element).markNeedsBuild(),
                                      child: Text(AppLocalizations.of(context).retry),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }

                        final user = snapshot.data;
                        if (user == null) return const LoginScreen();
                        return user.mustChangePassword
                            ? ChangePasswordScreen(user: user)
                            : HomeScreen(user: user);
                      },
                    ),
            );
          },
        );
      },
    );
  }
}


class _GlobalPreferencesControls extends StatelessWidget {
  const _GlobalPreferencesControls();

  @override
  Widget build(BuildContext context) {
    final isBangla = languageController.locale?.languageCode == 'bn';
    final isDark = themeController.mode == ThemeMode.dark;
    return Material(
      color: Theme.of(context).colorScheme.surface.withOpacity(.94),
      elevation: 3,
      borderRadius: BorderRadius.circular(22),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextButton(
            onPressed: () => languageController.setLanguage(isBangla ? 'en' : 'bn'),
            style: TextButton.styleFrom(
              minimumSize: const Size(42, 40),
              padding: const EdgeInsets.symmetric(horizontal: 9),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(isBangla ? 'BN' : 'EN',
                style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: () => themeController.setMode(
              isDark ? ThemeMode.light : ThemeMode.dark,
            ),
            icon: Icon(isDark ? Icons.light_mode : Icons.dark_mode, size: 19),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: () => navigatorKey.currentState?.push(
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
            icon: const Icon(Icons.settings_outlined, size: 19),
          ),
        ],
      ),
    );
  }
}

