import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'push_service.dart';

/// Firestore layout:
///   chats/{chatId}                 participants, lastMessage, lastMessageAt,
///                                  lastSenderId, unread {userId: count}
///   chats/{chatId}/messages/{id}   senderId, text, createdAt
class MessagingService {
  MessagingService._();
  static final MessagingService instance = MessagingService._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  static String chatId(String a, String b) {
    final ids = [a, b]..sort();
    return ids.join('__');
  }

  /// Latest 80 messages, newest first.
  Stream<QuerySnapshot<Map<String, dynamic>>> messagesStream(String chatId) {
    return _db
        .collection('chats')
        .doc(chatId)
        .collection('messages')
        .orderBy('createdAt', descending: true)
        .limit(80)
        .snapshots();
  }

  Stream<DocumentSnapshot<Map<String, dynamic>>> chatDocStream(String chatId) {
    return _db.collection('chats').doc(chatId).snapshots();
  }

  Future<void> sendMessage({
    required String myId,
    required String otherId,
    required String text,
  }) async {
    final t = text.trim();
    if (t.isEmpty || myId.isEmpty || otherId.isEmpty) return;

    final id = chatId(myId, otherId);
    final chatRef = _db.collection('chats').doc(id);
    final msgRef = chatRef.collection('messages').doc();

    final batch = _db.batch();
    batch.set(msgRef, {
      'senderId': myId,
      'text': t,
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.set(
      chatRef,
      {
        'participants': [myId, otherId],
        'lastMessage': t,
        'lastSenderId': myId,
        'lastMessageAt': FieldValue.serverTimestamp(),
        'unread': {otherId: FieldValue.increment(1)},
      },
      SetOptions(merge: true),
    );
    await batch.commit();

    // FCM push -> notification + message tone on the other phone
    unawaited(PushService.sendMessagePush(
      fromId: myId,
      toId: otherId,
      chatId: id,
      text: t,
    ));
  }

  Future<void> markRead(String chatId, String myId) async {
    try {
      await _db.collection('chats').doc(chatId).set(
        {
          'unread': {myId: 0},
        },
        SetOptions(merge: true),
      );
    } catch (_) {}
  }
}
