import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'firebase_options.dart';
import 'screens/chat_screen.dart';
import 'screens/incoming_call_screen.dart';
import 'screens/permission_gate_screen.dart';
import 'services/foreground_service_helper.dart';
import 'services/notification_helper.dart';
import 'services/prefs_service.dart';
import 'services/push_service.dart';
import 'theme/app_theme.dart';
import 'widgets/app_page_route.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  FlutterForegroundTask.initCommunicationPort();
  ForegroundServiceHelper.init();
  PushService.init(); // FCM background handler must be set before runApp

  NotificationHelper.onNotificationTap = (payload) {
    if (payload['type'] == 'message') {
      openChatFromPayload(payload);
      return;
    }
    final callId = payload['callId'] as String?;
    if (callId == null || callId.isEmpty) return;

    navigatorKey.currentState?.push(
      AppPageRoute(
        page: IncomingCallScreen(
          callId: callId,
          callerId: payload['callerId'] as String? ?? '',
          callerUsername: payload['callerUsername'] as String? ?? 'Unknown',
          isVideo: payload['isVideo'] == true,
        ),
      ),
    );
  };

  await NotificationHelper.init(requestPermission: false);
  await NotificationHelper.captureLaunchPayload();

  runApp(const IcallerNoxApp());
}

class IcallerNoxApp extends StatelessWidget {
  const IcallerNoxApp({super.key});

  @override
  Widget build(BuildContext context) {
    return WithForegroundTask(
      child: MaterialApp(
        title: 'Icaller nox',
        debugShowCheckedModeBanner: false,
        navigatorKey: navigatorKey,
        theme: AppTheme.glassTheme,
        home: const PermissionGateScreen(),
      ),
    );
  }
}

/// Opens the chat screen for a tapped message notification.
Future<void> openChatFromPayload(Map<String, dynamic> payload) async {
  final otherId = payload['otherId'] as String? ?? '';
  if (otherId.isEmpty) return;

  final profile = await PrefsService.getUserProfile();
  final myId = profile['id'] ?? '';
  if (myId.isEmpty) return;

  var name = payload['otherName'] as String? ?? 'User';
  var username = name;
  var phone = '';
  try {
    final snap = await FirebaseFirestore.instance
        .collection('users')
        .doc(myId)
        .collection('contacts')
        .doc(otherId)
        .get();
    final d = snap.data();
    if (d != null) {
      username = (d['username'] as String?) ?? username;
      final dn = (d['displayName'] as String?)?.trim();
      name = (dn != null && dn.isNotEmpty) ? dn : username;
      phone = (d['phone'] as String?) ?? '';
    }
  } catch (_) {}

  navigatorKey.currentState?.push(
    AppPageRoute(
      page: ChatScreen(
        contactName: name,
        contactUsername: username,
        myId: myId,
        otherId: otherId,
        phone: phone,
      ),
    ),
  );
}
