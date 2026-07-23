/// Supabase connection for the Flutter app.
///
/// ## Production (remote)
/// Uses [url] / [anonKey] from `--dart-define` when set, otherwise the remote
/// project defaults below.
///
/// - **Android** (this project defines product flavors):  
///   `flutter run --flavor production`  
///   `flutter build apk --flavor production`
/// - **iOS / desktop / web**: `flutter run` (entrypoint [main.dart](main.dart))
///
/// ## Local (`supabase start` in `backend/`)
/// Entrypoint [main_local.dart](main_local.dart) uses [localDemoAnonKey] and
/// picks the API host automatically (Android emulator → `10.0.2.2`, else
/// `127.0.0.1`). Override with `--dart-define=SUPABASE_URL=...` if needed
/// (e.g. physical device → your LAN IP).
///
/// - **Android**: `flutter run --flavor local -t lib/main_local.dart`
/// - **iOS Simulator / desktop**: `flutter run -t lib/main_local.dart`  
///   (no `--flavor`; Android-only Gradle flavors)
///
/// VS Code: [.vscode/launch.json](../../../.vscode/launch.json).
class SupabaseConfig {
  static const String _defaultUrl = 'https://jsqbsfadzdkjtngndlsd.supabase.co';
  static const String _defaultAnonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImpzcWJzZmFkemRranRuZ25kbHNkIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzA4OTg3NTQsImV4cCI6MjA4NjQ3NDc1NH0.Sf-Pe_rPo_IuFPljdaxaW1AtBxW6lNEZHaGv0pwWD1E';

  /// Default anon JWT for local Supabase CLI (`supabase status` if yours differs).
  static const String localDemoAnonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZS1kZW1vIiwicm9sZSI6ImFub24iLCJleHAiOjE5ODM4MTI5OTZ9.CRXP1A7WOeoJeXxjNni43kdQwgnWNReilDMblYTn_I0';

  static const String url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: _defaultUrl,
  );

  static const String anonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: _defaultAnonKey,
  );

  /// Deep link for Supabase auth callbacks (e.g. password recovery). Must match
  /// Android/iOS URL handlers and be listed under Authentication → URL configuration
  /// → Redirect URLs in the Supabase project.
  static const String authRedirectUrl =
      'com.example.baristrator://auth-callback';
}
