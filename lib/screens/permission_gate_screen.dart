import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../services/notification_helper.dart';
import '../services/prefs_service.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_press_button.dart';
import '../widgets/app_page_route.dart';
import 'main_shell.dart';
import 'user_setup_screen.dart';

/// Mandatory startup gate: app will not proceed until all required permissions
/// (Microphone, Camera, Notifications, Background/Battery) are granted.
/// If any permission is declined/permanently denied, redirects to app Settings.
class PermissionGateScreen extends StatefulWidget {
  const PermissionGateScreen({super.key});

  @override
  State<PermissionGateScreen> createState() => _PermissionGateScreenState();
}

class _PermissionGateScreenState extends State<PermissionGateScreen>
    with WidgetsBindingObserver {
  bool _checking = true;
  bool _micGranted = false;
  bool _camGranted = false;
  bool _notifGranted = false;
  bool _batteryGranted = false;
  bool _anyPermanentlyDenied = false;

  bool get _allGranted =>
      _micGranted && _camGranted && _notifGranted && _batteryGranted;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkPermissions();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkPermissions();
    }
  }

  Future<void> _checkPermissions() async {
    final mic = await Permission.microphone.status;
    final cam = await Permission.camera.status;
    final notif = await Permission.notification.status;
    final batt = await Permission.ignoreBatteryOptimizations.status;

    if (!mounted) return;
    setState(() {
      _micGranted = mic.isGranted;
      _camGranted = cam.isGranted;
      _notifGranted = notif.isGranted;
      _batteryGranted = batt.isGranted;
      _anyPermanentlyDenied = mic.isPermanentlyDenied ||
          cam.isPermanentlyDenied ||
          notif.isPermanentlyDenied ||
          batt.isPermanentlyDenied;
      _checking = false;
    });

    if (_allGranted) {
      _proceed();
    }
  }

  Future<void> _requestAll() async {
    setState(() => _checking = true);

    await [
      Permission.microphone,
      Permission.camera,
      Permission.notification,
    ].request();

    if (!_batteryGranted) {
      await Permission.ignoreBatteryOptimizations.request();
    }

    // Android 14+: needed so incoming call opens full screen on locked phone
    try {
      await NotificationHelper.requestFullScreenIntent();
    } catch (_) {}

    await _checkPermissions();

    if (!_allGranted && _anyPermanentlyDenied && mounted) {
      await openAppSettings();
    }
  }

  Future<void> _proceed() async {
    final profile = await PrefsService.getUserProfile();
    final myId = profile['id'];
    if (!mounted) return;

    final nextPage =
        (myId != null && myId.isNotEmpty) ? const MainShell() : const UserSetupScreen();

    Navigator.of(context).pushReplacement(AppPageRoute(page: nextPage));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GlassBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(22),
              child: GlassCard(
                radius: 26,
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 66,
                      height: 66,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.14),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.35),
                        ),
                      ),
                      child: const Icon(
                        Icons.verified_user_rounded,
                        color: Colors.white,
                        size: 32,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Permissions Required',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Icaller nox use karne ke liye neeche di gayi sabhi permissions allow karna zaroori hai.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 22),
                    _PermRow(
                      icon: Icons.mic_rounded,
                      title: 'Microphone',
                      subtitle: 'Audio & video calls ki aawaz ke liye',
                      granted: _micGranted,
                    ),
                    const SizedBox(height: 10),
                    _PermRow(
                      icon: Icons.videocam_rounded,
                      title: 'Camera',
                      subtitle: 'Video calls ke liye',
                      granted: _camGranted,
                    ),
                    const SizedBox(height: 10),
                    _PermRow(
                      icon: Icons.notifications_active_rounded,
                      title: 'Notifications',
                      subtitle: 'Incoming call ring & alerts ke liye',
                      granted: _notifGranted,
                    ),
                    const SizedBox(height: 10),
                    _PermRow(
                      icon: Icons.bolt_rounded,
                      title: 'Background Calling',
                      subtitle: 'App band hone par bhi call ring ke liye',
                      granted: _batteryGranted,
                    ),
                    const SizedBox(height: 24),
                    AnimatedPressButton(
                      height: 52,
                      radius: 26,
                      color: Colors.white,
                      borderColor: Colors.white,
                      isLoading: _checking,
                      onTap: _checking ? null : _requestAll,
                      child: Text(
                        _anyPermanentlyDenied
                            ? 'Open Settings'
                            : 'Allow Permissions',
                        style: const TextStyle(
                          color: Color(0xFF1A2530),
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (!_allGranted) ...[
                      const SizedBox(height: 10),
                      TextButton(
                        onPressed: openAppSettings,
                        child: const Text(
                          'Manually open app settings',
                          style: TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PermRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool granted;

  const _PermRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.granted,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: granted
              ? AppTheme.voiceGreen.withValues(alpha: 0.55)
              : Colors.white.withValues(alpha: 0.16),
        ),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            color: granted ? AppTheme.voiceGreen : Colors.white,
            size: 22,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            granted
                ? Icons.check_circle_rounded
                : Icons.radio_button_unchecked_rounded,
            color: granted ? AppTheme.voiceGreen : AppTheme.textMuted,
            size: 22,
          ),
        ],
      ),
    );
  }
}
