import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import '../firebase_options.dart';
import 'notification_helper.dart';
import 'prefs_service.dart';
import 'signaling_service.dart';

@pragma('vm:entry-point')
void startCallback() {
  FlutterForegroundTask.setTaskHandler(CallListenerTaskHandler());
}

class CallListenerTaskHandler extends TaskHandler {
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _sub;
  String? _activeNotifiedCallId;

  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    WidgetsFlutterBinding.ensureInitialized();

    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      }
    } catch (e) {
      debugPrint('Background Firebase init error: $e');
    }

    await NotificationHelper.init(requestPermission: false);

    final profile = await PrefsService.getUserProfile();
    final myId = profile['id'];
    if (myId == null || myId.isEmpty) return;

    _sub = SignalingService.listenForIncomingCalls(myId).listen((snap) async {
      // Cancel notification if no ringing calls remain
      if (snap.docs.isEmpty) {
        if (_activeNotifiedCallId != null) {
          _activeNotifiedCallId = null;
          await NotificationHelper.cancelIncomingCallNotification();
        }
        return;
      }

      // Avoid duplicate notification if app is currently in foreground
      final isForeground = await PrefsService.isAppForeground();
      if (isForeground) return;

      for (final doc in snap.docs) {
        final data = doc.data();
        if (!SignalingService.isFreshCall(data)) continue;

        if (_activeNotifiedCallId != doc.id) {
          _activeNotifiedCallId = doc.id;
          await NotificationHelper.showIncomingCallNotification(
            callId: doc.id,
            callerId: data['callerId'] ?? '',
            callerUsername: data['callerUsername'] ?? 'Unknown',
            isVideo: data['isVideo'] == true,
          );
        }
        break;
      }
    });
  }

  @override
  void onRepeatEvent(DateTime timestamp) {
    // Firestore snapshot listener handles events reactively.
  }

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {
    await _sub?.cancel();
    _sub = null;
  }
}
