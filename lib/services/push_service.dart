import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';
import '../firebase_options.dart';
import 'notification_helper.dart';

/// Runs in a separate background isolate when app is in background / closed.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
  } catch (e) {
    debugPrint('FCM bg Firebase init error: $e');
  }
  await PushService.handleRemoteMessage(message, fromBackground: true);
}

class PushService {
  PushService._();

  /// Chat currently open on screen (no notification for it while open).
  static String? activeChatId;

  static StreamSubscription<String>? _tokenSub;

  /// Call in main() before runApp.
  static void init() {
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    FirebaseMessaging.onMessage.listen(
      (m) => handleRemoteMessage(m, fromBackground: false),
    );
  }

  static Future<void> handleRemoteMessage(
    RemoteMessage message, {
    required bool fromBackground,
  }) async {
    final d = message.data;
    final type = d['type'];

    try {
      await NotificationHelper.init(requestPermission: false);

      if (type == 'call') {
        // App open: MainShell Firestore listener already shows the call screen.
        if (!fromBackground) return;
        await NotificationHelper.showIncomingCallNotification(
          callId: d['callId'] ?? '',
          callerId: d['callerId'] ?? '',
          callerUsername: d['callerUsername'] ?? 'Unknown',
          isVideo: d['isVideo'] == 'true',
        );
      } else if (type == 'call_cancel') {
        await NotificationHelper.cancelIncomingCallNotification();
      } else if (type == 'request') {
        // App open: the glowing Pending Requests bar already shows it.
        if (!fromBackground) return;
        await NotificationHelper.showRequestNotification(
          fromId: d['fromId'] ?? '',
          fromName: d['fromName'] ?? 'Someone',
          requestType: d['reqType'] ?? 'save',
        );
      } else if (type == 'message') {
        final chatId = d['chatId'] ?? '';
        if (!fromBackground && chatId == activeChatId) return;
        await NotificationHelper.showMessageNotification(
          chatId: chatId,
          fromId: d['fromId'] ?? '',
          fromName: d['fromName'] ?? 'New message',
          text: d['text'] ?? '',
        );
      }
    } catch (e) {
      debugPrint('handleRemoteMessage error: $e');
    }
  }

  // ---------------------------------------------------------------- token

  static Future<void> registerToken(String myId) async {
    if (myId.isEmpty) return;
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) await _saveToken(myId, token);
      await _tokenSub?.cancel();
      _tokenSub = FirebaseMessaging.instance.onTokenRefresh
          .listen((t) => _saveToken(myId, t));
    } catch (e) {
      debugPrint('registerToken error: $e');
    }
  }

  static Future<void> _saveToken(String myId, String token) async {
    await FirebaseFirestore.instance.collection('users').doc(myId).set({
      'fcmToken': token,
      'fcmUpdatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  static Future<void> clearToken(String myId) async {
    try {
      await _tokenSub?.cancel();
      _tokenSub = null;
      if (myId.isNotEmpty) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(myId)
            .update({'fcmToken': FieldValue.delete()});
      }
      await FirebaseMessaging.instance.deleteToken();
    } catch (e) {
      debugPrint('clearToken error: $e');
    }
  }

  // ----------------------------------------------------------- send push

  static Future<void> _post(Map<String, dynamic> body) async {
    if (!AppConfig.hasPushConfig) {
      debugPrint('Push not configured (AppConfig.pushApiUrl / pushApiSecret)');
      return;
    }
    try {
      final res = await http
          .post(
            Uri.parse(AppConfig.pushApiUrl),
            headers: {
              'Content-Type': 'application/json',
              'x-api-key': AppConfig.pushApiSecret,
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 10));
      if (res.statusCode >= 300) {
        debugPrint('Push API ${res.statusCode}: ${res.body}');
      }
    } catch (e) {
      debugPrint('Push API error: $e');
    }
  }

  static Future<void> sendCallPush(String callId) =>
      _post({'type': 'call', 'callId': callId});

  static Future<void> sendCallCancel(String callId) =>
      _post({'type': 'call_cancel', 'callId': callId});

  static Future<void> sendRequestPush({
    required String fromId,
    required String toId,
  }) =>
      _post({'type': 'request', 'fromId': fromId, 'toId': toId});

  static Future<void> sendMessagePush({
    required String fromId,
    required String toId,
    required String chatId,
    required String text,
  }) =>
      _post({
        'type': 'message',
        'fromId': fromId,
        'toId': toId,
        'chatId': chatId,
        'text': text,
      });
}
