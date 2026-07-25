import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;

/// Firebase configuration supplied at build time.
///
/// Keeping project credentials out of source control makes a fork safe by
/// default. Pass the values with `--dart-define` when running or building the
/// application. The required variable names are exposed by
/// [requiredEnvironmentVariables].
abstract final class DefaultFirebaseOptions {
  static const String _apiKey = String.fromEnvironment(
    'ILMLOOP_FIREBASE_API_KEY',
  );
  static const String _appId = String.fromEnvironment(
    'ILMLOOP_FIREBASE_APP_ID',
  );
  static const String _messagingSenderId = String.fromEnvironment(
    'ILMLOOP_FIREBASE_MESSAGING_SENDER_ID',
  );
  static const String _projectId = String.fromEnvironment(
    'ILMLOOP_FIREBASE_PROJECT_ID',
  );
  static const String _authDomain = String.fromEnvironment(
    'ILMLOOP_FIREBASE_AUTH_DOMAIN',
  );
  static const String _databaseUrl = String.fromEnvironment(
    'ILMLOOP_FIREBASE_DATABASE_URL',
  );
  static const String _storageBucket = String.fromEnvironment(
    'ILMLOOP_FIREBASE_STORAGE_BUCKET',
  );
  static const String _measurementId = String.fromEnvironment(
    'ILMLOOP_FIREBASE_MEASUREMENT_ID',
  );
  static const String _iosClientId = String.fromEnvironment(
    'ILMLOOP_FIREBASE_IOS_CLIENT_ID',
  );
  static const String _androidClientId = String.fromEnvironment(
    'ILMLOOP_FIREBASE_ANDROID_CLIENT_ID',
  );
  static const String _iosBundleId = String.fromEnvironment(
    'ILMLOOP_FIREBASE_IOS_BUNDLE_ID',
    defaultValue: 'com.muhammadzain.ilmloop',
  );
  static const String _googleClientId = String.fromEnvironment(
    'ILMLOOP_GOOGLE_CLIENT_ID',
  );
  static const String _googleServerClientId = String.fromEnvironment(
    'ILMLOOP_GOOGLE_SERVER_CLIENT_ID',
  );
  static const String _firebaseVapidKey = String.fromEnvironment(
    'ILMLOOP_FIREBASE_VAPID_KEY',
  );

  static const List<String> requiredEnvironmentVariables = <String>[
    'ILMLOOP_FIREBASE_API_KEY',
    'ILMLOOP_FIREBASE_APP_ID',
    'ILMLOOP_FIREBASE_MESSAGING_SENDER_ID',
    'ILMLOOP_FIREBASE_PROJECT_ID',
  ];

  static List<String> get missingEnvironmentVariables {
    final configuredValues = <String, String>{
      'ILMLOOP_FIREBASE_API_KEY': _apiKey,
      'ILMLOOP_FIREBASE_APP_ID': _appId,
      'ILMLOOP_FIREBASE_MESSAGING_SENDER_ID': _messagingSenderId,
      'ILMLOOP_FIREBASE_PROJECT_ID': _projectId,
    };

    return configuredValues.entries
        .where((entry) => entry.value.trim().isEmpty)
        .map((entry) => entry.key)
        .toList(growable: false);
  }

  static bool get isConfigured => missingEnvironmentVariables.isEmpty;

  static String? get databaseUrl => _optional(_databaseUrl);

  static bool get supportsRealtimeDatabase {
    if (kIsWeb) {
      return true;
    }

    return switch (defaultTargetPlatform) {
      TargetPlatform.android ||
      TargetPlatform.iOS ||
      TargetPlatform.macOS => true,
      TargetPlatform.windows ||
      TargetPlatform.linux ||
      TargetPlatform.fuchsia => false,
    };
  }

  static bool get supportsMessaging {
    if (kIsWeb) {
      return true;
    }

    return switch (defaultTargetPlatform) {
      TargetPlatform.android ||
      TargetPlatform.iOS ||
      TargetPlatform.macOS => true,
      TargetPlatform.windows ||
      TargetPlatform.linux ||
      TargetPlatform.fuchsia => false,
    };
  }

  static String? get googleClientId => _optional(_googleClientId);

  static String? get googleServerClientId => _optional(_googleServerClientId);

  static String? get firebaseVapidKey => _optional(_firebaseVapidKey);

  static String? get googleSignInConfigurationIssue {
    if (kIsWeb) {
      return googleClientId == null
          ? 'Google sign-in requires ILMLOOP_GOOGLE_CLIENT_ID.'
          : null;
    }

    return switch (defaultTargetPlatform) {
      TargetPlatform.android when googleServerClientId == null =>
        'Google sign-in on Android requires '
            'ILMLOOP_GOOGLE_SERVER_CLIENT_ID.',
      TargetPlatform.iOS || TargetPlatform.macOS when googleClientId == null =>
        'Google sign-in on Apple platforms requires '
            'ILMLOOP_GOOGLE_CLIENT_ID.',
      TargetPlatform.windows ||
      TargetPlatform.linux ||
      TargetPlatform
          .fuchsia => 'Google sign-in is not available on this platform.',
      _ => null,
    };
  }

  static bool get supportsCurrentPlatform {
    if (kIsWeb) {
      return true;
    }

    return switch (defaultTargetPlatform) {
      TargetPlatform.android ||
      TargetPlatform.iOS ||
      TargetPlatform.macOS ||
      TargetPlatform.windows => true,
      TargetPlatform.linux || TargetPlatform.fuchsia => false,
    };
  }

  static String? get configurationIssue {
    if (!supportsCurrentPlatform) {
      return 'Firebase is not configured for this platform. Use Android, '
          'iOS, macOS, Windows, or web.';
    }

    final missing = missingEnvironmentVariables;
    if (missing.isNotEmpty) {
      return 'Firebase configuration is missing: ${missing.join(', ')}.';
    }

    return null;
  }

  static FirebaseOptions get currentPlatform {
    final issue = configurationIssue;
    if (issue != null) {
      throw StateError(issue);
    }

    return FirebaseOptions(
      apiKey: _apiKey,
      appId: _appId,
      messagingSenderId: _messagingSenderId,
      projectId: _projectId,
      authDomain: _optional(_authDomain),
      databaseURL: databaseUrl,
      storageBucket: _optional(_storageBucket),
      measurementId: _optional(_measurementId),
      iosClientId: _optional(_iosClientId),
      androidClientId: _optional(_androidClientId),
      iosBundleId:
          defaultTargetPlatform == TargetPlatform.iOS ||
                  defaultTargetPlatform == TargetPlatform.macOS
              ? _iosBundleId
              : null,
    );
  }

  static String? _optional(String value) {
    return normalizeOptionalEnvironmentValue(value);
  }

  /// Normalizes an optional build-time value without initializing Firebase.
  static String? normalizeOptionalEnvironmentValue(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}
