import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../services/prefs_service.dart';
import '../services/push_service.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_press_button.dart';
import '../widgets/app_page_route.dart';
import 'user_setup_screen.dart';

/// Tab 4: Frosted Glass Settings screen with Edit Profile, Custom Ringtone picker
/// (with preview & reset), App Version, and Logout. Background service row removed
/// because all permissions are enforced at app startup in PermissionGateScreen.
class SettingsTabScreen extends StatefulWidget {
  final String myId;
  final String myUsername;
  final String myDisplayName;
  final String myPhone;
  final VoidCallback onProfileUpdated;

  const SettingsTabScreen({
    super.key,
    required this.myId,
    required this.myUsername,
    required this.myDisplayName,
    required this.myPhone,
    required this.onProfileUpdated,
  });

  @override
  State<SettingsTabScreen> createState() => _SettingsTabScreenState();
}

class _SettingsTabScreenState extends State<SettingsTabScreen> {
  final AudioPlayer _previewPlayer = AudioPlayer();
  String? _ringtonePath;
  String _ringtoneName = 'Default ringtone';
  bool _isPlayingPreview = false;

  @override
  void initState() {
    super.initState();
    _loadRingtone();
    _previewPlayer.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _isPlayingPreview = false);
    });
  }

  Future<void> _loadRingtone() async {
    final data = await PrefsService.getCustomRingtone();
    if (!mounted) return;
    setState(() {
      _ringtonePath = data['path'];
      _ringtoneName =
          (data['name']?.isNotEmpty == true) ? data['name']! : 'Default ringtone';
    });
  }

  Future<void> _pickCustomRingtone() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.audio,
        allowMultiple: false,
      );
      if (result == null || result.files.isEmpty) return;

      final file = result.files.first;
      if (file.path == null) return;

      await _previewPlayer.stop();
      await PrefsService.setCustomRingtone(path: file.path!, name: file.name);
      if (!mounted) return;
      setState(() {
        _ringtonePath = file.path;
        _ringtoneName = file.name;
        _isPlayingPreview = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ringtone set: ${file.name}')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ringtone pick error: $e')),
      );
    }
  }

  Future<void> _resetRingtone() async {
    await _previewPlayer.stop();
    await PrefsService.clearCustomRingtone();
    if (!mounted) return;
    setState(() {
      _ringtonePath = null;
      _ringtoneName = 'Default ringtone';
      _isPlayingPreview = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Default ringtone restore ho gaya!')),
    );
  }

  Future<void> _togglePreview() async {
    if (_isPlayingPreview) {
      await _previewPlayer.stop();
      if (mounted) setState(() => _isPlayingPreview = false);
      return;
    }
    try {
      if (_ringtonePath != null && await File(_ringtonePath!).exists()) {
        await _previewPlayer.play(DeviceFileSource(_ringtonePath!));
      } else {
        await _previewPlayer.play(AssetSource(AppConfig.ringtoneAsset));
      }
      if (mounted) setState(() => _isPlayingPreview = true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Preview error: $e')),
      );
    }
  }

  Future<void> _showEditProfileDialog() async {
    final nameCtrl = TextEditingController(text: widget.myDisplayName);
    final userCtrl = TextEditingController(text: widget.myUsername);
    bool saving = false;
    String? error;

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
              'Edit Profile',
              style: TextStyle(fontWeight: FontWeight.w700, color: Colors.white),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Display Name',
                    prefixIcon:
                        Icon(Icons.badge_outlined, color: Colors.white70),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: userCtrl,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Username',
                    prefixIcon: Icon(Icons.alternate_email_rounded,
                        color: Colors.white70),
                  ),
                ),
                if (error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    error!,
                    style: const TextStyle(
                      color: Color(0xFFFFB4B4),
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.pop(ctx),
                child: const Text('Cancel',
                    style: TextStyle(color: Colors.white70)),
              ),
              SizedBox(
                width: 96,
                child: AnimatedPressButton(
                  height: 40,
                  radius: 12,
                  color: Colors.white,
                  isLoading: saving,
                  onTap: saving
                      ? null
                      : () async {
                          final newName = nameCtrl.text.trim();
                          final newUsername = userCtrl.text
                              .trim()
                              .toLowerCase()
                              .replaceAll(' ', '');
                          if (newUsername.length < 3) {
                            setDialogState(() =>
                                error = 'Username kam se kam 3 chars ka ho.');
                            return;
                          }
                          setDialogState(() {
                            saving = true;
                            error = null;
                          });

                          try {
                            final db = FirebaseFirestore.instance;
                            if (newUsername != widget.myUsername) {
                              final existing = await db
                                  .collection('users')
                                  .where('username', isEqualTo: newUsername)
                                  .limit(1)
                                  .get();
                              if (existing.docs.isNotEmpty) {
                                setDialogState(() {
                                  saving = false;
                                  error = 'Ye username already taken hai.';
                                });
                                return;
                              }
                            }

                            final finalName =
                                newName.isEmpty ? newUsername : newName;
                            await db.collection('users').doc(widget.myId).update({
                              'displayName': finalName,
                              'username': newUsername,
                            });

                            await PrefsService.saveUserProfile(
                              id: widget.myId,
                              username: newUsername,
                              displayName: finalName,
                              phone: widget.myPhone,
                            );

                            widget.onProfileUpdated();
                            if (ctx.mounted) Navigator.pop(ctx);
                          } catch (e) {
                            setDialogState(() {
                              saving = false;
                              error = 'Save error: $e';
                            });
                          }
                        },
                  child: const Text(
                    'Save',
                    style: TextStyle(
                      color: Color(0xFF1A2530),
                      fontWeight: FontWeight.w700,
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

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1B2430),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
        ),
        title: const Text('Logout?', style: TextStyle(color: Colors.white)),
        content: const Text(
          'Logout karne par aap wapas login screen par chale jaoge.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child:
                const Text('Cancel', style: TextStyle(color: Colors.white70)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Logout',
                style: TextStyle(
                    color: Color(0xFFFF8A8A), fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );

    if (confirm != true) return;
    await _previewPlayer.stop();
    await PushService.clearToken(widget.myId);
    await PrefsService.clearUserProfile();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      AppPageRoute(page: const UserSetupScreen()),
      (_) => false,
    );
  }

  @override
  void dispose() {
    _previewPlayer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shownName = widget.myDisplayName.isNotEmpty
        ? widget.myDisplayName
        : widget.myUsername;

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 110),
        children: [
          const Padding(
            padding: EdgeInsets.only(left: 4, bottom: 14),
            child: Text(
              'Settings',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                letterSpacing: -0.6,
              ),
            ),
          ),

          // Glass Profile Card
          GlassCard(
            radius: 22,
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                InitialAvatar(label: shownName, size: 58),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        shownName.isNotEmpty ? shownName : 'User',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '@${widget.myUsername}',
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                      if (widget.myPhone.isNotEmpty)
                        Text(
                          widget.myPhone,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppTheme.textMuted,
                          ),
                        ),
                    ],
                  ),
                ),
                AnimatedPressButton(
                  width: 68,
                  height: 36,
                  radius: 12,
                  color: Colors.white.withValues(alpha: 0.18),
                  onTap: _showEditProfileDialog,
                  child: const Text(
                    'Edit',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Glass Custom Ringtone Card
          GlassCard(
            radius: 22,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppTheme.accentPrimary.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppTheme.accentPrimary.withValues(alpha: 0.45),
                        ),
                      ),
                      child: const Icon(Icons.music_note_rounded,
                          color: AppTheme.accentPrimary, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Custom Ringtone',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            _ringtoneName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppTheme.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    QuickActionIconButton(
                      icon: _isPlayingPreview
                          ? Icons.stop_rounded
                          : Icons.play_arrow_rounded,
                      backgroundColor: Colors.white.withValues(alpha: 0.18),
                      iconColor: Colors.white,
                      size: 38,
                      radius: 12,
                      onTap: _togglePreview,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: AnimatedPressButton(
                        height: 42,
                        radius: 12,
                        color: Colors.white,
                        onTap: _pickCustomRingtone,
                        child: const Text(
                          'Choose Audio File',
                          style: TextStyle(
                            color: Color(0xFF1A2530),
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                    ),
                    if (_ringtonePath != null) ...[
                      const SizedBox(width: 10),
                      AnimatedPressButton(
                        width: 78,
                        height: 42,
                        radius: 12,
                        color: Colors.white.withValues(alpha: 0.12),
                        onTap: _resetRingtone,
                        child: const Text(
                          'Reset',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // App Version glass tile
          const GlassCard(
            radius: 20,
            child: ListTile(
              leading: Icon(Icons.info_outline_rounded, color: Colors.white70),
              title: Text(
                'App Version',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                  fontSize: 14.5,
                ),
              ),
              trailing: Text(
                'Icaller nox v1.0',
                style: TextStyle(fontSize: 12.5, color: AppTheme.textMuted),
              ),
            ),
          ),

          const SizedBox(height: 22),

          // Glass Logout Button
          AnimatedPressButton(
            height: 50,
            radius: 16,
            color: AppTheme.danger.withValues(alpha: 0.18),
            borderColor: AppTheme.danger.withValues(alpha: 0.45),
            onTap: _logout,
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.logout_rounded, color: Color(0xFFFF9A9A), size: 20),
                SizedBox(width: 8),
                Text(
                  'Logout',
                  style: TextStyle(
                    color: Color(0xFFFF9A9A),
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
