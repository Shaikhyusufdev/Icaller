import 'package:shared_preferences/shared_preferences.dart';

class PrefsService {
  static const String keyId = 'myId';
  static const String keyUsername = 'myUsername';
  static const String keyDisplayName = 'myDisplayName';
  static const String keyPhone = 'myPhone';
  static const String keyAppForeground = 'isAppForeground';
  static const String keyRingtonePath = 'customRingtonePath';
  static const String keyRingtoneName = 'customRingtoneName';

  static Future<Map<String, String?>> getUserProfile() async {
    final prefs = await SharedPreferences.getInstance();
    return {
      'id': prefs.getString(keyId),
      'username': prefs.getString(keyUsername),
      'displayName': prefs.getString(keyDisplayName),
      'phone': prefs.getString(keyPhone),
    };
  }

  static Future<void> saveUserProfile({
    required String id,
    required String username,
    required String phone,
    String? displayName,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(keyId, id);
    await prefs.setString(keyUsername, username);
    await prefs.setString(keyPhone, phone);
    await prefs.setString(keyDisplayName, displayName ?? username);
  }

  static Future<void> clearUserProfile() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(keyId);
    await prefs.remove(keyUsername);
    await prefs.remove(keyDisplayName);
    await prefs.remove(keyPhone);
  }

  static Future<void> setAppForeground(bool isForeground) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(keyAppForeground, isForeground);
  }

  static Future<bool> isAppForeground() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    return prefs.getBool(keyAppForeground) ?? false;
  }

  static Future<void> setCustomRingtone({
    required String path,
    required String name,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(keyRingtonePath, path);
    await prefs.setString(keyRingtoneName, name);
  }

  static Future<void> clearCustomRingtone() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(keyRingtonePath);
    await prefs.remove(keyRingtoneName);
  }

  static Future<Map<String, String?>> getCustomRingtone() async {
    final prefs = await SharedPreferences.getInstance();
    return {
      'path': prefs.getString(keyRingtonePath),
      'name': prefs.getString(keyRingtoneName),
    };
  }
}
