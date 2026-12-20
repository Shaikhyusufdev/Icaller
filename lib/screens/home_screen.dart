import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/push_service.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_press_button.dart';
import '../widgets/app_page_route.dart';
import 'message_demo_screen.dart';

/// Tab 1: Fast Glassmorphic Home screen with:
/// - Top search bar
/// - Glowing animated Request popup bar (for incoming call/message requests)
/// - Recent Calls list (tap row -> Message screen; quick Voice/Video buttons)
/// - Saved Contacts list (tap row -> Message screen; quick Voice/Video buttons)
///
/// Searching an unsaved user and tapping Save / Call sends a Request first
/// instead of calling directly. Once accepted, both users are mutually saved.
class HomeScreen extends StatefulWidget {
  final String myId;
  final String myUsername;
  final String myDisplayName;
  final String myPhone;
  final void Function(String otherId, String otherUsername, bool isVideo)
      onStartCall;

  const HomeScreen({
    super.key,
    required this.myId,
    required this.myUsername,
    required this.myDisplayName,
    required this.myPhone,
    required this.onStartCall,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _searchController = TextEditingController();
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Map<String, dynamic>? _searchResult;
  bool _isSearching = false;
  bool _isAlreadySaved = false;
  String? _searchMessage;

  Future<void> _performSearch() async {
    final raw = _searchController.text.trim();
    final query = raw.toLowerCase();
    if (query.isEmpty) {
      setState(() {
        _searchResult = null;
        _searchMessage = null;
        _isAlreadySaved = false;
      });
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _isSearching = true;
      _searchResult = null;
      _searchMessage = null;
      _isAlreadySaved = false;
    });

    try {
      QuerySnapshot<Map<String, dynamic>> snap = await _db
          .collection('users')
          .where('username', isEqualTo: query)
          .limit(1)
          .get();

      if (snap.docs.isEmpty) {
        snap = await _db
            .collection('users')
            .where('phone', isEqualTo: raw)
            .limit(1)
            .get();
      }

      if (!mounted) return;
      if (snap.docs.isEmpty) {
        setState(() {
          _isSearching = false;
          _searchMessage = 'Koi user nahi mila.';
        });
        return;
      }

      final doc = snap.docs.first;
      if (doc.id == widget.myId) {
        setState(() {
          _isSearching = false;
          _searchMessage = 'Ye aapka apna account hai.';
        });
        return;
      }

      final contactDoc = await _db
          .collection('users')
          .doc(widget.myId)
          .collection('contacts')
          .doc(doc.id)
          .get();

      final data = doc.data();
      if (!mounted) return;
      setState(() {
        _isSearching = false;
        _isAlreadySaved = contactDoc.exists;
        _searchResult = {
          'id': doc.id,
          'username': data['username'] ?? '',
          'phone': data['phone'] ?? '',
        };
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSearching = false;
        _searchMessage = 'Search error: $e';
      });
    }
  }

  Future<void> _sendRequest({
    required Map<String, dynamic> targetUser,
    required String type, // 'call' | 'video' | 'save'
    String? customName,
  }) async {
    if (widget.myId.isEmpty) return;
    final targetId = targetUser['id'] as String;
    final targetUsername = targetUser['username'] as String? ?? 'User';

    await _db
        .collection('users')
        .doc(targetId)
        .collection('requests')
        .doc(widget.myId)
        .set({
      'fromId': widget.myId,
      'fromUsername': widget.myUsername,
      'fromDisplayName': widget.myDisplayName.isNotEmpty
          ? widget.myDisplayName
          : widget.myUsername,
      'fromPhone': widget.myPhone,
      'type': type,
      'customName': customName ?? targetUsername,
      'createdAt': FieldValue.serverTimestamp(),
    });

    // FCM push: "New request from <name>" on the receiver's phone
    PushService.sendRequestPush(fromId: widget.myId, toId: targetId);

    HapticFeedback.lightImpact();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '@$targetUsername ko request bhej di gayi hai! Accept hone par call lag sakega.',
        ),
      ),
    );
  }

  Future<void> _showSendSaveRequestDialog(Map<String, dynamic> user) async {
    final nameCtrl =
        TextEditingController(text: user['username'] as String? ?? '');
    bool sending = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            backgroundColor: const Color(0xFF1B2430),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
            ),
            title: const Text(
              'Send Contact Request',
              style:
                  TextStyle(fontWeight: FontWeight.w700, color: Colors.white),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Phone: ${user['phone'] ?? ''}',
                  style: const TextStyle(fontSize: 13, color: Colors.white70),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  autofocus: true,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Name / Username (editable)',
                    prefixIcon: Icon(Icons.person_outline_rounded,
                        color: Colors.white70),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: sending ? null : () => Navigator.pop(ctx),
                child: const Text('Cancel',
                    style: TextStyle(color: Colors.white70)),
              ),
              SizedBox(
                width: 112,
                child: AnimatedPressButton(
                  height: 40,
                  radius: 12,
                  color: Colors.white,
                  isLoading: sending,
                  onTap: sending
                      ? null
                      : () async {
                          setDialogState(() => sending = true);
                          final customName = nameCtrl.text.trim().isNotEmpty
                              ? nameCtrl.text.trim()
                              : (user['username'] as String? ?? 'User');
                          await _sendRequest(
                            targetUser: user,
                            type: 'save',
                            customName: customName,
                          );
                          if (ctx.mounted) Navigator.pop(ctx);
                        },
                  child: const Text(
                    'Send Request',
                    style: TextStyle(
                      color: Color(0xFF1A2530),
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _openMessageScreen({
    required String otherId,
    required String displayName,
    required String username,
    required String phone,
  }) {
    Navigator.of(context).push(
      AppPageRoute(
        page: MessageDemoScreen(
          contactName: displayName,
          contactUsername: username,
          myId: widget.myId,
          otherId: otherId,
          phone: phone,
          onStartCall: (isVideo) =>
              widget.onStartCall(otherId, displayName, isVideo),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        slivers: [
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(18, 14, 18, 8),
              child: Text(
                'Icaller nox',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  letterSpacing: -0.6,
                ),
              ),
            ),
          ),

          // Glass Search Bar
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: GlassCard(
                radius: 22,
                padding: const EdgeInsets.fromLTRB(6, 4, 6, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        style: const TextStyle(color: Colors.white),
                        cursorColor: Colors.white,
                        onChanged: (_) => setState(() {}),
                        onSubmitted: (_) => _performSearch(),
                        decoration: InputDecoration(
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          hintText: 'Search username or number...',
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            color: Colors.white70,
                          ),
                          suffixIcon: _searchController.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.close_rounded,
                                      color: Colors.white70, size: 18),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() {
                                      _searchResult = null;
                                      _searchMessage = null;
                                    });
                                  },
                                )
                              : null,
                        ),
                      ),
                    ),
                    AnimatedPressButton(
                      width: 44,
                      height: 44,
                      radius: 16,
                      color: Colors.white.withValues(alpha: 0.22),
                      isLoading: _isSearching,
                      onTap: _isSearching ? null : _performSearch,
                      child: const Icon(
                        Icons.arrow_forward_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Glowing Animated Incoming Request Popup Bar
          if (widget.myId.isNotEmpty)
            SliverToBoxAdapter(
              child: _PendingRequestsBar(
                myId: widget.myId,
                myUsername: widget.myUsername,
                myDisplayName: widget.myDisplayName,
                myPhone: widget.myPhone,
              ),
            ),

          // Search Result Glass Card
          SliverToBoxAdapter(
            child: AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              child: (_searchResult != null || _searchMessage != null)
                  ? GlassCard(
                      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      padding: const EdgeInsets.all(12),
                      radius: 20,
                      borderColor: Colors.white.withValues(alpha: 0.35),
                      child: _searchMessage != null
                          ? Text(
                              _searchMessage!,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 13.5,
                              ),
                            )
                          : Column(
                              children: [
                                Row(
                                  children: [
                                InitialAvatar(
                                  label: _searchResult!['username'],
                                  size: 42,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '@${_searchResult!['username']}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: Colors.white,
                                        ),
                                      ),
                                      Text(
                                        _isAlreadySaved
                                            ? 'Connected • ${_searchResult!['phone']}'
                                            : 'Not connected • Request required',
                                        style: const TextStyle(
                                          color: AppTheme.textMuted,
                                          fontSize: 11.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                if (!_isAlreadySaved)
                                  Expanded(
                                    child: AnimatedPressButton(
                                      height: 40,
                                      radius: 12,
                                      color: Colors.white,
                                      onTap: () => _showSendSaveRequestDialog(
                                          _searchResult!),
                                      child: const Text(
                                        'Send Request',
                                        style: TextStyle(
                                          color: Color(0xFF1A2530),
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  )
                                else
                                  const Spacer(),
                                const SizedBox(width: 10),
                                QuickActionIconButton(
                                  icon: Icons.call_rounded,
                                  backgroundColor:
                                      AppTheme.voiceGreen.withValues(alpha: 0.2),
                                  borderColor: AppTheme.voiceGreen
                                      .withValues(alpha: 0.5),
                                  iconColor: AppTheme.voiceGreen,
                                  size: 40,
                                  radius: 12,
                                  onTap: () {
                                    if (_isAlreadySaved) {
                                      widget.onStartCall(
                                        _searchResult!['id'],
                                        _searchResult!['username'],
                                        false,
                                      );
                                    } else {
                                      _sendRequest(
                                        targetUser: _searchResult!,
                                        type: 'call',
                                      );
                                    }
                                  },
                                ),
                                const SizedBox(width: 10),
                                QuickActionIconButton(
                                  icon: Icons.videocam_rounded,
                                  backgroundColor:
                                      AppTheme.videoBlue.withValues(alpha: 0.2),
                                  borderColor:
                                      AppTheme.videoBlue.withValues(alpha: 0.5),
                                  iconColor: AppTheme.videoBlue,
                                  size: 40,
                                  radius: 12,
                                  onTap: () {
                                    if (_isAlreadySaved) {
                                      widget.onStartCall(
                                        _searchResult!['id'],
                                        _searchResult!['username'],
                                        true,
                                      );
                                    } else {
                                      _sendRequest(
                                        targetUser: _searchResult!,
                                        type: 'video',
                                      );
                                    }
                                  },
                                ),
                                  ],
                                ),
                              ],
                            ),
                    )
                  : const SizedBox.shrink(),
            ),
          ),

          // Recent Calls Section
          if (widget.myId.isNotEmpty)
            SliverToBoxAdapter(
              child: _RecentCallsSection(
                myId: widget.myId,
                onStartCall: widget.onStartCall,
                onTapRow: _openMessageScreen,
              ),
            ),

          // Saved Contacts Header
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(18, 16, 18, 8),
              child: Text(
                'Saved Contacts',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Colors.white70,
                ),
              ),
            ),
          ),

          if (widget.myId.isNotEmpty) _buildSavedContactsSliver(),
          const SliverToBoxAdapter(child: SizedBox(height: 110)),
        ],
      ),
    );
  }

  Widget _buildSavedContactsSliver() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _db
          .collection('users')
          .doc(widget.myId)
          .collection('contacts')
          .orderBy('savedAt', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(28),
              child: Center(
                  child: CircularProgressIndicator(color: Colors.white)),
            ),
          );
        }

        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) {
          return const SliverToBoxAdapter(
            child: GlassCard(
              margin: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              padding: EdgeInsets.all(20),
              child: Text(
                'Abhi koi saved contact nahi hai. Upar search karke Request bhejein.',
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
            ),
          );
        }

        return SliverList.builder(
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final doc = docs[index];
            final data = doc.data();
            final username = data['username'] as String? ?? 'User';
            final displayName =
                (data['displayName'] as String?)?.trim().isNotEmpty == true
                    ? data['displayName'] as String
                    : username;
            final phone = data['phone'] as String? ?? '';

            return GlassCard(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
              radius: 20,
              child: ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                leading: InitialAvatar(label: displayName, size: 46),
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
                      backgroundColor:
                          AppTheme.voiceGreen.withValues(alpha: 0.2),
                      borderColor: AppTheme.voiceGreen.withValues(alpha: 0.5),
                      iconColor: AppTheme.voiceGreen,
                      size: 38,
                      radius: 12,
                      onTap: () =>
                          widget.onStartCall(doc.id, displayName, false),
                    ),
                    const SizedBox(width: 8),
                    QuickActionIconButton(
                      icon: Icons.videocam_rounded,
                      backgroundColor:
                          AppTheme.videoBlue.withValues(alpha: 0.2),
                      borderColor: AppTheme.videoBlue.withValues(alpha: 0.5),
                      iconColor: AppTheme.videoBlue,
                      size: 38,
                      radius: 12,
                      onTap: () =>
                          widget.onStartCall(doc.id, displayName, true),
                    ),
                  ],
                ),
                onTap: () => _openMessageScreen(
                  otherId: doc.id,
                  displayName: displayName,
                  username: username,
                  phone: phone,
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// Glowing animated horizontal request notification bar at top of Home.
class _PendingRequestsBar extends StatefulWidget {
  final String myId;
  final String myUsername;
  final String myDisplayName;
  final String myPhone;

  const _PendingRequestsBar({
    required this.myId,
    required this.myUsername,
    required this.myDisplayName,
    required this.myPhone,
  });

  @override
  State<_PendingRequestsBar> createState() => _PendingRequestsBarState();
}

class _PendingRequestsBarState extends State<_PendingRequestsBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _glowController;

  @override
  void initState() {
    super.initState();
    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _glowController.dispose();
    super.dispose();
  }

  Future<void> _acceptRequest(
      String docId, Map<String, dynamic> reqData) async {
    final db = FirebaseFirestore.instance;
    final fromId = reqData['fromId'] as String? ?? docId;
    final fromUsername = reqData['fromUsername'] as String? ?? 'User';
    final fromDisplay = reqData['fromDisplayName'] as String? ?? fromUsername;
    final fromPhone = reqData['fromPhone'] as String? ?? '';
    final customNameForMe = reqData['customName'] as String? ?? widget.myUsername;

    // Mutual save: add requester to my contacts and me to requester's contacts
    await db
        .collection('users')
        .doc(widget.myId)
        .collection('contacts')
        .doc(fromId)
        .set({
      'username': fromUsername,
      'displayName': fromDisplay,
      'phone': fromPhone,
      'savedAt': FieldValue.serverTimestamp(),
    });

    await db
        .collection('users')
        .doc(fromId)
        .collection('contacts')
        .doc(widget.myId)
        .set({
      'username': widget.myUsername,
      'displayName': customNameForMe.isNotEmpty
          ? customNameForMe
          : (widget.myDisplayName.isNotEmpty
              ? widget.myDisplayName
              : widget.myUsername),
      'phone': widget.myPhone,
      'savedAt': FieldValue.serverTimestamp(),
    });

    await db
        .collection('users')
        .doc(widget.myId)
        .collection('requests')
        .doc(docId)
        .delete();

    HapticFeedback.lightImpact();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('@$fromUsername ab aapke contacts me added hai!')),
    );
  }

  Future<void> _declineRequest(String docId) async {
    await FirebaseFirestore.instance
        .collection('users')
        .doc(widget.myId)
        .collection('requests')
        .doc(docId)
        .delete();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(widget.myId)
          .collection('requests')
          .snapshots(),
      builder: (context, snapshot) {
        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) return const SizedBox.shrink();

        return Column(
          children: docs.map((doc) {
            final data = doc.data();
            final fromUsername = data['fromUsername'] as String? ?? 'User';
            final type = data['type'] as String? ?? 'call';
            final icon = type == 'video'
                ? Icons.videocam_rounded
                : (type == 'save'
                    ? Icons.person_add_alt_1_rounded
                    : Icons.call_rounded);
            final label = type == 'video'
                ? 'Video call request'
                : (type == 'save' ? 'Contact request' : 'Call request');

            return AnimatedBuilder(
              animation: _glowController,
              builder: (_, child) {
                final t = _glowController.value;
                return Container(
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppTheme.accentPrimary.withValues(alpha: 0.16 + 0.1 * t),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: AppTheme.accentPrimary
                          .withValues(alpha: 0.45 + 0.45 * t),
                      width: 1.3,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.accentPrimary
                            .withValues(alpha: 0.18 + 0.25 * t),
                        blurRadius: 10 + 10 * t,
                      ),
                    ],
                  ),
                  child: child,
                );
              },
              child: Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppTheme.accentPrimary.withValues(alpha: 0.25),
                    ),
                    child: Icon(icon, color: Colors.white, size: 16),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '@$fromUsername',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                          ),
                        ),
                        Text(
                          label,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  QuickActionIconButton(
                    icon: Icons.close_rounded,
                    backgroundColor: AppTheme.danger.withValues(alpha: 0.22),
                    borderColor: AppTheme.danger.withValues(alpha: 0.5),
                    iconColor: const Color(0xFFFF8A8A),
                    size: 32,
                    radius: 10,
                    onTap: () => _declineRequest(doc.id),
                  ),
                  const SizedBox(width: 6),
                  QuickActionIconButton(
                    icon: Icons.check_rounded,
                    backgroundColor:
                        AppTheme.voiceGreen.withValues(alpha: 0.25),
                    borderColor: AppTheme.voiceGreen.withValues(alpha: 0.6),
                    iconColor: AppTheme.voiceGreen,
                    size: 32,
                    radius: 10,
                    onTap: () => _acceptRequest(doc.id, data),
                  ),
                ],
              ),
            );
          }).toList(),
        );
      },
    );
  }
}

