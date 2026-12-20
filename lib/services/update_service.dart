import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Reads Firestore doc  config/app_update  (written by the admin panel):
///   latestVersionCode (int), latestVersionName, downloadUrl, message, force
/// If latestVersionCode > installed build number -> shows an update popup
/// whose Update button opens the website where the new APK is downloaded.
class UpdateService {
  UpdateService._();

  static bool _shownThisRun = false;

  static Future<void> checkForUpdate(BuildContext context) async {
    if (_shownThisRun) return;
    try {
      final snap = await FirebaseFirestore.instance
          .collection('config')
          .doc('app_update')
          .get();
      final d = snap.data();
      if (d == null) return;

      final latest = (d['latestVersionCode'] as num?)?.toInt() ?? 0;
      final info = await PackageInfo.fromPlatform();
      final current = int.tryParse(info.buildNumber) ?? 0;
      if (latest <= current) return;

      final url = (d['downloadUrl'] as String?)?.trim() ?? '';
      final name = (d['latestVersionName'] as String?)?.trim() ?? '';
      final message = (d['message'] as String?)?.trim() ?? '';
      final force = d['force'] == true;

      if (!context.mounted) return;
      _shownThisRun = true;

      await showDialog<void>(
        context: context,
        barrierDismissible: !force,
        builder: (ctx) => PopScope(
          canPop: !force,
          child: AlertDialog(
            backgroundColor: const Color(0xFF141419),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: const BorderSide(color: Color(0xFF27272A)),
            ),
            title: Row(
              children: [
                const Icon(Icons.system_update_rounded,
                    color: Color(0xFF0EA5E9)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    name.isNotEmpty ? 'Update $name available' : 'New update available',
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            content: Text(
              message.isNotEmpty
                  ? message
                  : 'Icaller nox ka naya version aa gaya hai. Update karke nayi features use karein.',
              style: const TextStyle(color: Colors.white70, height: 1.4),
            ),
            actions: [
              if (!force)
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Later',
                      style: TextStyle(color: Colors.white60)),
                ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF0EA5E9),
                ),
                onPressed: () async {
                  if (url.isNotEmpty) {
                    try {
                      await launchUrl(Uri.parse(url),
                          mode: LaunchMode.externalApplication);
                    } catch (e) {
                      debugPrint('Update launchUrl error: $e');
                    }
                  }
                  if (!force && ctx.mounted) Navigator.of(ctx).pop();
                },
                child: const Text('Update'),
              ),
            ],
          ),
        ),
      );
    } catch (e) {
      debugPrint('checkForUpdate error: $e');
    }
  }
}
