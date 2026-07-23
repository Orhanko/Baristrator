import 'baristrator_bootstrap.dart';
import 'supabase_config.dart';

/// Remote (production) Supabase — default entrypoint.
///
/// **Android** (with product flavors): `flutter run --flavor production`
/// **iOS / desktop / web**: `flutter run`
///
/// Optional overrides: `--dart-define=SUPABASE_URL=...` and
/// `--dart-define=SUPABASE_ANON_KEY=...`
void main() => runBaristrator(
      supabaseUrl: SupabaseConfig.url,
      supabaseAnonKey: SupabaseConfig.anonKey,
    );
