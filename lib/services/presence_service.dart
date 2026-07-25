import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';

import '../firebase_options.dart';

class PresenceService {
  static FirebaseDatabase? _database;
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  static StreamSubscription<DatabaseEvent>? _connectionSubscription;
  static StreamSubscription<User?>? _authSubscription;
  static DatabaseReference? _activePresenceReference;
  static String? _activeUserId;
  static bool _initialized = false;

  static Future<void> initialize() async {
    if (_initialized) {
      return;
    }
    _initialized = true;

    final databaseUrl = DefaultFirebaseOptions.databaseUrl;
    if (databaseUrl != null &&
        DefaultFirebaseOptions.supportsRealtimeDatabase) {
      try {
        _database = FirebaseDatabase.instanceFor(
          app: Firebase.app(),
          databaseURL: databaseUrl,
        );
      } catch (_) {
        _database = null;
      }
    }

    await _handleAuthState(_auth.currentUser);
    _authSubscription = _auth.authStateChanges().listen((user) {
      unawaited(_handleAuthState(user));
    });
  }

  static Future<void> _handleAuthState(User? user) async {
    final userId = user?.uid;
    final alreadyTrackingUser =
        userId == _activeUserId &&
        (userId == null ||
            _database == null ||
            _connectionSubscription != null);
    if (alreadyTrackingUser) {
      return;
    }

    await _connectionSubscription?.cancel();
    _connectionSubscription = null;
    _activePresenceReference = null;
    _activeUserId = userId;

    if (userId == null) {
      return;
    }

    await _updateFirestoreOnlineStatus(userId, true);
    final database = _database;
    if (database == null) {
      return;
    }

    final presenceReference = database.ref('presence/$userId');
    _activePresenceReference = presenceReference;
    _connectionSubscription = database.ref('.info/connected').onValue.listen((
      event,
    ) {
      final connected = event.snapshot.value as bool? ?? false;
      if (connected && _activeUserId == userId) {
        unawaited(_markRealtimePresenceOnline(userId, presenceReference));
      }
    });
  }

  static Future<void> _markRealtimePresenceOnline(
    String userId,
    DatabaseReference presenceReference,
  ) async {
    try {
      final offlineState = <String, Object>{
        'online': false,
        'lastSeen': ServerValue.timestamp,
        'timestamp': ServerValue.timestamp,
      };
      await presenceReference.onDisconnect().set(offlineState);

      if (_activeUserId != userId) {
        return;
      }
      await presenceReference.set(<String, Object>{
        'online': true,
        'lastSeen': ServerValue.timestamp,
        'timestamp': ServerValue.timestamp,
      });
      await _updateFirestoreOnlineStatus(userId, true);
    } catch (_) {
      // Firestore remains the graceful fallback when Realtime Database is
      // unavailable or its rules have not been deployed yet.
      return;
    }
  }

  static Future<void> _updateFirestoreOnlineStatus(
    String userId,
    bool isOnline,
  ) async {
    try {
      await _firestore.collection('users').doc(userId).set({
        'isOnline': isOnline,
        'lastSeen': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {
      // Presence must never block authentication or navigation.
      return;
    }
  }

  static Future<void> setUserOffline() async {
    final userId = _activeUserId ?? _auth.currentUser?.uid;
    if (userId == null) {
      return;
    }

    await _connectionSubscription?.cancel();
    _connectionSubscription = null;

    final presenceReference =
        _activePresenceReference ?? _database?.ref('presence/$userId');
    if (presenceReference != null) {
      try {
        await presenceReference.onDisconnect().cancel();
        await presenceReference.set(<String, Object>{
          'online': false,
          'lastSeen': ServerValue.timestamp,
          'timestamp': ServerValue.timestamp,
        });
      } catch (_) {
        // The queued onDisconnect write still provides a best-effort fallback.
        _activePresenceReference = null;
      }
    }

    await _updateFirestoreOnlineStatus(userId, false);
    _activePresenceReference = null;
    _activeUserId = null;
  }

  static Stream<bool> getUserOnlineStatus(String userId) {
    final database = _database;
    if (database != null) {
      return database.ref('presence/$userId/online').onValue.map((event) {
        return event.snapshot.value as bool? ?? false;
      });
    }

    return _firestore.collection('users').doc(userId).snapshots().map((doc) {
      return doc.data()?['isOnline'] as bool? ?? false;
    });
  }

  static Stream<Map<String, bool>> getMultipleUsersStatus(
    List<String> userIds,
  ) {
    if (userIds.isEmpty) {
      return Stream.value(const <String, bool>{});
    }

    final database = _database;
    if (database != null) {
      return database.ref('presence').onValue.map((event) {
        final data = event.snapshot.value as Map<dynamic, dynamic>? ?? {};
        return <String, bool>{
          for (final userId in userIds)
            userId:
                (data[userId] as Map<dynamic, dynamic>?)?['online'] as bool? ??
                false,
        };
      });
    }

    final queryUserIds = userIds.take(30).toList(growable: false);
    return _firestore
        .collection('users')
        .where(FieldPath.documentId, whereIn: queryUserIds)
        .snapshots()
        .map((snapshot) {
          final statuses = <String, bool>{
            for (final userId in userIds) userId: false,
          };
          for (final document in snapshot.docs) {
            statuses[document.id] =
                document.data()['isOnline'] as bool? ?? false;
          }
          return statuses;
        });
  }

  static Future<DateTime?> getLastSeen(String userId) async {
    try {
      final database = _database;
      if (database != null) {
        final snapshot = await database.ref('presence/$userId/lastSeen').get();
        final timestamp = snapshot.value as num?;
        return timestamp == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(timestamp.toInt());
      }

      final document = await _firestore.collection('users').doc(userId).get();
      final timestamp = document.data()?['lastSeen'] as Timestamp?;
      return timestamp?.toDate();
    } catch (_) {
      return null;
    }
  }

  static String formatLastSeen(DateTime? lastSeen) {
    if (lastSeen == null) {
      return 'Unknown';
    }

    final difference = DateTime.now().difference(lastSeen);
    if (difference.inMinutes < 1) {
      return 'Just now';
    }
    if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m ago';
    }
    if (difference.inHours < 24) {
      return '${difference.inHours}h ago';
    }
    if (difference.inDays < 7) {
      return '${difference.inDays}d ago';
    }
    return 'Long time ago';
  }

  static Future<void> dispose() async {
    await setUserOffline();
    await _authSubscription?.cancel();
    await _connectionSubscription?.cancel();
    _authSubscription = null;
    _connectionSubscription = null;
    _database = null;
    _initialized = false;
  }
}
