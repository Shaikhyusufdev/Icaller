import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_press_button.dart';

/// Frosted glass modal sheet showing call logs for a single contact.
class ContactCallLogsSheet extends StatelessWidget {
  final String myId;
  final String otherId;
  final String displayName;
  final String otherUsername;
  final String phone;
  final void Function(bool isVideo) onStartCall;

  const ContactCallLogsSheet({
    super.key,
    required this.myId,
    required this.otherId,
    required this.displayName,
    required this.otherUsername,
    required this.phone,
    required this.onStartCall,
  });

  static void show(
    BuildContext context, {
    required String myId,
    required String otherId,
    required String displayName,
    required String otherUsername,
    required String phone,
    required void Function(bool isVideo) onStartCall,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ContactCallLogsSheet(
        myId: myId,
        otherId: otherId,
        displayName: displayName,
        otherUsername: otherUsername,
        phone: phone,
        onStartCall: onStartCall,
      ),
    );
  }

  String _formatTimestamp(Timestamp? ts) {
    if (ts == null) return 'Just now';
    final dt = ts.toDate();
    final now = DateTime.now();
    final hour = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    if (dt.year == now.year && dt.month == now.month && dt.day == now.day) {
      return 'Today, $hour:$min';
    }
    return '${dt.day}/${dt.month}/${dt.year}, $hour:$min';
  }

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      radius: 26,
      blur: 24,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.72,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white30,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
              child: Row(
                children: [
                  InitialAvatar(label: displayName, size: 52),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          displayName,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          '@$otherUsername${phone.isNotEmpty ? ' • $phone' : ''}',
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  QuickActionIconButton(
                    icon: Icons.call_rounded,
                    backgroundColor: AppTheme.voiceGreen.withValues(alpha: 0.2),
                    borderColor: AppTheme.voiceGreen.withValues(alpha: 0.5),
                    iconColor: AppTheme.voiceGreen,
                    size: 42,
                    radius: 14,
                    onTap: () {
                      Navigator.pop(context);
                      onStartCall(false);
                    },
                  ),
                  const SizedBox(width: 8),
                  QuickActionIconButton(
                    icon: Icons.videocam_rounded,
                    backgroundColor: AppTheme.videoBlue.withValues(alpha: 0.2),
                    borderColor: AppTheme.videoBlue.withValues(alpha: 0.5),
                    iconColor: AppTheme.videoBlue,
                    size: 42,
                    radius: 14,
                    onTap: () {
                      Navigator.pop(context);
                      onStartCall(true);
                    },
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            const Padding(
              padding: EdgeInsets.fromLTRB(18, 12, 18, 6),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Call Logs',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.white70,
                  ),
                ),
              ),
            ),
            Flexible(
              child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: FirebaseFirestore.instance
                    .collection('users')
                    .doc(myId)
                    .collection('recentCalls')
                    .where('otherId', isEqualTo: otherId)
                    .limit(30)
                    .snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(
                          child:
                              CircularProgressIndicator(color: Colors.white)),
                    );
                  }

                  final docs =
                      List<QueryDocumentSnapshot<Map<String, dynamic>>>.from(
                    snapshot.data?.docs ?? [],
                  );
                  docs.sort((a, b) {
                    final ta = a.data()['timestamp'] as Timestamp?;
                    final tb = b.data()['timestamp'] as Timestamp?;
                    if (ta == null || tb == null) return 0;
                    return tb.compareTo(ta);
                  });

                  if (docs.isEmpty) {
                    return const Padding(
                      padding:
                          EdgeInsets.symmetric(vertical: 34, horizontal: 20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.history_rounded,
                              size: 36, color: Colors.white54),
                          SizedBox(height: 8),
                          Text(
                            'Abhi koi call log nahi hai',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  return ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(18, 4, 18, 22),
                    itemCount: docs.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final d = docs[index].data();
                      final isVideo = d['isVideo'] == true;
                      final isMissed = d['isMissed'] == true;
                      final isIncoming = d['direction'] == 'incoming';
                      final ts = d['timestamp'] as Timestamp?;

                      final label = isMissed
                          ? (isIncoming ? 'Missed Call' : 'No Answer')
                          : (isIncoming ? 'Incoming Call' : 'Outgoing Call');

                      final color = isMissed
                          ? const Color(0xFFFF8A8A)
                          : (isVideo
                              ? AppTheme.videoBlue
                              : AppTheme.voiceGreen);

                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: color.withValues(alpha: 0.16),
                          ),
                          child: Icon(
                            isIncoming
                                ? Icons.call_received_rounded
                                : Icons.call_made_rounded,
                            size: 18,
                            color: color,
                          ),
                        ),
                        title: Text(
                          '$label • ${isVideo ? 'Video' : 'Voice'}',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: isMissed
                                ? const Color(0xFFFF8A8A)
                                : Colors.white,
                          ),
                        ),
                        subtitle: Text(
                          _formatTimestamp(ts),
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.textMuted,
                          ),
                        ),
                        trailing: Icon(
                          isVideo
                              ? Icons.videocam_rounded
                              : Icons.call_rounded,
                          size: 18,
                          color: Colors.white60,
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
