import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/messaging_service.dart';
import '../services/notification_helper.dart';
import '../services/prefs_service.dart';
import '../services/push_service.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_press_button.dart';
import '../widgets/app_page_route.dart';
import 'call_screen.dart';
import 'contact_profile_logs_screen.dart';

/// Real-time Firestore chat (replaces MessageDemoScreen).
/// - Top bar: contact name/avatar (tap -> Edit Contact + Call Logs)
/// - Top-right: Voice & Video call icons
class ChatScreen extends StatefulWidget {
  final String contactName;
  final String contactUsername;
  final String myId;
  final String otherId;
  final String? phone;
  final void Function(bool isVideo)? onStartCall;

  const ChatScreen({
    super.key,
    required this.contactName,
    required this.contactUsername,
    required this.myId,
    required this.otherId,
    this.phone,
    this.onStartCall,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _msgController = TextEditingController();
  late final String _chatId;
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _stream;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _sub;

  @override
  void initState() {
    super.initState();
    _chatId = MessagingService.chatId(widget.myId, widget.otherId);
    PushService.activeChatId = _chatId;
    NotificationHelper.cancelMessageNotification(_chatId);
    MessagingService.instance.markRead(_chatId, widget.myId);

    _stream =
        MessagingService.instance.messagesStream(_chatId).asBroadcastStream();

    // New message from the other user while chat is open -> mark read
    _sub = _stream.listen((snap) {
      if (snap.docs.isEmpty || snap.metadata.hasPendingWrites) return;
      final last = snap.docs.first.data();
      if (last['senderId'] != widget.myId) {
        MessagingService.instance.markRead(_chatId, widget.myId);
        NotificationHelper.cancelMessageNotification(_chatId);
      }
    });
  }

  Future<void> _send() async {
    final text = _msgController.text.trim();
    if (text.isEmpty) return;
    _msgController.clear();
    HapticFeedback.lightImpact();
    try {
      await MessagingService.instance.sendMessage(
        myId: widget.myId,
        otherId: widget.otherId,
        text: text,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Message send nahi hua: $e')),
      );
    }
  }

  Future<void> _startCall(bool isVideo) async {
    if (widget.onStartCall != null) {
      widget.onStartCall!(isVideo);
      return;
    }
    final profile = await PrefsService.getUserProfile();
    if (!mounted) return;
    final myName =
        (profile['displayName'] ?? profile['username'] ?? '').toString();
    Navigator.of(context).push(
      AppPageRoute(
        page: CallScreen(
          myId: widget.myId,
          myUsername: myName,
          otherUserId: widget.otherId,
          otherUsername: widget.contactName,
          isVideo: isVideo,
          isCaller: true,
        ),
      ),
    );
  }

  void _openContactProfileLogs() {
    if (widget.myId.isEmpty || widget.otherId.isEmpty) return;
    Navigator.of(context).push(
      AppPageRoute(
        page: ContactProfileLogsScreen(
          myId: widget.myId,
          otherId: widget.otherId,
          initialDisplayName: widget.contactName,
          otherUsername: widget.contactUsername,
          phone: widget.phone ?? '',
          onStartCall: widget.onStartCall,
        ),
      ),
    );
  }

  String _time(Timestamp? ts) {
    if (ts == null) return '';
    final d = ts.toDate();
    final h = d.hour.toString().padLeft(2, '0');
    final m = d.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  @override
  void dispose() {
    _sub?.cancel();
    if (PushService.activeChatId == _chatId) PushService.activeChatId = null;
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
          QuickActionIconButton(
            icon: Icons.call_rounded,
            backgroundColor: AppTheme.voiceGreen.withValues(alpha: 0.2),
            borderColor: AppTheme.voiceGreen.withValues(alpha: 0.5),
            iconColor: AppTheme.voiceGreen,
            size: 36,
            radius: 12,
            onTap: () => _startCall(false),
          ),
          const SizedBox(width: 8),
          QuickActionIconButton(
            icon: Icons.videocam_rounded,
            backgroundColor: AppTheme.videoBlue.withValues(alpha: 0.2),
            borderColor: AppTheme.videoBlue.withValues(alpha: 0.5),
            iconColor: AppTheme.videoBlue,
            size: 36,
            radius: 12,
            onTap: () => _startCall(true),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: GlassBackground(
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: _stream,
                  builder: (context, snap) {
                    if (snap.hasError) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            'Error: ${snap.error}',
                            style: const TextStyle(color: Colors.redAccent),
                          ),
                        ),
                      );
                    }
                    if (!snap.hasData) {
                      return const Center(
                        child: CircularProgressIndicator(color: Colors.white),
                      );
                    }
                    final docs = snap.data!.docs;
                    if (docs.isEmpty) {
                      return const Center(
                        child: Text(
                          'Abhi koi message nahi. Hi bolo 👋',
                          style: TextStyle(color: Colors.white70),
                        ),
                      );
                    }
                    return ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.fromLTRB(16, 70, 16, 8),
                      itemCount: docs.length,
                      itemBuilder: (context, index) {
                        final m = docs[index].data();
                        final isMe = m['senderId'] == widget.myId;
                        return _MessageBubble(
                          text: (m['text'] ?? '') as String,
                          time: _time(m['createdAt'] as Timestamp?),
                          isMe: isMe,
                        );
                      },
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
                        minLines: 1,
                        maxLines: 4,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          hintText: 'Message likho...',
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

class _MessageBubble extends StatelessWidget {
  final String text;
  final String time;
  final bool isMe;

  const _MessageBubble({
    required this.text,
    required this.time,
    required this.isMe,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.74,
        ),
        decoration: BoxDecoration(
          color: isMe
              ? Colors.white.withValues(alpha: 0.9)
              : Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(18).copyWith(
            bottomRight: isMe ? const Radius.circular(4) : null,
            bottomLeft: !isMe ? const Radius.circular(4) : null,
          ),
          border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              text,
              style: TextStyle(
                color: isMe ? const Color(0xFF1A2530) : Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              time,
              style: TextStyle(
                color: isMe ? Colors.black54 : AppTheme.textMuted,
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
