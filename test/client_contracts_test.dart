import 'package:flutter_test/flutter_test.dart';
import 'package:ilm_loop/services/client_contracts.dart';

void main() {
  group('canonical chat identity', () {
    test('is order-independent and sorts participants to match its ID', () {
      final forward = CanonicalChatIdentity.between('user-z', 'user-a');
      final reverse = CanonicalChatIdentity.between('user-a', 'user-z');

      expect(forward.id, 'user-a_user-z');
      expect(forward.participants, <String>['user-a', 'user-z']);
      expect(reverse.id, forward.id);
      expect(reverse.participants, forward.participants);
    });

    test('rejects empty and self-chat identities', () {
      expect(
        () => CanonicalChatIdentity.between('', 'user-a'),
        throwsArgumentError,
      );
      expect(
        () => CanonicalChatIdentity.between('user-a', 'user-a'),
        throwsArgumentError,
      );
    });
  });

  test('skill exchange document IDs are deterministic companions', () {
    final ids = SkillExchangeDocumentIds.fromExchangeId('AbCdEfGhIjKlMnOpQr12');

    expect(ids.offerId, 'AbCdEfGhIjKlMnOpQr12_offer');
    expect(ids.requestId, 'AbCdEfGhIjKlMnOpQr12_request');
    expect(
      () => SkillExchangeDocumentIds.fromExchangeId('legacy-id'),
      throwsArgumentError,
    );
  });

  group('skill document identity', () {
    test('finds the canonical companion for either skill type', () {
      final offer = SkillDocumentIdentity.fromDocument(
        documentId: 'AbCdEfGhIjKlMnOpQr12_offer',
        exchangeId: 'AbCdEfGhIjKlMnOpQr12',
        type: 'offer',
      );
      final request = SkillDocumentIdentity.fromDocument(
        documentId: 'AbCdEfGhIjKlMnOpQr12_request',
        exchangeId: 'AbCdEfGhIjKlMnOpQr12',
        type: 'request',
      );

      expect(offer.companionDocumentId, request.documentIds.requestId);
      expect(offer.companionType, 'request');
      expect(request.companionDocumentId, offer.documentIds.offerId);
      expect(request.companionType, 'offer');
      expect(
        offer.matchesCompanion(
          documentId: request.documentIds.requestId,
          exchangeId: request.documentIds.exchangeId,
          type: request.type,
        ),
        isTrue,
      );
    });

    test('rejects legacy and mismatched skill identities', () {
      expect(
        () => SkillDocumentIdentity.fromDocument(
          documentId: 'legacy-offer',
          exchangeId: null,
          type: 'offer',
        ),
        throwsArgumentError,
      );
      expect(
        () => SkillDocumentIdentity.fromDocument(
          documentId: 'AbCdEfGhIjKlMnOpQr12_request',
          exchangeId: 'AbCdEfGhIjKlMnOpQr12',
          type: 'offer',
        ),
        throwsArgumentError,
      );
      expect(
        () => SkillDocumentIdentity.fromDocument(
          documentId: 'AbCdEfGhIjKlMnOpQr12_offer',
          exchangeId: 'AbCdEfGhIjKlMnOpQr12',
          type: 'legacy',
        ),
        throwsArgumentError,
      );
    });
  });

  test('review IDs are deterministic for a session and reviewer', () {
    expect(
      deterministicReviewId(
        sessionId: 'session-123',
        reviewerUid: 'reviewer-456',
      ),
      'session-123_reviewer-456',
    );
    expect(
      () => deterministicReviewId(sessionId: '', reviewerUid: 'reviewer'),
      throwsArgumentError,
    );
  });

  test('session time contract rejects earlier times on the same day', () {
    final now = DateTime(2026, 7, 25, 15, 30);

    expect(isSessionTimeInFuture(DateTime(2026, 7, 25, 15), now: now), isFalse);
    expect(isSessionTimeInFuture(now, now: now), isFalse);
    expect(isSessionTimeInFuture(DateTime(2026, 7, 25, 16), now: now), isTrue);
  });

  test('display names never fall back to an email address', () {
    expect(safeDisplayName(null), 'Learner');
    expect(safeDisplayName('   '), 'Learner');
    expect(safeDisplayName('  Aisha Khan  '), 'Aisha Khan');
  });

  test('display-name bounds preserve complete Unicode code points', () {
    final name = '${List<String>.filled(99, 'A').join()}😀Z';
    final boundedName = safeDisplayName(name);

    expect(boundedName.runes.length, 100);
    expect(boundedName.endsWith('😀'), isTrue);
    expect(boundedName.codeUnits.sublist(99), <int>[0xD83D, 0xDE00]);
  });
}
