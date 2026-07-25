import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ilm_loop/services/notification_service.dart';

void main() {
  test('normalizes notification text within Firestore rule limits', () {
    expect(
      NotificationService.normalizeNotificationText('  title  ', 200),
      'title',
    );
    expect(NotificationService.normalizeNotificationText('   ', 200), isNull);

    final emojiText = List<String>.filled(201, '😀').join();
    final clamped = NotificationService.normalizeNotificationText(
      emojiText,
      200,
    );
    expect(clamped?.runes.length, 200);
    expect(clamped, isNot(contains('\uFFFD')));
    expect(
      () => NotificationService.normalizeNotificationText('title', 0),
      throwsArgumentError,
    );
  });

  test('notification API exposes only rule-supported caller methods', () {
    final source =
        File('lib/services/notification_service.dart').readAsStringSync();

    expect(source, contains('static Future<void> _sendNotificationToUser'));
    expect(
      source,
      contains('enum _NotificationType { chat, session, rating }'),
    );
    expect(source, contains('sendChatNotification'));
    expect(source, contains('sendSessionNotification'));
    expect(source, contains('sendRatingNotification'));
    expect(source, isNot(contains('sendSkillNotification')));
    expect(source, isNot(contains('sendMarketplaceNotification')));
    expect(source, isNot(contains('...?data')));
  });

  test('generic sender constructs the exact common payload', () {
    final source =
        File('lib/services/notification_service.dart').readAsStringSync();
    final senderStart = source.indexOf(
      'static Future<void> _sendNotificationToUser',
    );
    final senderEnd = source.indexOf(
      '/// Returns trimmed, rule-bounded notification text',
      senderStart,
    );
    final senderSource = source.substring(senderStart, senderEnd);
    final payloadStart = senderSource.indexOf(
      'final notificationData = <String, Object>{',
    );
    final payloadEnd = senderSource.indexOf('};', payloadStart);
    final commonPayloadSource = senderSource.substring(
      payloadStart,
      payloadEnd,
    );
    final commonKeys = RegExp(
      r"'([^']+)':",
    ).allMatches(commonPayloadSource).map((match) => match.group(1)!);

    expect(
      commonKeys,
      unorderedEquals(<String>[
        'title',
        'body',
        'type',
        'timestamp',
        'senderId',
        'read',
        'relatedId',
      ]),
    );
    expect(senderSource, contains("notificationData['rating'] = rating!;"));
  });
}