class _RecentCallsSection extends StatelessWidget {
  final String myId;
  final void Function(String otherId, String otherUsername, bool isVideo)
      onStartCall;
  final void Function({
    required String otherId,
    required String displayName,
    required String username,
    required String phone,
  }) onTapRow;

  const _RecentCallsSection({
    required this.myId,
    required this.onStartCall,
    required this.onTapRow,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(myId)
          .collection('recentCalls')
          .orderBy('timestamp', descending: true)
          .limit(30)
          .snapshots(),
      builder: (context, snapshot) {
        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) return const SizedBox.shrink();

        final Map<String, Map<String, dynamic>> deduped = {};
        for (final doc in docs) {
          final d = doc.data();
          final otherId = d['otherId'] as String? ?? '';
          if (otherId.isEmpty || deduped.containsKey(otherId)) continue;
          deduped[otherId] = d;
          if (deduped.length >= 10) break;
        }

        final items = deduped.values.toList();
        if (items.isEmpty) return const SizedBox.shrink();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(18, 6, 18, 8),
              child: Text(
                'Recent Calls',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Colors.white70,
                ),
              ),
            ),
            ...items.map((item) {
              final otherId = item['otherId'] as String? ?? '';
              final username = item['otherUsername'] as String? ?? 'User';
              final isVideo = item['isVideo'] == true;
              final isMissed = item['isMissed'] == true;
              final isIncoming = item['direction'] == 'incoming';

              return GlassCard(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                radius: 18,
                child: ListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                  leading: InitialAvatar(label: username, size: 42),
                  title: Text(
                    username,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14.5,
                      color: isMissed ? const Color(0xFFFF8A8A) : Colors.white,
                    ),
                  ),
                  subtitle: Row(
                    children: [
                      Icon(
                        isIncoming
                            ? Icons.call_received_rounded
                            : Icons.call_made_rounded,
                        size: 13,
                        color: isMissed
                            ? const Color(0xFFFF8A8A)
                            : AppTheme.voiceGreen,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isMissed
                            ? 'Missed'
                            : (isVideo ? 'Video call' : 'Voice call'),
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ],
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      QuickActionIconButton(
                        icon: Icons.call_rounded,
                        backgroundColor:
                            AppTheme.voiceGreen.withValues(alpha: 0.2),
                        borderColor: AppTheme.voiceGreen.withValues(alpha: 0.5),
                        iconColor: AppTheme.voiceGreen,
                        size: 34,
                        radius: 10,
                        onTap: () => onStartCall(otherId, username, false),
                      ),
                      const SizedBox(width: 6),
                      QuickActionIconButton(
                        icon: Icons.videocam_rounded,
                        backgroundColor:
                            AppTheme.videoBlue.withValues(alpha: 0.2),
                        borderColor: AppTheme.videoBlue.withValues(alpha: 0.5),
                        iconColor: AppTheme.videoBlue,
                        size: 34,
                        radius: 10,
                        onTap: () => onStartCall(otherId, username, true),
                      ),
                    ],
                  ),
                  onTap: () => onTapRow(
                    otherId: otherId,
                    displayName: username,
                    username: username,
                    phone: '',
                  ),
                ),
              );
            }),
          ],
        );
      },
    );
  }
}
