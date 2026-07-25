import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'firebase_options.dart';
import 'firebase_setup_screen.dart';
import 'forgot_password_screen.dart';
import 'onboarding_screen.dart';
import 'professional_home_screen.dart';
import 'professional_login_screen.dart';
import 'services/notification_service.dart';
import 'services/presence_service.dart';
import 'splash_screen.dart';
import 'theme/app_theme.dart';
import 'welcome_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final startup = await initializeFirebaseServices();
  runApp(IlmLoopApp(startup: startup));
}

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (!DefaultFirebaseOptions.isConfigured ||
      !DefaultFirebaseOptions.supportsCurrentPlatform) {
    return;
  }

  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }
}

@immutable
class FirebaseStartup {
  const FirebaseStartup.ready() : isReady = true, message = null;

  const FirebaseStartup.unavailable(this.message) : isReady = false;

  final bool isReady;
  final String? message;
}

Future<FirebaseStartup> initializeFirebaseServices() async {
  final configurationIssue = DefaultFirebaseOptions.configurationIssue;
  if (configurationIssue != null) {
    return FirebaseStartup.unavailable(configurationIssue);
  }

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    if (DefaultFirebaseOptions.supportsMessaging) {
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
      await NotificationService.initialize();
    }
    await PresenceService.initialize();
    return const FirebaseStartup.ready();
  } catch (_) {
    return const FirebaseStartup.unavailable(
      'Firebase could not start. Check your project values, enabled services, '
      'and network connection, then try again.',
    );
  }
}

class IlmLoopApp extends StatelessWidget {
  const IlmLoopApp({
    super.key,
    this.startup = const FirebaseStartup.unavailable(
      'Firebase configuration has not been supplied.',
    ),
  });

  final FirebaseStartup startup;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'IlmLoop',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      initialRoute: '/',
      routes: {
        '/':
            (context) =>
                startup.isReady
                    ? const WelcomeScreen()
                    : FirebaseSetupScreen(
                      message:
                          startup.message ??
                          'Firebase configuration is unavailable.',
                    ),
        '/auth': (context) => const AuthWrapper(),
        '/splash': (context) => const SplashScreen(),
        '/onboarding': (context) => const OnboardingScreen(),
        '/login': (context) => const ProfessionalLoginScreen(),
        '/forgot-password': (context) => const ForgotPasswordScreen(),
        '/home': (context) => const AuthWrapper(),
      },
    );
  }
}

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  Future<bool> _hasSeenOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('has_seen_onboarding') ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasError) {
          return const Scaffold(
            body: Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Authentication is temporarily unavailable. Please restart '
                  'the app and try again.',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          );
        }

        if (snapshot.hasData) {
          return const ProfessionalHomeScreen();
        }

        return FutureBuilder<bool>(
          future: _hasSeenOnboarding(),
          builder: (context, onboardingSnapshot) {
            if (onboardingSnapshot.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }

            if (onboardingSnapshot.data == true) {
              return const ProfessionalLoginScreen();
            }

            return const OnboardingScreen();
          },
        );
      },
    );
  }
}
