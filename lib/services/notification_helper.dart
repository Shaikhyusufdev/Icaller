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

  static void Function(Map<String, dynamic> payload)? onNotificationTap;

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
}
