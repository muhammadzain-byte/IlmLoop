import 'package:flutter_test/flutter_test.dart';
import 'package:ilm_loop/firebase_options.dart';

void main() {
  test('normalizes optional Firebase environment values', () {
    expect(
      DefaultFirebaseOptions.normalizeOptionalEnvironmentValue(''),
      isNull,
    );
    expect(
      DefaultFirebaseOptions.normalizeOptionalEnvironmentValue('   '),
      isNull,
    );
    expect(
      DefaultFirebaseOptions.normalizeOptionalEnvironmentValue('  vapid-key  '),
      'vapid-key',
    );
  });

  test('the web VAPID key remains optional for Firebase startup', () {
    expect(
      DefaultFirebaseOptions.requiredEnvironmentVariables,
      isNot(contains('ILMLOOP_FIREBASE_VAPID_KEY')),
    );
  });
}
