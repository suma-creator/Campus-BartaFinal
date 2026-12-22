import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'services/push_notification_service.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'screens/change_password_screen.dart';
import 'screens/home_screen.dart';
import 'screens/student_assignments_screen.dart';
import 'screens/student_notifications_screen.dart';
import 'screens/notice_board_screen.dart';
import 'screens/cr_announcements_screen.dart';
import 'screens/login_screen.dart';
import 'services/api_client.dart';
import 'services/app_localizations.dart';
import 'services/auth_service.dart';
import 'services/language_controller.dart';
import 'theme/app_theme.dart';
import 'theme/theme_controller.dart';
import 'widgets/brand_splash_screen.dart';
import 'widgets/app_loading_screen.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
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
  bool _splashFinished = false;
  bool _supabaseReady = false;

  Future<AppUser?> _loadInitialUser() async {
    final user = await AuthService.savedUser();
    if (user != null) {
      unawaited(PushNotificationService.registerIfPermissionGranted());
    }
    return user;
  }

  Future<AppUser?> _initializeAndLoadUser() async {
    // Start the UI before network-backed SDK initialization so the branded
    // splash is visible immediately, even on a cold app launch.
    try {
      if (Firebase.apps.isEmpty) await Firebase.initializeApp();
      try {
        await PushNotificationService.initialize();
      } catch (error, stack) {
        debugPrint('Push notification initialization failed: $error');
        debugPrintStack(stackTrace: stack);
      }
    } catch (error, stack) {
      debugPrint('Firebase initialization failed: $error');
      debugPrintStack(stackTrace: stack);
    }

    if (!_supabaseReady) {
      await Supabase.initialize(
        url: supabaseUrl,
        publishableKey: supabaseAnonKey,
        authOptions: const FlutterAuthClientOptions(
          authFlowType: AuthFlowType.implicit,
        ),
      );
      _supabaseReady = true;
    }
    await themeController.load();
    await languageController.load();

    ApiClient.onSessionExpired = () {
      navigatorKey.currentState?.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    };

    PushNotificationService.onNotificationTap = _handleNotificationTap;
    unawaited(PushNotificationService.handleInitialMessage());

    await _authSubscription?.cancel();
    _authSubscription = Supabase.instance.client.auth.onAuthStateChange.listen(
      (state) {
        final hasSession =
            Supabase.instance.client.auth.currentSession != null;
        if (hasSession &&
            (state.event == AuthChangeEvent.signedIn ||
                state.event == AuthChangeEvent.initialSession)) {
          unawaited(PushNotificationService.requestPermissionAndRegister());
        }
        if (!mounted) return;
        if (state.event == AuthChangeEvent.passwordRecovery) {
          setState(() {
            _initialUser = AuthService.savedUser();
          });
        }
      },
    );

    return _loadInitialUser();
  }

  @override
  void initState() {
    super.initState();
    _initialUser = _initializeAndLoadUser();
    Future<void>.delayed(const Duration(seconds: 5)).then((_) {
      if (mounted) setState(() => _splashFinished = true);
    });
  }

  void _handleNotificationTap(Map<String, dynamic> data) {
    final screen = data['screen']?.toString();
    final Widget page = switch (screen) {
      'assignments' => const StudentAssignmentsScreen(),
      'notices' => const NoticeBoardScreen(isAdmin: false),
      'class_updates' => const CrAnnouncementsScreen(userRole: 'student'),
      _ => const StudentNotificationsScreen(),
    };
    navigatorKey.currentState?.push(MaterialPageRoute(builder: (_) => page));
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
              home: !_splashFinished
                  ? const CstuSplashScreen()
                  : FutureBuilder<AppUser?>(
                      future: _initialUser,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState != ConnectionState.done) {
                          return const AppLoadingScreen();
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
                                    Text(
                                      AppLocalizations.of(context).unableToConnect,
                                      textAlign: TextAlign.center,
                                    ),
                                    const SizedBox(height: 16),
                                    ElevatedButton(
                                      onPressed: () => setState(() {
                                        _initialUser = _initializeAndLoadUser();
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

class _StartupErrorScreen extends StatelessWidget {
  const _StartupErrorScreen({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFFBF2),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off, size: 56, color: Color(0xFFE8A835)),
                const SizedBox(height: 16),
                const Text(
                  'Campus Barta could not connect',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Please check your internet connection and try again. If the problem continues, contact the project administrator.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                SelectableText(message, textAlign: TextAlign.center),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
