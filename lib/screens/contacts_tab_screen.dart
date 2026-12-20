import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_press_button.dart';
import '../widgets/app_page_route.dart';
import 'message_demo_screen.dart';

/// Tab 2: Fast Glass Contacts list (tap row -> Message screen with Call/Info).
class ContactsTabScreen extends StatelessWidget {
  final String myId;
  final void Function(String otherId, String otherUsername, bool isVideo)
      onStartCall;

  const ContactsTabScreen({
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
              'Contacts',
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
                        return const Center(
                          child: GlassCard(
                            margin: EdgeInsets.all(24),
                            padding: EdgeInsets.all(28),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.people_outline_rounded,
                                    size: 46, color: Colors.white70),
                                SizedBox(height: 12),
                                Text(
                                  'Abhi koi saved contact nahi hai',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  'Home tab se username ya phone search karke Request bhejein',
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
                          final doc = docs[index];
                          final data = doc.data();
                          final username = data['username'] as String? ?? 'User';
                          final displayName =
                              (data['displayName'] as String?)?.trim().isNotEmpty ==
                                      true
                                  ? data['displayName'] as String
                                  : username;
                          final phone = data['phone'] as String? ?? '';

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
                              subtitle: Text(
                                phone.isNotEmpty ? phone : '@$username',
                                style: const TextStyle(
                                  color: AppTheme.textMuted,
                                  fontSize: 12.5,
                                ),
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  QuickActionIconButton(
                                    icon: Icons.call_rounded,
                                    backgroundColor: AppTheme.voiceGreen
                                        .withValues(alpha: 0.2),
                                    borderColor: AppTheme.voiceGreen
                                        .withValues(alpha: 0.5),
                                    iconColor: AppTheme.voiceGreen,
                                    size: 38,
                                    radius: 12,
                                    onTap: () => onStartCall(
                                        doc.id, displayName, false),
                                  ),
                                  const SizedBox(width: 8),
                                  QuickActionIconButton(
                                    icon: Icons.videocam_rounded,
                                    backgroundColor: AppTheme.videoBlue
                                        .withValues(alpha: 0.2),
                                    borderColor: AppTheme.videoBlue
                                        .withValues(alpha: 0.5),
                                    iconColor: AppTheme.videoBlue,
                                    size: 38,
                                    radius: 12,
                                    onTap: () =>
                                        onStartCall(doc.id, displayName, true),
                                  ),
                                ],
                              ),
                              onTap: () {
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
