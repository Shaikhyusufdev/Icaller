import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../main.dart';
import '../services/foreground_service_helper.dart';
import '../services/notification_helper.dart';
import '../services/push_service.dart';
import '../services/update_service.dart';
import '../services/prefs_service.dart';
import '../services/signaling_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_page_route.dart';
import 'call_screen.dart';
import 'contacts_tab_screen.dart';
import 'home_screen.dart';
import 'incoming_call_screen.dart';
import 'messages_tab_screen.dart';
import 'settings_tab_screen.dart';

/// Root 4-tab glassmorphic shell with floating frosted pill bottom navigation.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  int _currentIndex = 0;

  String _myId = '';
  String _myUsername = '';
  String _myDisplayName = '';
  String _myPhone = '';

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _incomingSub;
  String? _activeIncomingCallId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    PrefsService.setAppForeground(true);
    _bootstrap();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    PrefsService.setAppForeground(state == AppLifecycleState.resumed);
  }

  Future<void> _loadProfile() async {
    final profile = await PrefsService.getUserProfile();
    if (!mounted) return;
    setState(() {
      _myId = profile['id'] ?? '';
      _myUsername = profile['username'] ?? '';
      _myDisplayName = profile['displayName'] ?? _myUsername;
      _myPhone = profile['phone'] ?? '';
    });
  }

  Future<void> _bootstrap() async {
    await _loadProfile();
    // FCM push replaces the always-on foreground service
    await ForegroundServiceHelper.stopIfRunning();
    await PushService.registerToken(_myId);
    _listenIncoming();

    // App was opened by tapping a message notification (cold start)
    final pending = NotificationHelper.pendingLaunchPayload;
    NotificationHelper.pendingLaunchPayload = null;
    if (pending != null && pending['type'] == 'message') {
      openChatFromPayload(pending);
    }

    // New-version popup (admin panel -> Firestore config/app_update)
    if (mounted) UpdateService.checkForUpdate(context);
  }

  void _listenIncoming() {
    if (_myId.isEmpty) return;
    _incomingSub?.cancel();
    _incomingSub =
        SignalingService.listenForIncomingCalls(_myId).listen((snap) {
      if (snap.docs.isEmpty) {
        _activeIncomingCallId = null;
        return;
      }

      for (final doc in snap.docs) {
        final data = doc.data();
        if (!SignalingService.isFreshCall(data)) continue;
        if (_activeIncomingCallId == doc.id) return;

        _activeIncomingCallId = doc.id;
        navigatorKey.currentState?.push(
          AppPageRoute(
            page: IncomingCallScreen(
              callId: doc.id,
              callerId: data['callerId'] ?? '',
              callerUsername: data['callerUsername'] ?? 'Unknown',
              isVideo: data['isVideo'] == true,
            ),
          ),
        );
        break;
      }
    });
  }

  void _startCall(String otherId, String otherUsername, bool isVideo) {
    if (_myId.isEmpty || otherId.isEmpty) return;
    Navigator.of(context).push(
      AppPageRoute(
        page: CallScreen(
          myId: _myId,
          myUsername: _myDisplayName.isNotEmpty ? _myDisplayName : _myUsername,
          otherUserId: otherId,
          otherUsername: otherUsername,
          isVideo: isVideo,
          isCaller: true,
        ),
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _incomingSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(
        myId: _myId,
        myUsername: _myUsername,
        myDisplayName: _myDisplayName,
        myPhone: _myPhone,
        onStartCall: _startCall,
      ),
      ContactsTabScreen(
        myId: _myId,
        onStartCall: _startCall,
      ),
      MessagesTabScreen(
        myId: _myId,
        onStartCall: _startCall,
      ),
      SettingsTabScreen(
        myId: _myId,
        myUsername: _myUsername,
        myDisplayName: _myDisplayName,
        myPhone: _myPhone,
        onProfileUpdated: _loadProfile,
      ),
    ];

    return Scaffold(
      extendBody: true,
      body: GlassBackground(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 280),
          transitionBuilder: (child, anim) {
            final curved = CurvedAnimation(
              parent: anim,
              curve: Curves.easeOutCubic,
            );
            return FadeTransition(
              opacity: curved,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0.03, 0),
                  end: Offset.zero,
                ).animate(curved),
                child: child,
              ),
            );
          },
          child: KeyedSubtree(
            key: ValueKey(_currentIndex),
            child: pages[_currentIndex],
          ),
        ),
      ),
      // Floating frosted glass pill bottom navigation bar (matching Image 3)
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
          child: GlassCard(
            radius: 32,
            blur: 14,
            useBlur: true,
            borderColor: Colors.white.withValues(alpha: 0.28),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _GlassNavItem(
                  icon: Icons.home_outlined,
                  activeIcon: Icons.home_rounded,
                  label: 'Home',
                  selected: _currentIndex == 0,
                  onTap: () => _switchTab(0),
                ),
                _GlassNavItem(
                  icon: Icons.people_outline_rounded,
                  activeIcon: Icons.people_rounded,
                  label: 'Contacts',
                  selected: _currentIndex == 1,
                  onTap: () => _switchTab(1),
                ),
                _GlassNavItem(
                  icon: Icons.chat_bubble_outline_rounded,
                  activeIcon: Icons.chat_bubble_rounded,
                  label: 'Messages',
                  selected: _currentIndex == 2,
                  onTap: () => _switchTab(2),
                ),
                _GlassNavItem(
                  icon: Icons.settings_outlined,
                  activeIcon: Icons.settings_rounded,
                  label: 'Settings',
                  selected: _currentIndex == 3,
                  onTap: () => _switchTab(3),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _switchTab(int index) {
    if (_currentIndex == index) return;
    HapticFeedback.selectionClick();
    setState(() => _currentIndex = index);
  }
}

class _GlassNavItem extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _GlassNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? Colors.white.withValues(alpha: 0.20)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(24),
          border: selected
              ? Border.all(color: Colors.white.withValues(alpha: 0.28))
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              selected ? activeIcon : icon,
              size: 20,
              color: selected ? Colors.white : Colors.white70,
            ),
            if (selected) ...[
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
