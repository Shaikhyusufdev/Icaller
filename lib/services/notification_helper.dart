import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationHelper {
  NotificationHelper._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static const int incomingCallNotificationId = 1001;
  // v2 channel ID ensures Android creates a fresh ringtone-enabled channel
  static const String channelId = 'icaller_nox_incoming_channel_v2';
  static const String channelName = 'Incoming Calls';
  static const String channelDesc = 'Full-screen incoming call alerts with ringtone';

  // Message notifications (own channel + own tone: res/raw/message_tone.wav)
  static const String messageChannelId = 'icaller_nox_messages_v1';
  static const String messageChannelName = 'Messages';
  static const String messageChannelDesc = 'New message alerts';

  // Contact request notifications (same tone as messages)
  static const String requestChannelId = 'icaller_nox_requests_v1';
  static const String requestChannelName = 'Requests';
  static const String requestChannelDesc = 'New contact / call requests';

  static void Function(Map<String, dynamic> payload)? onNotificationTap;

  /// Payload of the notification that launched the app (cold start), if any.
  static Map<String, dynamic>? pendingLaunchPayload;

  static Future<void> init({bool requestPermission = false}) async {
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidInit);

    await _plugin.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        final raw = response.payload;
        if (raw == null || raw.isEmpty) return;
        try {
          final decoded = jsonDecode(raw) as Map<String, dynamic>;
          onNotificationTap?.call(decoded);
        } catch (e) {
          debugPrint('Notification payload parse error: $e');
        }
      },
    );

    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();

    if (androidPlugin != null) {
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          channelId,
          channelName,
          description: channelDesc,
          importance: Importance.max,
          playSound: true,
          sound: RawResourceAndroidNotificationSound('ringtone'),
          audioAttributesUsage: AudioAttributesUsage.notificationRingtone,
          enableVibration: true,
        ),
      );

      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          messageChannelId,
          messageChannelName,
          description: messageChannelDesc,
          importance: Importance.high,
          playSound: true,
          sound: RawResourceAndroidNotificationSound('message_tone'),
          enableVibration: true,
        ),
      );

      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          requestChannelId,
          requestChannelName,
          description: requestChannelDesc,
          importance: Importance.high,
          playSound: true,
          sound: RawResourceAndroidNotificationSound('message_tone'),
          enableVibration: true,
        ),
      );

      if (requestPermission) {
        await androidPlugin.requestNotificationsPermission();
        await androidPlugin.requestFullScreenIntentPermission();
      }
    }
  }

  static Future<void> showIncomingCallNotification({
    required String callId,
    required String callerId,
    required String callerUsername,
    required bool isVideo,
  }) async {
    final androidDetails = AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: channelDesc,
      importance: Importance.max,
      priority: Priority.max,
      category: AndroidNotificationCategory.call,
      fullScreenIntent: true,
      ongoing: true,
      autoCancel: false,
      playSound: true,
      sound: const RawResourceAndroidNotificationSound('ringtone'),
      audioAttributesUsage: AudioAttributesUsage.notificationRingtone,
      // FLAG_INSISTENT (4) loops the notification ringtone until answered/declined
      additionalFlags: Int32List.fromList(<int>[4]),
      vibrationPattern: Int64List.fromList(<int>[0, 1000, 600, 1000]),
      color: const Color(0xFF38BDF8),
    );

    final details = NotificationDetails(android: androidDetails);

    final payload = jsonEncode({
      'callId': callId,
      'callerId': callerId,
      'callerUsername': callerUsername,
      'isVideo': isVideo,
    });

    await _plugin.show(
      id: incomingCallNotificationId,
      title: isVideo ? 'Incoming Video Call' : 'Incoming Audio Call',
      body: '@$callerUsername is calling on Icaller nox',
      notificationDetails: details,
      payload: payload,
    );
  }

  static Future<void> cancelIncomingCallNotification() async {
    await _plugin.cancel(id: incomingCallNotificationId);
  }

  static int _messageNotificationId(String chatId) =>
      2000 + (chatId.hashCode & 0xFFFFF);

  static Future<void> showMessageNotification({
    required String chatId,
    required String fromId,
    required String fromName,
    required String text,
  }) async {
    final androidDetails = AndroidNotificationDetails(
      messageChannelId,
      messageChannelName,
      channelDescription: messageChannelDesc,
      importance: Importance.high,
      priority: Priority.high,
      category: AndroidNotificationCategory.message,
      playSound: true,
      sound: const RawResourceAndroidNotificationSound('message_tone'),
      styleInformation: BigTextStyleInformation(text),
      color: const Color(0xFF38BDF8),
    );

    await _plugin.show(
      id: _messageNotificationId(chatId),
      title: fromName,
      body: text,
      notificationDetails: NotificationDetails(android: androidDetails),
      payload: jsonEncode({
        'type': 'message',
        'chatId': chatId,
        'otherId': fromId,
        'otherName': fromName,
      }),
    );
  }

  static Future<void> showRequestNotification({
    required String fromId,
    required String fromName,
    required String requestType, // 'save' | 'call' | 'video'
  }) async {
    final body = requestType == 'video'
        ? '$fromName wants to video call you'
        : requestType == 'call'
            ? '$fromName wants to call you'
            : '$fromName sent you a request';

    const androidDetails = AndroidNotificationDetails(
      requestChannelId,
      requestChannelName,
      channelDescription: requestChannelDesc,
      importance: Importance.high,
      priority: Priority.high,
      category: AndroidNotificationCategory.social,
      playSound: true,
      sound: RawResourceAndroidNotificationSound('message_tone'),
      color: Color(0xFF38BDF8),
    );

    await _plugin.show(
      id: 3000 + (fromId.hashCode & 0xFFFFF),
      title: 'New request',
      body: body,
      notificationDetails: const NotificationDetails(android: androidDetails),
      payload: jsonEncode({'type': 'request', 'otherId': fromId}),
    );
  }

  static Future<void> cancelMessageNotification(String chatId) async {
    await _plugin.cancel(id: _messageNotificationId(chatId));
  }

  /// Call once after init() on app start: remembers which notification
  /// (if any) launched the app from a closed state.
  static Future<void> captureLaunchPayload() async {
    try {
      final details = await _plugin.getNotificationAppLaunchDetails();
      if (details?.didNotificationLaunchApp == true) {
        final raw = details?.notificationResponse?.payload;
        if (raw != null && raw.isNotEmpty) {
          pendingLaunchPayload = jsonDecode(raw) as Map<String, dynamic>;
        }
      }
    } catch (e) {
      debugPrint('captureLaunchPayload error: $e');
    }
  }

  static Future<void> requestFullScreenIntent() async {
    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.requestFullScreenIntentPermission();
  }
}
