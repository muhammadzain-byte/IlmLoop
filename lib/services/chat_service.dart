import 'package:cloud_firestore/cloud_firestore.dart';

import 'client_contracts.dart';

class ChatService {
  ChatService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  Future<String> ensureChat({
    required String currentUserId,
    required String otherUserId,
    required String currentUserName,
    required String otherUserName,
  }) async {
    final identity = CanonicalChatIdentity.between(currentUserId, otherUserId);
    final chatReference = _firestore.collection('chats').doc(identity.id);

    await _firestore.runTransaction((transaction) async {
      final existingChat = await transaction.get(chatReference);
      if (existingChat.exists) {
        return;
      }

      transaction.set(chatReference, <String, dynamic>{
        'participants': identity.participants,
        'participantNames': <String, String>{
          currentUserId: safeDisplayName(currentUserName),
          otherUserId: safeDisplayName(otherUserName),
        },
        'lastMessage': '',
        'lastMessageTime': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
        'isActive': true,
        'unreadCount': <String, int>{
          for (final participant in identity.participants) participant: 0,
        },
      });
    });

    return identity.id;
  }
}
