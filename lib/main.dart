import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'firebase_options.dart';
import 'screens/incoming_call_screen.dart';
import 'screens/permission_gate_screen.dart';
import 'services/foreground_service_helper.dart';
import 'services/notification_helper.dart';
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

  NotificationHelper.onNotificationTap = (payload) {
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
