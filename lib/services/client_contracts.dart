class CanonicalChatIdentity {
  CanonicalChatIdentity._(this.id, this.participants);

  factory CanonicalChatIdentity.between(String firstUid, String secondUid) {
    if (firstUid.isEmpty || secondUid.isEmpty) {
      throw ArgumentError('Chat participants must have non-empty UIDs.');
    }
    if (firstUid == secondUid) {
      throw ArgumentError('A chat requires two different participants.');
    }

    final participants = <String>[firstUid, secondUid]..sort();
    return CanonicalChatIdentity._(
      '${participants[0]}_${participants[1]}',
      List<String>.unmodifiable(participants),
    );
  }

  final String id;
  final List<String> participants;
}

class SkillExchangeDocumentIds {
  SkillExchangeDocumentIds._(this.exchangeId);

  factory SkillExchangeDocumentIds.fromExchangeId(String exchangeId) {
    if (!RegExp(r'^[A-Za-z0-9]{20}$').hasMatch(exchangeId)) {
      throw ArgumentError('The exchange ID is not a valid Firestore ID.');
    }
    return SkillExchangeDocumentIds._(exchangeId);
  }

  final String exchangeId;

  String get offerId => '${exchangeId}_offer';
  String get requestId => '${exchangeId}_request';
}

class SkillDocumentIdentity {
  SkillDocumentIdentity._({required this.documentIds, required this.type});

  factory SkillDocumentIdentity.fromDocument({
    required String documentId,
    required Object? exchangeId,
    required Object? type,
  }) {
    if (exchangeId is! String) {
      throw ArgumentError('A canonical exchange ID is required.');
    }
    if (type != 'offer' && type != 'request') {
      throw ArgumentError('The skill type must be offer or request.');
    }

    final documentIds = SkillExchangeDocumentIds.fromExchangeId(exchangeId);
    final expectedDocumentId =
        type == 'offer' ? documentIds.offerId : documentIds.requestId;
    if (documentId != expectedDocumentId) {
      throw ArgumentError('The skill document ID does not match its identity.');
    }

    return SkillDocumentIdentity._(
      documentIds: documentIds,
      type: type as String,
    );
  }

  final SkillExchangeDocumentIds documentIds;
  final String type;

  String get companionType => type == 'offer' ? 'request' : 'offer';

  String get companionDocumentId =>
      type == 'offer' ? documentIds.requestId : documentIds.offerId;

  bool matchesCompanion({
    required String documentId,
    required Object? exchangeId,
    required Object? type,
  }) {
    return documentId == companionDocumentId &&
        exchangeId == documentIds.exchangeId &&
        type == companionType;
  }
}

String deterministicReviewId({
  required String sessionId,
  required String reviewerUid,
}) {
  if (sessionId.isEmpty || reviewerUid.isEmpty) {
    throw ArgumentError('Session and reviewer IDs are required.');
  }
  return '${sessionId}_$reviewerUid';
}

bool isSessionTimeInFuture(DateTime scheduledAt, {DateTime? now}) {
  return scheduledAt.isAfter(now ?? DateTime.now());
}

String safeDisplayName(String? displayName) {
  final normalized = displayName?.trim() ?? '';
  if (normalized.isEmpty) {
    return 'Learner';
  }
  return String.fromCharCodes(normalized.runes.take(100));
}
