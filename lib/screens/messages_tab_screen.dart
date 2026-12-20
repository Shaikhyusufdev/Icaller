import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../services/messaging_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_page_route.dart';
import 'chat_screen.dart';

/// Tab 3: Frosted Glass Messages list (saved contacts -> demo chat screen).
class MessagesTabScreen extends StatelessWidget {
  final String myId;
  final void Function(String otherId, String otherUsername, bool isVideo)
      onStartCall;

  const MessagesTabScreen({
    super.key,
    required this.myId,
    required this.onStartCall,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(18, 14, 18, 10),
            child: Text(
              'Messages',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                letterSpacing: -0.6,
              ),
            ),
          ),
          Expanded(
            child: myId.isEmpty
                ? const Center(
                    child: CircularProgressIndicator(color: Colors.white))
                : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: FirebaseFirestore.instance
                        .collection('users')
                        .doc(myId)
                        .collection('contacts')
                        .orderBy('savedAt', descending: true)
                        .snapshots(),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(
                          child: CircularProgressIndicator(color: Colors.white),
                        );
                      }

                      final docs = snapshot.data?.docs ?? [];
                      if (docs.isEmpty) {
                        return Center(
                          child: GlassCard(
                            margin: const EdgeInsets.all(24),
                            padding: const EdgeInsets.all(28),
                            child: const Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.chat_bubble_outline_rounded,
                                    size: 46, color: Colors.white70),
                                SizedBox(height: 12),
                                Text(
                                  'Koi saved contact nahi hai',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  'Contacts save karte hi yahan chat ke liye dikhenge.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: AppTheme.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }

                      return ListView.builder(
                        padding: const EdgeInsets.only(bottom: 110),
                        itemCount: docs.length,
                        itemBuilder: (context, index) {
                          final data = docs[index].data();
                          final username = data['username'] as String? ?? 'User';
                          final displayName =
                              (data['displayName'] as String?)?.trim().isNotEmpty ==
                                      true
                                  ? data['displayName'] as String
                                  : username;

                          return GlassCard(
                            margin: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 5),
                            radius: 20,
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 4),
                              leading:
                                  InitialAvatar(label: displayName, size: 46),
                              title: Text(
                                displayName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                  fontSize: 15,
                                ),
                              ),
                              subtitle: _ChatSubtitle(
                                chatId: MessagingService.chatId(
                                    myId, docs[index].id),
                              ),
                              trailing: _UnreadBadge(
                                chatId: MessagingService.chatId(
                                    myId, docs[index].id),
                                myId: myId,
                              ),
                              onTap: () {
                                final doc = docs[index];
                                final phone = data['phone'] as String? ?? '';
                                Navigator.of(context).push(
                                  AppPageRoute(
                                    page: ChatScreen(
                                      contactName: displayName,
                                      contactUsername: username,
                                      myId: myId,
                                      otherId: doc.id,
                                      phone: phone,
                                      onStartCall: (isVideo) => onStartCall(
                                          doc.id, displayName, isVideo),
                                    ),
                                  ),
                                );
                              },
                            ),
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// Last message preview line under the contact name.
class _ChatSubtitle extends StatelessWidget {
  final String chatId;
  const _ChatSubtitle({required this.chatId});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: MessagingService.instance.chatDocStream(chatId),
      builder: (context, snap) {
        final last = snap.data?.data()?['lastMessage'] as String?;
        return Text(
          (last == null || last.isEmpty) ? 'Tap to start chatting' : last,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppTheme.textMuted,
            fontSize: 12.5,
          ),
        );
      },
    );
  }
}

/// Unread count bubble on the right side of the contact row.
class _UnreadBadge extends StatelessWidget {
  final String chatId;
  final String myId;
  const _UnreadBadge({required this.chatId, required this.myId});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: MessagingService.instance.chatDocStream(chatId),
      builder: (context, snap) {
        final unreadMap = snap.data?.data()?['unread'];
        final unread = unreadMap is Map ? (unreadMap[myId] ?? 0) : 0;
        final count = unread is num ? unread.toInt() : 0;
        if (count <= 0) return const SizedBox.shrink();
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFF0EA5E9),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            count > 99 ? '99+' : '$count',
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        );
      },
    );
  }
}
