import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_press_button.dart';
import '../widgets/app_page_route.dart';
import 'contact_profile_logs_screen.dart';

/// Frosted glass Message screen.
/// - Top bar has contact name/avatar (tap -> Edit Contact + Call Logs screen)
/// - Opposite side (top-right) has quick Voice Call & Video Call icons.
class MessageDemoScreen extends StatefulWidget {
  final String contactName;
  final String contactUsername;
  final String? myId;
  final String? otherId;
  final String? phone;
  final void Function(bool isVideo)? onStartCall;

  const MessageDemoScreen({
    super.key,
    required this.contactName,
    required this.contactUsername,
    this.myId,
    this.otherId,
    this.phone,
    this.onStartCall,
  });

  @override
  State<MessageDemoScreen> createState() => _MessageDemoScreenState();
}

class _MessageDemoScreenState extends State<MessageDemoScreen> {
  final TextEditingController _msgController = TextEditingController();
  final List<_DemoMessage> _messages = [];

  @override
  void initState() {
    super.initState();
    _messages.add(
      _DemoMessage(
        text: 'Hey! Ye messaging screen abhi demo mode me hai.',
        isMe: false,
        time: 'Now',
      ),
    );
  }

  void _send() {
    final text = _msgController.text.trim();
    if (text.isEmpty) return;
    _msgController.clear();
    setState(() {
      _messages.add(_DemoMessage(text: text, isMe: true, time: 'Now'));
    });
  }

  void _openContactProfileLogs() {
    if (widget.myId == null ||
        widget.myId!.isEmpty ||
        widget.otherId == null ||
        widget.otherId!.isEmpty) {
      return;
    }
    Navigator.of(context).push(
      AppPageRoute(
        page: ContactProfileLogsScreen(
          myId: widget.myId!,
          otherId: widget.otherId!,
          initialDisplayName: widget.contactName,
          otherUsername: widget.contactUsername,
          phone: widget.phone ?? '',
          onStartCall: widget.onStartCall,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _msgController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        titleSpacing: 0,
        title: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _openContactProfileLogs,
          child: Row(
            children: [
              InitialAvatar(label: widget.contactName, size: 36),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.contactName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      '@${widget.contactUsername} • Tap for info',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppTheme.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          if (widget.onStartCall != null) ...[
            QuickActionIconButton(
              icon: Icons.call_rounded,
              backgroundColor: AppTheme.voiceGreen.withValues(alpha: 0.2),
              borderColor: AppTheme.voiceGreen.withValues(alpha: 0.5),
              iconColor: AppTheme.voiceGreen,
              size: 36,
              radius: 12,
              onTap: () => widget.onStartCall!(false),
            ),
            const SizedBox(width: 8),
            QuickActionIconButton(
              icon: Icons.videocam_rounded,
              backgroundColor: AppTheme.videoBlue.withValues(alpha: 0.2),
              borderColor: AppTheme.videoBlue.withValues(alpha: 0.5),
              iconColor: AppTheme.videoBlue,
              size: 36,
              radius: 12,
              onTap: () => widget.onStartCall!(true),
            ),
            const SizedBox(width: 12),
          ],
        ],
      ),
      body: GlassBackground(
        child: SafeArea(
          child: Column(
            children: [
              GlassCard(
                margin: const EdgeInsets.fromLTRB(14, 4, 14, 8),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                radius: 14,
                child: const Row(
                  children: [
                    Icon(Icons.info_outline_rounded,
                        size: 16, color: AppTheme.warning),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Demo Preview — Real-time chat jald aayega.',
                        style: TextStyle(fontSize: 12, color: Colors.white70),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _messages.length,
                  itemBuilder: (context, index) {
                    final m = _messages[index];
                    return Align(
                      alignment:
                          m.isMe ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.of(context).size.width * 0.74,
                        ),
                        decoration: BoxDecoration(
                          color: m.isMe
                              ? Colors.white.withValues(alpha: 0.9)
                              : Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(18).copyWith(
                            bottomRight:
                                m.isMe ? const Radius.circular(4) : null,
                            bottomLeft:
                                !m.isMe ? const Radius.circular(4) : null,
                          ),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              m.text,
                              style: TextStyle(
                                color: m.isMe
                                    ? const Color(0xFF1A2530)
                                    : Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              m.time,
                              style: TextStyle(
                                color: m.isMe
                                    ? Colors.black54
                                    : AppTheme.textMuted,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              GlassCard(
                margin: const EdgeInsets.fromLTRB(14, 4, 14, 12),
                padding: const EdgeInsets.fromLTRB(10, 6, 8, 6),
                radius: 24,
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _msgController,
                        style: const TextStyle(color: Colors.white),
                        cursorColor: Colors.white,
                        onSubmitted: (_) => _send(),
                        decoration: const InputDecoration(
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          hintText: 'Type a demo message...',
                        ),
                      ),
                    ),
                    QuickActionIconButton(
                      icon: Icons.send_rounded,
                      backgroundColor: Colors.white,
                      iconColor: const Color(0xFF1A2530),
                      size: 42,
                      radius: 21,
                      onTap: _send,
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
}

class _DemoMessage {
  final String text;
  final bool isMe;
  final String time;

  _DemoMessage({required this.text, required this.isMe, required this.time});
}
