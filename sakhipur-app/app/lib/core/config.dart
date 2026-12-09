/// App-wide configuration.
///
/// API_BASE_URL is the URL of your admin panel / serverless API (Vercel or Netlify),
/// for example https://sakhipur-mart-admin.vercel.app
/// Pass it at build time: flutter build apk --dart-define=API_BASE_URL=https://...
class AppConfig {
  static const String _apiFromEnv = String.fromEnvironment('API_BASE_URL');
  static String get apiBaseUrl => _apiFromEnv.isEmpty ? 'https://p01--sakhipur-mart-backend--yy9sxw2ltx5c.code.run' : _apiFromEnv;

  /// Web client id (client_type 3) from google-services.json. Used by Google Sign-In.
  static const String googleServerClientId =
      '217306973161-5s9bcvi6vlll6rpeqlp9pj9c5t24k8dv.apps.googleusercontent.com';

  /// Admin > Settings > "Minimum app version" forces older builds to update.
  /// Injected by buildapk.sh (--dart-define=BUILD_CODE=N) – bumped automatically every build.
  static const int buildCode = int.fromEnvironment('BUILD_CODE', defaultValue: 1);

  static const String appName = 'Sakhipur Mart';
  static const String tagline = 'Shop Local. Delivered to Your Door.';

  /// Fallback map centre (Sakhipur, Tangail).
  static const double defaultLat = 24.3167;
  static const double defaultLng = 90.1833;
}
