import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import '../config/app_config.dart';
import '../services/signaling_service.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_press_button.dart';

/// Active Video / Audio Call screen.
/// Uses Stack(fit: StackFit.expand) so video fills 100% of the screen,
/// top bar stays at top, PiP stays top-right, and controls stay pinned at bottom.
class CallScreen extends StatefulWidget {
  final String? callId;
  final String myId;
  final String myUsername;
  final String otherUserId;
  final String otherUsername;
  final bool isVideo;
  final bool isCaller;

  const CallScreen({
    super.key,
    this.callId,
    required this.myId,
    required this.myUsername,
    required this.otherUserId,
    required this.otherUsername,
    required this.isVideo,
    required this.isCaller,
  });

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen>
    with SingleTickerProviderStateMixin {
  final SignalingService _signaling = SignalingService();
  final RTCVideoRenderer _localRenderer = RTCVideoRenderer();
  final RTCVideoRenderer _remoteRenderer = RTCVideoRenderer();

  String? _activeCallId;
  bool _isConnected = false;
  bool _isMuted = false;
  bool _isCameraOff = false;
  bool _isSpeakerOn = false;
  bool _isFinishing = false;

  Timer? _noAnswerTimer;
  Timer? _durationTimer;
  int _elapsedSeconds = 0;

  late final AnimationController _audioOrbController;

  @override
  void initState() {
    super.initState();
    _activeCallId = widget.callId;
    _isSpeakerOn = widget.isVideo;

    _audioOrbController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1700),
    )..repeat(reverse: true);

