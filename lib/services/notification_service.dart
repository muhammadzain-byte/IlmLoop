import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;

import '../firebase_options.dart';

enum _NotificationType { chat, session, rating }

class NotificationService {
  static const int _maximumTitleLength = 200;
  static const int _maximumBodyLength = 1000;
  static const int _maximumRelatedIdLength = 220;

  static final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  static Future<void>? _initializationFuture;
  static StreamSubscription<User?>? _authStateSubscription;
  static StreamSubscription<String>? _tokenRefreshSubscription;
  static Future<void>? _registrationFuture;
  static String? _registrationUserId;
  static String? _latestToken;
  static int _lifecycleGeneration = 0;

  /// Initializes optional FCM device registration once for this lifecycle.
  static Future<void> initialize() {
    return _initializationFuture ??= _initialize(_lifecycleGeneration);
  }

  static Future<void> _initialize(int generation) async {
    StreamSubscription<User?>? authStateSubscription;
    StreamSubscription<String>? tokenRefreshSubscription;

    try {
      if (!DefaultFirebaseOptions.supportsMessaging ||
          (kIsWeb && DefaultFirebaseOptions.firebaseVapidKey == null)) {
        return;
      }

      final settings = await _messaging.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );

      if (!_isActive(generation) || !_allowsRegistration(settings)) {
        return;
      }

      tokenRefreshSubscription = _messaging.onTokenRefresh.listen(
        (token) {
          if (!_isActive(generation)) {
            return;
          }

          _latestToken = token;
          final user = _auth.currentUser;
          if (user != null) {
            unawaited(_saveTokenForUser(user.uid, token, generation));
          }
        },
        onError: (Object _, StackTrace __) {
          // Push registration is optional and must not interrupt the app.
        },
      );

      authStateSubscription = _auth.authStateChanges().listen(
        (user) {
          if (!_isActive(generation)) {
            return;
          }

          if (user == null) {
            _registrationUserId = null;
            return;
          }

          unawaited(_registerCurrentToken(user, generation));
        },
        onError: (Object _, StackTrace __) {
          // Push registration is optional and must not interrupt the app.
        },
      );

      if (!_isActive(generation)) {
        return;
      }

      _tokenRefreshSubscription = tokenRefreshSubscription;
      _authStateSubscription = authStateSubscription;
      tokenRefreshSubscription = null;
      authStateSubscription = null;

      final currentUser = _auth.currentUser;
      if (currentUser != null) {
        await _registerCurrentToken(currentUser, generation);
      }
    } catch (_) {
      return;
    } finally {
      await _cancelSubscription(authStateSubscription);
      await _cancelSubscription(tokenRefreshSubscription);
    }
  }

  static bool _allowsRegistration(NotificationSettings settings) {
    return settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;
  }

  static bool _isActive(int generation) {
    return generation == _lifecycleGeneration;
  }

  static Future<void> _registerCurrentToken(User user, int generation) {
    final existingRegistration = _registrationFuture;
    if (_registrationUserId == user.uid && existingRegistration != null) {
      return existingRegistration;
    }

    final registration = _refreshAndSaveToken(user.uid, generation);
    _registrationUserId = user.uid;
    _registrationFuture = registration;
    unawaited(
      registration.whenComplete(() {
        if (identical(_registrationFuture, registration)) {
          _registrationFuture = null;
        }
      }),
    );
    return registration;
  }

  static Future<void> _refreshAndSaveToken(
    String userId,
    int generation,
  ) async {
    final refreshedToken = await _getCurrentToken();
    if (!_isActive(generation)) {
      return;
    }

    final token = refreshedToken ?? _latestToken;
    if (token == null) {
      return;
    }

    _latestToken = token;
    await _saveTokenForUser(userId, token, generation);
  }

  static Future<String?> _getCurrentToken() async {
    try {
      if (kIsWeb) {
        final vapidKey = DefaultFirebaseOptions.firebaseVapidKey;
        if (vapidKey == null) {
          return null;
        }

        return await _messaging.getToken(vapidKey: vapidKey);
      }

      return await _messaging.getToken();
    } catch (_) {
      return null;
    }
  }

  static Future<void> _saveTokenForUser(
    String userId,
    String token,
    int generation,
  ) async {
    try {
      if (!_isActive(generation) || _auth.currentUser?.uid != userId) {
        return;
      }

      // Keep device tokens out of the public profile document. A trusted
      // backend can read this private path through the Admin SDK.
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('private')
          .doc('messaging')
          .set({
            'fcmToken': token,
            'lastTokenUpdate': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
    } catch (_) {
      return;
    }
  }

  /// Cancels the auth and token-refresh listeners owned by this service.
  ///
  /// A later call to [initialize] starts a fresh registration lifecycle.
  static Future<void> dispose() async {
    _lifecycleGeneration += 1;

    final authStateSubscription = _authStateSubscription;
    final tokenRefreshSubscription = _tokenRefreshSubscription;
    _authStateSubscription = null;
    _tokenRefreshSubscription = null;
    _initializationFuture = null;
    _registrationFuture = null;
    _registrationUserId = null;
    _latestToken = null;

    await Future.wait<void>(<Future<void>>[
      _cancelSubscription(authStateSubscription),
      _cancelSubscription(tokenRefreshSubscription),
    ]);
  }

  static Future<void> _cancelSubscription<T>(
    StreamSubscription<T>? subscription,
  ) async {
    if (subscription == null) {
      return;
    }

    try {
      await subscription.cancel();
    } catch (_) {
      return;
    }
  }

  static Future<void> _sendNotificationToUser({
    required String userId,
    required String title,
    required String body,
    required _NotificationType type,
    required String relatedId,
    double? rating,
  }) async {
    try {
      final sender = _auth.currentUser;
      final normalizedTitle = normalizeNotificationText(
        title,
        _maximumTitleLength,
      );
      final normalizedBody = normalizeNotificationText(
        body,
        _maximumBodyLength,
      );
      final relatedIdLength = relatedId.runes.length;
      final isRating = type == _NotificationType.rating;

      if (sender == null ||
          userId.trim().isEmpty ||
          userId == sender.uid ||
          normalizedTitle == null ||
          normalizedBody == null ||
          relatedId.trim().isEmpty ||
          relatedIdLength > _maximumRelatedIdLength ||
          (isRating &&
              (rating == null ||
                  !rating.isFinite ||
                  rating < 1 ||
                  rating > 5)) ||
          (!isRating && rating != null)) {
        return;
      }

      final notificationData = <String, Object>{
        'title': normalizedTitle,
        'body': normalizedBody,
        'type': type.name,
        'timestamp': FieldValue.serverTimestamp(),
        'senderId': sender.uid,
        'read': false,
        'relatedId': relatedId,
      };

      if (isRating) {
        notificationData['rating'] = rating!;
      }

      await _firestore
          .collection('notifications')
          .doc(userId)
          .collection('items')
          .add(notificationData)
          .timeout(const Duration(seconds: 10));
    } catch (_) {
      return;
    }
  }

  /// Returns trimmed, rule-bounded notification text, or `null` when blank.
  @visibleForTesting
  static String? normalizeNotificationText(String value, int maximumLength) {
    if (maximumLength < 1) {
      throw ArgumentError.value(
        maximumLength,
        'maximumLength',
        'must be positive',
      );
    }

    final normalized = value.trim();
    if (normalized.isEmpty) {
      return null;
    }

    final codePoints = normalized.runes;
    if (codePoints.length <= maximumLength) {
      return normalized;
    }

    return String.fromCharCodes(codePoints.take(maximumLength));
  }

  static Future<void> sendChatNotification({
    required String receiverId,
    required String senderName,
    required String message,
    required String chatId,
  }) async {
    await _sendNotificationToUser(
      userId: receiverId,
      title: 'New message from $senderName',
      body: message,
      type: _NotificationType.chat,
      relatedId: chatId,
    );
  }

  static Future<void> sendSessionNotification({
    required String receiverId,
    required String title,
    required String sessionDetails,
    required String sessionId,
  }) async {
    await _sendNotificationToUser(
      userId: receiverId,
      title: title,
      body: sessionDetails,
      type: _NotificationType.session,
      relatedId: sessionId,
    );
  }

  static Future<void> sendRatingNotification({
    required String receiverId,
    required String raterName,
    required double rating,
    required String reviewId,
  }) async {
    await _sendNotificationToUser(
      userId: receiverId,
      title: 'New rating from $raterName',
      body: 'You received a ${rating.toStringAsFixed(1)} star rating!',
      type: _NotificationType.rating,
      relatedId: reviewId,
      rating: rating,
    );
  }

  // Clear all notifications for current user
  static Future<void> clearAllNotifications() async {
    try {
      final user = _auth.currentUser;
      if (user != null) {
        final batch = _firestore.batch();
        final notifications =
            await _firestore
                .collection('notifications')
                .doc(user.uid)
                .collection('items')
                .get();

        for (final doc in notifications.docs) {
          batch.delete(doc.reference);
        }

        await batch.commit();
      }
    } catch (_) {
      return;
    }
  }

  // Get notification count
  static Stream<int> getNotificationCount() {
    final user = _auth.currentUser;
    if (user == null) {
      return Stream.value(0);
    }

    return _firestore
        .collection('notifications')
        .doc(user.uid)
        .collection('items')
        .where('read', isEqualTo: false)
        .snapshots()
        .map((snapshot) => snapshot.docs.length);
  }
}
