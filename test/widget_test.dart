import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ilm_loop/firebase_options.dart';
import 'package:ilm_loop/main.dart';

void main() {
  test('documents the required Firebase build variables', () {
    expect(
      DefaultFirebaseOptions.requiredEnvironmentVariables,
      containsAll(<String>[
        'ILMLOOP_FIREBASE_API_KEY',
        'ILMLOOP_FIREBASE_APP_ID',
        'ILMLOOP_FIREBASE_MESSAGING_SENDER_ID',
        'ILMLOOP_FIREBASE_PROJECT_ID',
      ]),
    );
  });

  test('Firestore rules do not contain a global allow-all policy', () {
    final rules = File('firestore.rules').readAsStringSync();

    final insecurePolicy = <String>['allow read, write:', 'if true'].join(' ');
    expect(rules, isNot(contains(insecurePolicy)));
    expect(rules, contains('request.auth != null'));
    expect(rules, contains('match /{document=**}'));
    expect(rules, contains('allow read, write: if false'));
  });

  test('the home route remains behind the authentication wrapper', () {
    final source = File('lib/main.dart').readAsStringSync();

    expect(source, contains("'/home': (context) => const AuthWrapper()"));
    expect(
      source,
      isNot(contains("'/home': (context) => const ProfessionalHomeScreen()")),
    );
  });

  testWidgets('shows a safe setup state when Firebase is unavailable', (
    tester,
  ) async {
    await tester.pumpWidget(
      const IlmLoopApp(
        startup: FirebaseStartup.unavailable('Test configuration is missing.'),
      ),
    );

    expect(find.text('Connect IlmLoop to Firebase'), findsOneWidget);
    expect(find.text('Test configuration is missing.'), findsOneWidget);
    expect(find.byKey(const Key('firebase-setup-message')), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('setup guidance remains usable on a compact screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const IlmLoopApp(
        startup: FirebaseStartup.unavailable('Configuration required.'),
      ),
    );

    expect(find.text('Connect IlmLoop to Firebase'), findsOneWidget);
    expect(find.byType(SingleChildScrollView), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
