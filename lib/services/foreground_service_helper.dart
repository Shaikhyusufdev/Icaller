import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'background_task_handler.dart';

class ForegroundServiceHelper {
  ForegroundServiceHelper._();

  static void init() {
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'icaller_nox_fg_service',
        channelName: 'Icaller nox Active',
        channelDescription: 'Keeps Icaller nox ready for incoming calls',
        channelImportance: NotificationChannelImportance.LOW,
        priority: NotificationPriority.LOW,
      ),
      iosNotificationOptions: const IOSNotificationOptions(
        showNotification: false,
        playSound: false,
      ),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.repeat(15000),
        autoRunOnBoot: true,
        allowWakeLock: true,
        allowWifiLock: true,
      ),
    );
  }

  static Future<void> startIfNeeded() async {
    final isRunning = await FlutterForegroundTask.isRunningService;
    if (isRunning) return;

    await FlutterForegroundTask.startService(
      serviceId: 256,
      notificationTitle: 'Icaller nox Active',
      notificationText: 'Listening for incoming calls',
      callback: startCallback,
    );
  }
}
