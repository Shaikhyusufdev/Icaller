import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_press_button.dart';

/// Opened by tapping the contact's name/avatar in the Message screen.
/// Shows Edit Contact section at the top and full Call Logs underneath.
class ContactProfileLogsScreen extends StatefulWidget {
  final String myId;
  final String otherId;
  final String initialDisplayName;
  final String otherUsername;
  final String phone;
  final void Function(bool isVideo)? onStartCall;

  const ContactProfileLogsScreen({
    super.key,
    required this.myId,
    required this.otherId,
    required this.initialDisplayName,
    required this.otherUsername,
    required this.phone,
    this.onStartCall,
  });

  @override
  State<ContactProfileLogsScreen> createState() =>
      _ContactProfileLogsScreenState();
}

class _ContactProfileLogsScreenState extends State<ContactProfileLogsScreen> {
  late final TextEditingController _nameController;
  bool _saving = false;
  late String _currentName;

  @override
  void initState() {
    super.initState();
    _currentName = widget.initialDisplayName;
    _nameController = TextEditingController(text: _currentName);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _saveName() async {
    final newName = _nameController.text.trim();
    if (newName.isEmpty) return;

    setState(() => _saving = true);
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.myId)
          .collection('contacts')
          .doc(widget.otherId)
          .set({
        'displayName': newName,
        'username': widget.otherUsername,
        'phone': widget.phone,
        'savedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      HapticFeedback.lightImpact();
      if (!mounted) return;
      setState(() {
        _currentName = newName;
        _saving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Contact updated to $newName')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Update failed: $e')),
      );
    }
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
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Contact Info'),
      ),
      body: GlassBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              // Profile header + quick Voice/Video actions
              GlassCard(
                radius: 22,
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    InitialAvatar(label: _currentName, size: 70),
                    const SizedBox(height: 12),
                    Text(
                      _currentName,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '@${widget.otherUsername}${widget.phone.isNotEmpty ? ' • ${widget.phone}' : ''}',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTheme.textMuted,
                      ),
                    ),
                    if (widget.onStartCall != null) ...[
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: AnimatedPressButton(
                              height: 44,
                              radius: 14,
                              color:
                                  AppTheme.voiceGreen.withValues(alpha: 0.2),
                              borderColor:
                                  AppTheme.voiceGreen.withValues(alpha: 0.5),
                              onTap: () => widget.onStartCall!(false),
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.call_rounded,
                                      color: AppTheme.voiceGreen, size: 18),
                                  SizedBox(width: 6),
                                  Text(
                                    'Voice Call',
                                    style: TextStyle(
                                      color: AppTheme.voiceGreen,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: AnimatedPressButton(
                              height: 44,
                              radius: 14,
                              color:
                                  AppTheme.videoBlue.withValues(alpha: 0.2),
                              borderColor:
                                  AppTheme.videoBlue.withValues(alpha: 0.5),
                              onTap: () => widget.onStartCall!(true),
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.videocam_rounded,
                                      color: AppTheme.videoBlue, size: 18),
                                  SizedBox(width: 6),
                                  Text(
                                    'Video Call',
                                    style: TextStyle(
                                      color: AppTheme.videoBlue,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Edit Contact Name Card
              GlassCard(
                radius: 20,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Edit Contact Name',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white70,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _nameController,
                            style: const TextStyle(color: Colors.white),
                            decoration: const InputDecoration(
                              hintText: 'Display name',
                              prefixIcon: Icon(Icons.edit_outlined,
                                  color: Colors.white70, size: 20),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        AnimatedPressButton(
                          width: 78,
                          height: 48,
                          radius: 14,
                          color: Colors.white,
                          isLoading: _saving,
                          onTap: _saving ? null : _saveName,
                          child: const Text(
                            'Save',
                            style: TextStyle(
                              color: Color(0xFF1A2530),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              const Padding(
                padding: EdgeInsets.only(left: 4, bottom: 8),
                child: Text(
                  'Call Logs',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Colors.white70,
                  ),
                ),
              ),

              // Call Logs List
              StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: FirebaseFirestore.instance
                    .collection('users')
                    .doc(widget.myId)
                    .collection('recentCalls')
                    .where('otherId', isEqualTo: widget.otherId)
                    .limit(30)
                    .snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.all(28),
                      child: Center(
                        child: CircularProgressIndicator(color: Colors.white),
                      ),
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
                    return const GlassCard(
                      radius: 18,
                      padding: EdgeInsets.all(22),
                      child: Center(
                        child: Text(
                          'Abhi koi call log nahi hai',
                          style: TextStyle(color: Colors.white70, fontSize: 13.5),
                        ),
                      ),
                    );
                  }

                  return Column(
                    children: docs.map((doc) {
                      final d = doc.data();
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

                      return GlassCard(
                        margin: const EdgeInsets.only(bottom: 8),
                        radius: 16,
                        child: ListTile(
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
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
