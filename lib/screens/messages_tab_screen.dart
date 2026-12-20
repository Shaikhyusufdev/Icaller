import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../widgets/app_page_route.dart';
import 'message_demo_screen.dart';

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
                              subtitle: const Text(
                                'Tap to open demo chat',
                                style: TextStyle(
                                  color: AppTheme.textMuted,
                                  fontSize: 12.5,
                                ),
                              ),
                              trailing: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.24),
                                  ),
                                ),
                                child: const Text(
                                  'Demo',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              onTap: () {
                                final doc = docs[index];
                                final phone = data['phone'] as String? ?? '';
                                Navigator.of(context).push(
                                  AppPageRoute(
                                    page: MessageDemoScreen(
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
