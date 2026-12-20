import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:audioplayers/audioplayers.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../services/notification_helper.dart';
import '../services/prefs_service.dart';
import '../services/signaling_service.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_press_button.dart';
import '../widgets/app_page_route.dart';
import 'call_screen.dart';
import 'message_demo_screen.dart';

/// Incoming Call screen with soft sky->lavender->orchid gradient, concentric
/// pulsing rings, animated Decline & Answer squircle buttons, and reliable
/// ringtone playback (supports custom ringtone selected in Settings).
class IncomingCallScreen extends StatefulWidget {
  final String callId;
  final String callerId;
  final String callerUsername;
  final bool isVideo;

  const IncomingCallScreen({
    super.key,
    required this.callId,
    required this.callerId,
    required this.callerUsername,
    required this.isVideo,
  });

  @override
  State<IncomingCallScreen> createState() => _IncomingCallScreenState();
}

class _IncomingCallScreenState extends State<IncomingCallScreen>
    with TickerProviderStateMixin {
  final AudioPlayer _audioPlayer = AudioPlayer();
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _statusSub;
  bool _handled = false;

  late final AnimationController _pulseController;
  late final AnimationController _answerAnimController;
  late final AnimationController _declineAnimController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat();

    _answerAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat();

    _declineAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);

    _startRingtone();
    _watchCallStatus();
  }

  Future<void> _startRingtone() async {
    try {
      await _audioPlayer.setAudioContext(
        AudioContext(
          android: const AudioContextAndroid(
            isSpeakerphoneOn: true,
            stayAwake: true,
            contentType: AndroidContentType.sonification,
            usageType: AndroidUsageType.notificationRingtone,
            audioFocus: AndroidAudioFocus.gainTransientMayDuck,
          ),
        ),
      );
      await _audioPlayer.setVolume(1.0);
      await _audioPlayer.setReleaseMode(ReleaseMode.loop);

      final custom = await PrefsService.getCustomRingtone();
      final customPath = custom['path'];
      if (customPath != null &&
          customPath.isNotEmpty &&
          await File(customPath).exists()) {
        await _audioPlayer.play(DeviceFileSource(customPath));
      } else {
        await _audioPlayer.play(AssetSource(AppConfig.ringtoneAsset));
      }
    } catch (e) {
      debugPrint('Ringtone play error: $e');
      try {
        await _audioPlayer.play(AssetSource(AppConfig.ringtoneAsset));
      } catch (_) {}
    }
  }

  Future<void> _stopRingtoneAndNotification() async {
    try {
      await _audioPlayer.stop();
    } catch (_) {}
    await NotificationHelper.cancelIncomingCallNotification();
  }

  void _watchCallStatus() {
    _statusSub =
        SignalingService.watchCallStatus(widget.callId).listen((snap) async {
      if (!mounted || _handled) return;
      final data = snap.data();
      if (data == null) return;
      final status = data['status'] as String?;

      if (status == 'ended' || status == 'rejected' || status == 'missed') {
        _handled = true;
        await _stopRingtoneAndNotification();
        final profile = await PrefsService.getUserProfile();
        final myId = profile['id'] ?? '';
        await SignalingService.logRecentCall(
          myId: myId,
          otherId: widget.callerId,
          otherUsername: widget.callerUsername,
          isVideo: widget.isVideo,
          direction: 'incoming',
          isMissed: true,
        );
        if (mounted) {
          Navigator.of(context).popUntil((route) => route.isFirst);
        }
      }
    });
  }

  Future<void> _accept() async {
    if (_handled) return;
    _handled = true;
    await _statusSub?.cancel();
    await _stopRingtoneAndNotification();

    final profile = await PrefsService.getUserProfile();
    final myId = profile['id'] ?? '';
    final myUsername = profile['displayName'] ?? profile['username'] ?? 'User';

    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      AppPageRoute(
        page: CallScreen(
          callId: widget.callId,
          myId: myId,
          myUsername: myUsername,
          otherUserId: widget.callerId,
          otherUsername: widget.callerUsername,
          isVideo: widget.isVideo,
          isCaller: false,
        ),
      ),
    );
  }

  Future<void> _reject({bool openMessage = false}) async {
    if (_handled) return;
    _handled = true;
    await _statusSub?.cancel();
    await _stopRingtoneAndNotification();
    await SignalingService.rejectCall(widget.callId);

    final profile = await PrefsService.getUserProfile();
    final myId = profile['id'] ?? '';
    await SignalingService.logRecentCall(
      myId: myId,
      otherId: widget.callerId,
      otherUsername: widget.callerUsername,
      isVideo: widget.isVideo,
      direction: 'incoming',
      isMissed: true,
    );

    if (!mounted) return;
    if (openMessage) {
      Navigator.of(context).pushReplacement(
        AppPageRoute(
          page: MessageDemoScreen(
            contactName: widget.callerUsername,
            contactUsername: widget.callerUsername,
          ),
        ),
      );
    } else {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  @override
  void dispose() {
    _statusSub?.cancel();
    _pulseController.dispose();
    _answerAnimController.dispose();
    _declineAnimController.dispose();
    _audioPlayer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _reject();
      },
      child: Scaffold(
        body: SizedBox.expand(
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: AppTheme.incomingCallGradient,
            ),
            child: SafeArea(
              child: Column(
                children: [
                  const SizedBox(height: 54),
                  Text(
                    widget.isVideo ? 'Incoming Video Call' : 'Incoming Call',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const Spacer(),
                  SizedBox(
                    width: 260,
                    height: 260,
                    child: AnimatedBuilder(
                      animation: _pulseController,
                      builder: (_, __) {
                        return Stack(
                          alignment: Alignment.center,
                          children: [
                            _buildRing(_pulseController.value),
                            _buildRing((_pulseController.value + 0.33) % 1.0),
                            _buildRing((_pulseController.value + 0.66) % 1.0),
                            Container(
                              width: 150,
                              height: 150,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white,
                              ),
                              alignment: Alignment.center,
                              child: Container(
                                width: 126,
                                height: 126,
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Color(0xFFCBB9F6),
                                ),
                                child: const Icon(
                                  Icons.person_rounded,
                                  size: 86,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    widget.callerUsername,
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '@${widget.callerUsername}',
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                  ),
                  const Spacer(),
                  // Animated Decline & Answer squircle buttons
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 56),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Decline with subtle breathing scale + glow
                        AnimatedBuilder(
                          animation: _declineAnimController,
                          builder: (_, child) {
                            final scale =
                                0.96 + 0.06 * _declineAnimController.value;
                            return Transform.scale(scale: scale, child: child);
                          },
                          child: _SquircleCallButton(
                            icon: Icons.call_end_rounded,
                            label: 'Decline',
                            color: const Color(0xFFF03E3E),
                            onTap: () => _reject(),
                          ),
                        ),
                        // Answer with ring wiggle + bounce + pulsing halo
                        AnimatedBuilder(
                          animation: _answerAnimController,
                          builder: (_, child) {
                            final t = _answerAnimController.value;
                            final angle = math.sin(t * math.pi * 6) *
                                (1 - t) *
                                0.14;
                            final scale = 1.0 + math.sin(t * math.pi) * 0.08;
                            return Transform.rotate(
                              angle: angle,
                              child: Transform.scale(
                                scale: scale,
                                child: child,
                              ),
                            );
                          },
                          child: _SquircleCallButton(
                            icon: widget.isVideo
                                ? Icons.videocam_rounded
                                : Icons.call_rounded,
                            label: 'Answer',
                            color: const Color(0xFF4CD964),
                            showPulseHalo: true,
                            haloAnimation: _answerAnimController,
                            onTap: _accept,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 30),
                  GestureDetector(
                    onTap: () => _reject(openMessage: true),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.chat_bubble_rounded,
                          color: Colors.white,
                          size: 24,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Send message',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.92),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRing(double progress) {
    final size = 152 + 108 * progress;
    final opacity = (1.0 - progress).clamp(0.0, 1.0) * 0.42;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: Colors.white.withValues(alpha: opacity),
          width: 3,
        ),
      ),
    );
  }
}

class _SquircleCallButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final bool showPulseHalo;
  final Animation<double>? haloAnimation;

  const _SquircleCallButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.showPulseHalo = false,
    this.haloAnimation,
  });

  @override
  Widget build(BuildContext context) {
    Widget button = AnimatedPressButton(
      width: 68,
      height: 68,
      radius: 20,
      color: color,
      borderColor: Colors.white.withValues(alpha: 0.35),
      onTap: onTap,
      child: Icon(icon, color: Colors.white, size: 30),
    );

    if (showPulseHalo && haloAnimation != null) {
      button = Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: haloAnimation!,
            builder: (_, __) {
              final p = haloAnimation!.value;
              return Container(
                width: 68 + 26 * p,
                height: 68 + 26 * p,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20 + 10 * p),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: (1 - p) * 0.65),
                    width: 2.2,
                  ),
                ),
              );
            },
          ),
          button,
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(width: 96, height: 96, child: Center(child: button)),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.95),
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
