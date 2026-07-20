import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'theme/app_theme.dart';
import 'screens/home_page.dart';
import 'screens/welcome_choice_page.dart';
import 'firebase_options.dart';
import 'screens/front-end/profile_and_settings_routes.dart';
import 'storage/app_settings_storage.dart';
import 'widgets/app_loading_overlay.dart';
import 'features/legal/consent_service.dart';
import 'features/legal/user_consent_page.dart';
import 'storage/offline_sync_service.dart';

import 'package:firebase_app_check/firebase_app_check.dart';
import 'debug/run_inference_debug.dart';

Future<void> _activateAppCheck() async {
  if (kDebugMode) {
    return;
  }

  try {
    await FirebaseAppCheck.instance.activate(
      androidProvider: AndroidProvider.playIntegrity,
    );
  } catch (e) {
    debugPrint('App Check activation skipped: $e');
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  await _activateAppCheck();
  unawaited(OfflineSyncService.instance.startAutoSync());

  // In debug builds run an automated on-device inference check and print
  // detailed per-image debug output to the device log.
  // Start the debug runner (do not await) so app continues to initialize.
  runInferenceDebug();

  runApp(const App());
}

class App extends StatefulWidget {
  const App({super.key});

  static _AppState? of(BuildContext context) {
    return context.findAncestorStateOfType<_AppState>();
  }

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  ThemeMode _themeMode = ThemeMode.light;

  @override
  void initState() {
    super.initState();
    _loadThemeMode();
  }

  Future<void> _loadThemeMode() async {
    final stored = await AppSettingsStorage.instance.getThemeMode();
    if (!mounted) return;
    setState(() {
      _themeMode = _themeModeFromString(stored);
    });
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    setState(() {
      _themeMode = mode;
    });
    await AppSettingsStorage.instance.setThemeMode(_themeModeToString(mode));
  }

  ThemeMode _themeModeFromString(String? value) {
    switch (value) {
      case 'dark':
        return ThemeMode.dark;
      case 'light':
      default:
        return ThemeMode.light;
    }
  }

  String _themeModeToString(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.dark:
        return 'dark';
      case ThemeMode.light:
      case ThemeMode.system:
        return 'light';
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Corn Leaf Disease Detection',
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: _themeMode,
      home: const AuthWrapper(),
      routes: ProfileAndSettingsRoutes.routes,
      debugShowCheckedModeBanner: false,
    );
  }
}

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  bool _hasCheckedConsent = false;
  bool _hasAcceptedConsent = false;

  @override
  void initState() {
    super.initState();
    _loadConsentStatus();
  }

  Future<void> _loadConsentStatus() async {
    final accepted = await ConsentService.instance.hasAcceptedConsent();
    if (!mounted) return;
    setState(() {
      _hasAcceptedConsent = accepted;
      _hasCheckedConsent = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (!_hasCheckedConsent) {
          return const AppLoadingScreen(message: 'Checking session...');
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const AppLoadingScreen(message: 'Checking session...');
        }
        if (snapshot.hasError) {
          return const Scaffold(
            body: Center(child: Text('Error loading auth state')),
          );
        }
        if (snapshot.hasData) {
          return const HomePage();
        }
        if (_hasAcceptedConsent) {
          return const WelcomeChoicePage();
        }
        return const UserConsentPage();
      },
    );
  }
}
