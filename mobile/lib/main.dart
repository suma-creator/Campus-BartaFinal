import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'screens/change_password_screen.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'services/api_client.dart';
import 'services/app_localizations.dart';
import 'services/auth_service.dart';
import 'services/language_controller.dart';
import 'theme/app_theme.dart';
import 'theme/theme_controller.dart';
import 'widgets/app_logo.dart';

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
  late Future<AppUser?> _initialUser;

  Future<AppUser?> _loadInitialUser() async {
    final userFuture = AuthService.savedUser();
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    return userFuture;
  }

  @override
  void initState() {
    super.initState();
    _initialUser = _loadInitialUser();
    // Supabase Flutter processes invitation deep links and emits signedIn.
    // Rebuild the app so the restored invited profile opens password setup.
    _authSubscription = Supabase.instance.client.auth.onAuthStateChange.listen(
      (state) {
        if (!mounted) return;
        if (state.event == AuthChangeEvent.signedIn ||
            state.event == AuthChangeEvent.initialSession ||
            state.event == AuthChangeEvent.passwordRecovery) {
          setState(() {
            _initialUser = AuthService.savedUser();
          });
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
              builder: (context, child) => child ?? const SizedBox.shrink(),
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
              home: FutureBuilder<AppUser?>(
                      future: _initialUser,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState != ConnectionState.done) {
                          return const Scaffold(
                            body: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  AppLogo(size: 112),
                                  SizedBox(height: 20),
                                  Text('CAMPUS BARTA', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
                                  SizedBox(height: 18),
                                  CircularProgressIndicator(),
                                ],
                              ),
                            ),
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
                                      onPressed: () => setState(() {
                            _initialUser = _loadInitialUser();
                          }),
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

