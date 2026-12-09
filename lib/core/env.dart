/// Build-time configuration. Everything else comes from the CMS at runtime.
///
/// flutter build apk --dart-define=CMS_BASE_URL=https://cms.your-station.com
class Env {
  Env._();

  /// Directus base URL (no trailing slash).
  static const cmsBaseUrl = String.fromEnvironment(
    'CMS_BASE_URL',
    defaultValue: 'https://cms.your-station.com',
  );

  /// MikoPBX names each extension's WebRTC endpoint "<ext>-WS". The auth
  /// username is the bare extension unless the CMS overrides it.
  static const sipWsSuffix = String.fromEnvironment('SIP_WS_SUFFIX', defaultValue: '-WS');

  /// Same-origin-safe proxy on the CMS host (Caddy) used by the PWA to read
  /// LibreTime and artwork, which don't send CORS headers themselves.
  static const webProxyBase = '$cmsBaseUrl/proxy';

  static const appName = String.fromEnvironment('APP_NAME', defaultValue: 'Radio');

  static const configPollInterval = Duration(seconds: 30);
  static const nowPlayingPollInterval = Duration(seconds: 15);
}
