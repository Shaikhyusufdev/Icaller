/// Central configuration & API keys for Icaller nox.
/// Replace every ENTER_*_HERE placeholder before building.
class AppConfig {
  AppConfig._();

  static const String appName = 'Icaller nox';

  // ---------------------------------------------------------------------------
  // Free TURN Server (Recommended for Indian mobile data / strict carrier NAT)
  // Get free credentials from Metered.ca (Open Relay) or similar free tier.
  // Leave as ENTER_KEY_HERE if you only want to test with Google STUN first.
  // ---------------------------------------------------------------------------
  static const String turnUrl = 'ENTER_TURN_URL_HERE';
  static const String turnUsername = 'ENTER_TURN_USERNAME_HERE';
  static const String turnCredential = 'ENTER_TURN_CREDENTIAL_HERE';

  static bool get hasTurnConfig =>
      !turnUrl.startsWith('ENTER_') &&
      !turnUsername.startsWith('ENTER_') &&
      !turnCredential.startsWith('ENTER_');

  /// WebRTC ICE server list (Google STUN + optional free TURN).
  static Map<String, dynamic> get iceServersConfig {
    final List<Map<String, dynamic>> servers = [
      {'urls': 'stun:stun.l.google.com:19302'},
      {'urls': 'stun:stun1.l.google.com:19302'},
    ];

    if (hasTurnConfig) {
      servers.add({
        'urls': turnUrl,
        'username': turnUsername,
        'credential': turnCredential,
      });
    }

    return {'iceServers': servers};
  }

  // ---------------------------------------------------------------------------
  // Push server (Vercel, free) - see push-server/README.md
  // Fill these locally. Do NOT commit real values to GitHub.
  // ---------------------------------------------------------------------------
  static const String pushApiUrl = 'https://icaller-push-server.vercel.app/';
  static const String pushApiSecret = 'icallernoxfirebaseadminsdkxxxxjson';

  static bool get hasPushConfig =>
      !pushApiUrl.startsWith('ENTER_') && !pushApiSecret.startsWith('ENTER_');

  /// Ringtone asset path (place a short <1 MB MP3 at assets/sounds/ringtone.mp3).
  static const String ringtoneAsset = 'sounds/ringtone.mp3';

  /// Stale incoming call filter (ignores ringing docs older than 45 seconds).
  static const int staleCallMaxAgeSeconds = 45;

  /// Outgoing no-answer timeout before marking missed & returning home.
  static const int noAnswerTimeoutSeconds = 30;
}
