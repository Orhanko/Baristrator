import 'dart:io' show Platform;

import 'baristrator_bootstrap.dart';
import 'supabase_config.dart';

/// Local Supabase (run `supabase start` in the repo `backend/` folder).
///
/// **Android (required):** pass the Gradle flavor so the APK is built correctly:
/// `flutter run --flavor local -t lib/main_local.dart`
///
/// **Android emulator:** default URL uses `10.0.2.2` (host loopback).
///
/// **Physical Android (USB):** on your Mac run `adb reverse tcp:54321 tcp:54321`,
/// then add `--dart-define=LOCAL_USE_ADB_REVERSE=true` so the app uses
/// `http://127.0.0.1:54321` through that tunnel.
///
/// **Physical Android (Wi‑Fi) or custom host:**  
/// `--dart-define=SUPABASE_URL=http://<your-mac-lan-ip>:54321`
///
/// **iOS Simulator / macOS / Linux:** `flutter run -t lib/main_local.dart` (no `--flavor`).
void main() {
  const urlFromDefine = String.fromEnvironment('SUPABASE_URL');
  const useAdbReverse = bool.fromEnvironment(
    'LOCAL_USE_ADB_REVERSE',
    defaultValue: false,
  );

  final String url;
  if (urlFromDefine.isNotEmpty) {
    url = urlFromDefine;
  } else if (Platform.isAndroid) {
    if (useAdbReverse) {
      url = 'http://127.0.0.1:54321';
    } else {
      url = 'http://10.0.2.2:54321';
    }
  } else {
    url = 'http://127.0.0.1:54321';
  }

  runBaristrator(
    supabaseUrl: url,
    supabaseAnonKey: SupabaseConfig.localDemoAnonKey,
  );
}
