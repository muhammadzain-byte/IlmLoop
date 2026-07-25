import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'managed_stream_cache.dart';

typedef _DocumentSnapshotStream = Stream<QuerySnapshot<Map<String, dynamic>>>;

class FirestoreStreamService {
  static final FirestoreStreamService _instance =
      FirestoreStreamService._internal();

  factory FirestoreStreamService() => _instance;

  FirestoreStreamService._internal() {
    _activeAuthUserId = _auth.currentUser?.uid;
    _authSubscription = _auth.authStateChanges().listen(_handleAuthState);
  }

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final ManagedStreamCache<QuerySnapshot<Map<String, dynamic>>> _cache =
      ManagedStreamCache<QuerySnapshot<Map<String, dynamic>>>();

  StreamSubscription<User?>? _authSubscription;
  String? _activeAuthUserId;

  Stream<QuerySnapshot<Map<String, dynamic>>> getSkillsStream(
    String streamId, {
    String? type,
    String? userId,
    bool excludeCurrentUser = false,
  }) {
    final authUserId = _synchronizeAuthScope();
    if (authUserId == null) {
      return _authenticationError('Sign in to view skills.');
    }

    final key = buildFirestoreStreamCacheKey(
      kind: 'skills',
      streamId: streamId,
      authUserId: authUserId,
      parameters: <String, Object?>{
        'type': type,
        'ownerUserId': userId,
        'excludeCurrentUser': excludeCurrentUser,
      },
    );

    return _cache.getOrCreate(
      key: key,
      kind: 'skills',
      streamId: streamId,
      authUserId: authUserId,
      userScoped: true,
      sourceFactory: () {
        Query<Map<String, dynamic>> query = _firestore.collection('skills');
        if (type != null) {
          query = query.where('type', isEqualTo: type);
        }
        if (userId != null) {
          query = query.where('userId', isEqualTo: userId);
        }
        query = query.orderBy('timestamp', descending: true);

        final snapshots = query.snapshots();
        if (!excludeCurrentUser) {
          return snapshots;
        }

        return snapshots.map((snapshot) {
          final filteredDocuments = snapshot.docs
              .where((document) => document.data()['userId'] != authUserId)
              .toList(growable: false);
          return _FilteredQuerySnapshot(snapshot, filteredDocuments);
        });
      },
    );
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> getSessionsStream(
    String streamId,
  ) {
    final authUserId = _synchronizeAuthScope();
    if (authUserId == null) {
      return _authenticationError('Sign in to view sessions.');
    }

    final key = buildFirestoreStreamCacheKey(
      kind: 'sessions',
      streamId: streamId,
      authUserId: authUserId,
    );
    return _cache.getOrCreate(
      key: key,
      kind: 'sessions',
      streamId: streamId,
      authUserId: authUserId,
      userScoped: true,
      sourceFactory:
          () =>
              _firestore
                  .collection('sessions')
                  .where(
                    Filter.or(
                      Filter('providerId', isEqualTo: authUserId),
                      Filter('requesterId', isEqualTo: authUserId),
                    ),
                  )
                  .orderBy('dateTime')
                  .snapshots(),
    );
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> getChatsStream(
    String streamId,
    String userId,
  ) {
    final authUserId = _synchronizeAuthScope();
    if (authUserId == null || authUserId != userId) {
      return _authenticationError('Sign in to view chats.');
    }

    final key = buildFirestoreStreamCacheKey(
      kind: 'chats',
      streamId: streamId,
      authUserId: authUserId,
      parameters: <String, Object?>{'requestedUserId': userId},
    );
    return _cache.getOrCreate(
      key: key,
      kind: 'chats',
      streamId: streamId,
      authUserId: authUserId,
      userScoped: true,
      sourceFactory:
          () =>
              _firestore
                  .collection('chats')
                  .where('participants', arrayContains: authUserId)
                  .orderBy('lastMessageTime', descending: true)
                  .snapshots(),
    );
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> getMessagesStream(
    String streamId,
    String chatId,
  ) {
    final authUserId = _synchronizeAuthScope();
    if (authUserId == null) {
      return _authenticationError('Sign in to view messages.');
    }

    final key = buildFirestoreStreamCacheKey(
      kind: 'messages',
      streamId: streamId,
      authUserId: authUserId,
      parameters: <String, Object?>{'chatId': chatId},
    );
    return _cache.getOrCreate(
      key: key,
      kind: 'messages',
      streamId: streamId,
      authUserId: authUserId,
      userScoped: true,
      sourceFactory:
          () =>
              _firestore
                  .collection('chats')
                  .doc(chatId)
                  .collection('messages')
                  .orderBy('timestamp', descending: true)
                  .limit(50)
                  .snapshots(),
    );
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> getNotificationsStream(
    String streamId,
    String userId,
  ) {
    final authUserId = _synchronizeAuthScope();
    if (authUserId == null || authUserId != userId) {
      return _authenticationError('Sign in to view notifications.');
    }

    final key = buildFirestoreStreamCacheKey(
      kind: 'notifications',
      streamId: streamId,
      authUserId: authUserId,
      parameters: <String, Object?>{'requestedUserId': userId},
    );
    return _cache.getOrCreate(
      key: key,
      kind: 'notifications',
      streamId: streamId,
      authUserId: authUserId,
      userScoped: true,
      sourceFactory:
          () =>
              _firestore
                  .collection('notifications')
                  .doc(authUserId)
                  .collection('items')
                  .orderBy('timestamp', descending: true)
                  .snapshots(),
    );
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> getContactsStream(
    String streamId,
  ) {
    final authUserId = _synchronizeAuthScope();
    if (authUserId == null) {
      return _authenticationError('Sign in to view contacts.');
    }

    final key = buildFirestoreStreamCacheKey(
      kind: 'contacts',
      streamId: streamId,
      authUserId: authUserId,
    );
    return _cache.getOrCreate(
      key: key,
      kind: 'contacts',
      streamId: streamId,
      authUserId: authUserId,
      userScoped: true,
      sourceFactory:
          () =>
              _firestore
                  .collection('chats')
                  .where('participants', arrayContains: authUserId)
                  .orderBy('lastMessageTime', descending: true)
                  .snapshots(),
    );
  }

  void disposeStream(String streamId) {
    unawaited(_cache.disposeStream(streamId));
  }

  void disposeAll() {
    final authSubscription = _authSubscription;
    _authSubscription = null;
    unawaited(authSubscription?.cancel());
    unawaited(_cache.disposeAll());
  }

  String? _synchronizeAuthScope() {
    final authUserId = _auth.currentUser?.uid;
    if (authUserId != _activeAuthUserId) {
      _activeAuthUserId = authUserId;
      unawaited(_cache.disposeUserScoped());
    }
    return authUserId;
  }

  void _handleAuthState(User? user) {
    if (user?.uid == _activeAuthUserId) {
      return;
    }
    _activeAuthUserId = user?.uid;
    unawaited(_cache.disposeUserScoped());
  }

  _DocumentSnapshotStream _authenticationError(String message) {
    return Stream<QuerySnapshot<Map<String, dynamic>>>.error(
      StateError(message),
    );
  }
}

class _FilteredQuerySnapshot extends QuerySnapshot<Map<String, dynamic>> {
  _FilteredQuerySnapshot(this._original, this._filteredDocuments);

  final QuerySnapshot<Map<String, dynamic>> _original;
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> _filteredDocuments;

  @override
  List<QueryDocumentSnapshot<Map<String, dynamic>>> get docs =>
      _filteredDocuments;

  @override
  List<DocumentChange<Map<String, dynamic>>> get docChanges =>
      _original.docChanges;

  @override
  SnapshotMetadata get metadata => _original.metadata;

  @override
  int get size => _filteredDocuments.length;
}
