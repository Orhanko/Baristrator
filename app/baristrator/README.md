# Baristrator Flutter app

The mobile client for Baristrator. State is managed with BLoC/Cubit, and all
data goes through `supabase_flutter` to the backend in [`../../backend`](../../backend).

## Structure

```
lib/
├── main.dart, main_local.dart   Entrypoints: hosted Supabase project / local `supabase start`
├── baristrator_bootstrap.dart   Resolves the signed-in user's role and picks the app shell
├── supabase_config.dart         Supabase URL, anon key and auth redirect
├── bloc/                        Cubits: auth, inventory, logs, shift, stock_warning, theme, venue
├── services/                    Supabase access: account, admin, logs, manager, shift
├── models/                      Plain data classes parsed from Supabase rows
├── screens/                     Admin screens at the top level; manager/ and employee/ shells
├── widgets/                     Shared UI: shift history, correction sheets, steppers, headers
└── utils/
test/                            Cubit, service and widget tests mirroring lib/
```

Each user sees one of three shells, chosen at startup from their role: system
admin (`AdminDashboard`), manager/owner (`ManagerDashboard`) or employee
(`EmployeeDashboard`).

## Running

```bash
flutter pub get

# Against a local backend (cd ../../backend && supabase start)
flutter run -t lib/main_local.dart                    # iOS Simulator / desktop
flutter run --flavor local -t lib/main_local.dart     # Android

# Against the hosted project
flutter run                                           # iOS
flutter run --flavor production                       # Android
```

The local entrypoint picks `10.0.2.2` on the Android emulator and `127.0.0.1`
elsewhere. On a physical device, pass `--dart-define=SUPABASE_URL=http://<your-LAN-IP>:54321`.

## Tests

```bash
flutter test
flutter analyze
```

## App identity and authentication redirects

- iOS Bundle ID / Android production application ID: `ba.baristrator.app`
- Android local flavor application ID: `ba.baristrator.app.local`
- Authentication callback: `ba.baristrator.app://auth-callback`

Before using password recovery with the renamed app, add the callback above to
the hosted Supabase project's **Authentication → URL Configuration → Redirect
URLs**. The local Supabase configuration already includes it; editing the local
configuration does not update the hosted project. Keep any redirects still
needed by installed older builds until those builds are retired.

## Release signing (Android)

Release builds are signed with the upload key described in
`android/key.properties` (`storeFile`, `storePassword`, `keyAlias`,
`keyPassword`). Both that file and the `keystores/` folder are git-ignored.
Without `key.properties`, release builds fall back to the debug key.
