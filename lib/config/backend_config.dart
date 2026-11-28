class BackendConfig {
  /// Set this at build time, for example:
  /// `--dart-define=CLGJONE_SERVER_URL=https://<your-render-service>.onrender.com`
  static const String baseUrl =
      String.fromEnvironment('CLGJONE_SERVER_URL', defaultValue: '');
}


/// ClgJone website API (Render) - clubs, join requests. Same server the website uses.
/// Override with `--dart-define=CLGJONE_API_URL=https://...` if it ever moves.
class ClgJoneApiConfig {
  static const String baseUrl = String.fromEnvironment(
    'CLGJONE_API_URL',
    defaultValue: 'https://clgjone-api.onrender.com',
  );
}