    _initCall();
  }

  Future<void> _initCall() async {
    await _localRenderer.initialize();
    await _remoteRenderer.initialize();

    _signaling.onAddRemoteStream = (MediaStream stream) {
      if (!mounted) return;
      _noAnswerTimer?.cancel();
      setState(() {
        _remoteRenderer.srcObject = stream;
        _isConnected = true;
      });
      _startDurationTimer();
    };

    _signaling.onCallEnded = () {
      _finishCall(remoteEnded: true);
    };

    try {
      final localStream =
          await _signaling.openUserMedia(isVideo: widget.isVideo);
      if (!mounted) return;
      setState(() {
        _localRenderer.srcObject = localStream;
      });
      await _signaling.toggleSpeaker(_isSpeakerOn);

      if (widget.isCaller) {
        _activeCallId = await _signaling.createCall(
          callerId: widget.myId,
          callerUsername: widget.myUsername,
          calleeId: widget.otherUserId,
          calleeUsername: widget.otherUsername,
          isVideo: widget.isVideo,
        );

        _noAnswerTimer = Timer(
          const Duration(seconds: AppConfig.noAnswerTimeoutSeconds),
          () async {
            if (!_isConnected && !_isFinishing) {
              if (_activeCallId != null) {
                await SignalingService.markMissed(_activeCallId!);
              }
              await _finishCall(isMissed: true);
            }
          },
        );
      } else if (_activeCallId != null) {
        await _signaling.acceptCall(callId: _activeCallId!);
        if (mounted) {
          setState(() => _isConnected = true);
          _startDurationTimer();
        }
      }
    } catch (e) {
      debugPrint('Call init error: $e');
      await _finishCall();
    }
  }

  void _startDurationTimer() {
    if (_durationTimer != null) return;
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => _elapsedSeconds++);
      }
    });
  }

  String _formatDuration(int totalSeconds) {
    final mins = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  Future<void> _finishCall({
    bool remoteEnded = false,
    bool isMissed = false,
  }) async {
    if (_isFinishing) return;
    _isFinishing = true;

    _noAnswerTimer?.cancel();
    _durationTimer?.cancel();

    if (!remoteEnded && !isMissed && _activeCallId != null) {
      await SignalingService.endCall(_activeCallId!);
    }

    await SignalingService.logRecentCall(
      myId: widget.myId,
      otherId: widget.otherUserId,
      otherUsername: widget.otherUsername,
      isVideo: widget.isVideo,
      direction: widget.isCaller ? 'outgoing' : 'incoming',
      isMissed: isMissed || (!widget.isCaller && !_isConnected),
    );

    await _signaling.dispose();
    await _localRenderer.dispose();
    await _remoteRenderer.dispose();

    if (mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  @override
  void dispose() {
    _noAnswerTimer?.cancel();
    _durationTimer?.cancel();
    _audioOrbController.dispose();
    if (!_isFinishing) {
      _signaling.dispose();
      _localRenderer.dispose();
      _remoteRenderer.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top;
    final bottomPad = MediaQuery.of(context).padding.bottom;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _finishCall();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SizedBox.expand(
          child: Stack(
            fit: StackFit.expand,
            children: [
              // 1. Full-screen remote video or clean gradient waiting/audio view
              if (widget.isVideo && _isConnected)
                RTCVideoView(
                  _remoteRenderer,
                  objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                )
              else
                _buildAudioOrWaitingView(),

              // 2. Subtle top scrim
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: topPad + 96,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.black.withValues(alpha: 0.55),
                        Colors.transparent,
                      ],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                  ),
                ),
              ),

              // 3. Top header bar
              Positioned(
                top: topPad + 8,
                left: 8,
                right: 8,
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => _finishCall(),
                      icon: const Icon(
                        Icons.chevron_left_rounded,
                        color: Colors.white,
                        size: 32,
                      ),
                    ),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            widget.otherUsername,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _isConnected
                                ? _formatDuration(_elapsedSeconds)
                                : (widget.isCaller
                                    ? 'Ringing...'
                                    : 'Connecting...'),
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: 13.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
              ),

              // 4. Local PiP video preview in top-right (well below header)
              if (widget.isVideo && !_isCameraOff)
                Positioned(
                  top: topPad + 76,
                  right: 16,
                  width: 108,
                  height: 152,
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.25),
                        width: 1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.4),
                          blurRadius: 12,
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: RTCVideoView(
                      _localRenderer,
                      mirror: true,
                      objectFit:
                          RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                    ),
                  ),
                ),

              // 5. Subtle bottom scrim
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                height: bottomPad + 140,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.55),
                      ],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                  ),
                ),
              ),

              // 6. Bottom pinned 4 circular control buttons
              Positioned(
                left: 20,
                right: 20,
                bottom: bottomPad + 28,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    if (widget.isVideo)
                      QuickActionIconButton(
                        icon: Icons.cameraswitch_rounded,
                        backgroundColor: Colors.black.withValues(alpha: 0.48),
                        iconColor: Colors.white,
                        size: 58,
                        radius: 29,
                        onTap: _signaling.switchCamera,
                      )
                    else
                      QuickActionIconButton(
                        icon: _isSpeakerOn
                            ? Icons.volume_up_rounded
                            : Icons.volume_down_rounded,
                        backgroundColor: _isSpeakerOn
                            ? Colors.white
                            : Colors.black.withValues(alpha: 0.48),
                        iconColor: _isSpeakerOn ? Colors.black : Colors.white,
                        size: 58,
                        radius: 29,
                        onTap: () {
                          setState(() => _isSpeakerOn = !_isSpeakerOn);
                          _signaling.toggleSpeaker(_isSpeakerOn);
                        },
                      ),
                    if (widget.isVideo)
                      QuickActionIconButton(
                        icon: _isCameraOff
                            ? Icons.videocam_off_rounded
                            : Icons.videocam_rounded,
                        backgroundColor: Colors.white,
                        iconColor:
                            _isCameraOff ? AppTheme.danger : Colors.black,
                        size: 58,
                        radius: 29,
                        onTap: () {
                          setState(() => _isCameraOff = !_isCameraOff);
                          _signaling.toggleCamera(_isCameraOff);
                        },
                      ),
                    QuickActionIconButton(
                      icon:
                          _isMuted ? Icons.mic_off_rounded : Icons.mic_rounded,
                      backgroundColor: Colors.white,
                      iconColor: _isMuted ? AppTheme.danger : Colors.black,
                      size: 58,
                      radius: 29,
                      onTap: () {
                        setState(() => _isMuted = !_isMuted);
                        _signaling.toggleMic(_isMuted);
                      },
                    ),
                    QuickActionIconButton(
                      icon: Icons.call_end_rounded,
                      backgroundColor: const Color(0xFFE53935),
                      borderColor: Colors.white.withValues(alpha: 0.25),
                      iconColor: Colors.white,
                      size: 58,
                      radius: 29,
                      onTap: () => _finishCall(),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAudioOrWaitingView() {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: AppTheme.incomingCallGradient,
      ),
      child: Center(
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.96, end: 1.05).animate(
            CurvedAnimation(
              parent: _audioOrbController,
              curve: Curves.easeInOut,
            ),
          ),
          child: Container(
            width: 132,
            height: 132,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.person_rounded,
              size: 76,
              color: Color(0xFFCBB9F6),
            ),
          ),
        ),
      ),
    );
  }
}
