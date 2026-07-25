# Stop the False Logout Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** When the app cannot get an answer about your role, it must **not** log you out and must **not** show "Access denied: No valid role found".

**Architecture:** The three role lookups each swallow exceptions and return "no". Delete those swallowing `catch` blocks — then `null` means a genuine "no row" and an exception means "we didn't get an answer", a distinction Dart gives us for free. `_checkUserRole`'s existing catch retries once (refreshing the session first if the token expired) and otherwise emits a new `AuthConnectionError` that keeps the session and offers a retry.

**Tech Stack:** Flutter, flutter_bloc (Cubit), Supabase (supabase_flutter 2.12.0), mocktail 1.0.5.

## What is actually wrong

`_checkUserRole()` asks three questions in order. Each turns a thrown exception into a confident "no":

| Question | On error it says | Where |
|---|---|---|
| Are you a system admin? | `false` | `lib/services/admin_service.dart` — `catch` in `isSystemAdmin` |
| Are you a manager? | `null` | `lib/bloc/auth/auth_cubit.dart` — `catch` in `_getManagerInfo` |
| Are you an employee? | `null` | `lib/bloc/auth/auth_cubit.dart` — `catch` in `_getEmployeeInfo` |

Three "no"s → `await logout()` + `AuthError('Access denied: No valid role found')`.

For a **manager**, answers 1 and 3 are legitimately "no". So one failure in `_getManagerInfo` — two round trips, `memberships` then `venues` — destroys the session.

Only a cold start reaches this code: `_checkUserRole` is called from `_initializeAuth`, `login`, `completePasswordChange` and `completePasswordRecovery` — never from a warm resume. After ~1h backgrounded the OS has usually evicted the app, so returning to it *is* a cold start.

**Honest caveat on the trigger:** to get this far, `_ensureValidSession()` must have just succeeded over the network, so "the network was asleep" cannot be the whole story. Equally likely is the access token expiring *between* that check and these queries. The single retry below covers both without needing to tell them apart.

## Design note: why there is no error classifier

An earlier draft classified errors into "transient" and "settled" via string matching, retried only the transient ones, and rethrew the rest. That was wrong for this goal in two ways: any error matching neither list fell through to the old raw English `AuthError` — the exact message we are removing — and the classifier was ~60 lines of fragile substring matching over exception `toString()`s we cannot see in production.

This plan inverts the default instead. **Any** failure to get an answer produces the retry screen. The only special case is an expired token, which gets a session refresh before the retry, because refreshing is what actually fixes it.

## Global Constraints

- User-facing strings are Croatian, matching existing tone (`lib/utils/user_facing_error.dart:46`).
- `flutter analyze` must report **zero errors and zero warnings**, and no new issue in a touched file. The total is *expected to fall* from the 242 baseline (Task 2 removes 22 `avoid_print` infos → ~220). A fall is correct; a rise is the regression signal.
- Tests run via `flutter test` from `app/baristrator/`.
- Client-side only. Do not touch `backend/`. No migrations, no edge function redeploys.
- **Line numbers here are pre-edit and shift as you work — anchor on function names, never on a bare line number.**
- Branch `fix/role-lookup-resilience`, from `main`.

## File Structure

| File | Responsibility |
|---|---|
| `lib/bloc/auth/auth_state.dart` *(modify)* | Adds `AuthConnectionError` — "still logged in, just couldn't reach the server". |
| `lib/screens/connection_error_screen.dart` *(new)* | Retry button, plus sign-out so nobody gets stuck. |
| `lib/baristrator_bootstrap.dart` *(modify)* | Routes the new state. |
| `lib/services/admin_service.dart` *(modify)* | Drop the swallowing `catch` in `isSystemAdmin`. Signature unchanged. |
| `lib/bloc/auth/auth_cubit.dart` *(modify)* | Drop the two swallowing catches; rewrite `_checkUserRole`'s catch; add `retryRoleCheck()`. |

No new utility file, and **no signature changes** — so `test/bloc/auth/auth_cubit_recovery_test.dart` keeps compiling untouched.

---

### Task 1: A screen that does not log you out

**Files:**
- Modify: `app/baristrator/lib/bloc/auth/auth_state.dart` (add a class at end of file)
- Modify: `app/baristrator/lib/bloc/auth/auth_cubit.dart` (add `retryRoleCheck()` after `_checkUserRole`)
- Create: `app/baristrator/lib/screens/connection_error_screen.dart`
- Modify: `app/baristrator/lib/baristrator_bootstrap.dart`
- Test: `app/baristrator/test/screens/connection_error_screen_test.dart`

**Interfaces:**
- Consumes: nothing.
- Produces: `class AuthConnectionError extends AuthState` with `final String message`; `Future<void> AuthCubit.retryRoleCheck()`; `class ConnectionErrorScreen extends StatelessWidget` with `final String message`.

- [ ] **Step 1: Write the failing test**

Create `app/baristrator/test/screens/connection_error_screen_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:baristrator/screens/connection_error_screen.dart';

void main() {
  // No BlocProvider needed: both actions read AuthCubit inside their onPressed
  // closures, which this test never invokes.
  testWidgets('shows the message, a retry, and a way out', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: ConnectionErrorScreen(message: 'Nema veze sa serverom.'),
      ),
    );

    expect(find.text('Nema veze sa serverom.'), findsOneWidget);
    expect(find.text('Pokušajte ponovo'), findsOneWidget);
    expect(find.text('Odjavi se'), findsOneWidget);
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd app/baristrator && flutter test test/screens/connection_error_screen_test.dart`
Expected: FAIL to compile — `Couldn't resolve the package 'baristrator/screens/connection_error_screen.dart'`.

- [ ] **Step 3a: Add the state**

Append to the end of `app/baristrator/lib/bloc/auth/auth_state.dart` (after `AuthAccountDeleted`):

```dart
/// The app could not get an answer about the user's role. Deliberately
/// separate from [AuthError]: the session is kept, so the user retries instead
/// of signing in again.
class AuthConnectionError extends AuthState {
  final String message;

  const AuthConnectionError(this.message);

  @override
  List<Object?> get props => [message];
}
```

- [ ] **Step 3b: Create the screen**

Create `app/baristrator/lib/screens/connection_error_screen.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/auth/auth_cubit.dart';
import '../widgets/app_button.dart';

/// Shown for `AuthConnectionError`. The session is intact, so the main action
/// is a retry. Sign-out is the escape hatch — without it, a user whose retry
/// can never succeed would be stuck here with nowhere to go.
class ConnectionErrorScreen extends StatelessWidget {
  const ConnectionErrorScreen({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.wifi_off, size: 64, color: theme.colorScheme.primary),
                const SizedBox(height: 24),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge,
                ),
                const SizedBox(height: 32),
                AppButton(
                  label: 'Pokušajte ponovo',
                  variant: AppButtonVariant.primary,
                  onPressed: () => context.read<AuthCubit>().retryRoleCheck(),
                ),
                const SizedBox(height: 12),
                AppButton(
                  label: 'Odjavi se',
                  variant: AppButtonVariant.destructive,
                  onPressed: () => context.read<AuthCubit>().logout(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
```

`AppButtonVariant.destructive` is what this app already uses for "Odjavi se" (`lib/screens/manager/tabs/settings_tab.dart:690-693`). Verified present in `lib/widgets/app_button.dart:79` — note there is **no** `secondary` variant; the outlined style is called `outlined`.

- [ ] **Step 3c: Add the retry entry point**

Insert into `app/baristrator/lib/bloc/auth/auth_cubit.dart`, immediately after the closing brace of `_checkUserRole()`:

```dart
  /// Re-runs the role check after an [AuthConnectionError]. The session was
  /// never cleared, so this needs no credentials.
  Future<void> retryRoleCheck() async {
    if (isClosed) return;
    emit(AuthLoading());
    await _checkUserRole();
  }
```

- [ ] **Step 3d: Route the state**

In `app/baristrator/lib/baristrator_bootstrap.dart`, add to the screen import block (the one ending with `import 'screens/employee/employee_dashboard.dart';`):

```dart
import 'screens/connection_error_screen.dart';
```

In `AuthWrapper.build`, insert immediately after the `if (state is auth.AuthMustChangePassword) { ... }` block and before `if (state is auth.AuthAuthenticated)`:

```dart
        if (state is auth.AuthConnectionError) {
          return ConnectionErrorScreen(message: state.message);
        }
```

- [ ] **Step 4: Run test to verify it passes**

Run: `cd app/baristrator && flutter test test/screens/connection_error_screen_test.dart`
Expected: `+1: All tests passed!`

- [ ] **Step 5: Commit**

```bash
git add app/baristrator/lib/bloc/auth/auth_state.dart \
        app/baristrator/lib/bloc/auth/auth_cubit.dart \
        app/baristrator/lib/screens/connection_error_screen.dart \
        app/baristrator/lib/baristrator_bootstrap.dart \
        app/baristrator/test/screens/connection_error_screen_test.dart
git commit -m "feat(auth): add a connection-error state that keeps the session"
```

---

### Task 2: Stop the logout and the false message

**Files:**
- Modify: `app/baristrator/lib/services/admin_service.dart` (`isSystemAdmin`)
- Modify: `app/baristrator/lib/bloc/auth/auth_cubit.dart` (constructor, `_getManagerInfo`, `_getEmployeeInfo`, `_checkUserRole`)
- Test: `app/baristrator/test/bloc/auth/auth_role_lookup_test.dart`

**Interfaces:**
- Consumes: `AuthConnectionError`, `retryRoleCheck()` (Task 1).
- Produces: `AuthCubit` constructor gains `Duration retryDelay` (default 400ms) so tests need not wait. **No other signature changes** — `isSystemAdmin()` still returns `Future<bool>`, `_getManagerInfo`/`_getEmployeeInfo` still return `Future<Map<String, dynamic>?>`.

- [ ] **Step 1: Write the failing test**

Create `app/baristrator/test/bloc/auth/auth_role_lookup_test.dart`:

```dart
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:baristrator/bloc/auth/auth_cubit.dart';
import 'package:baristrator/bloc/auth/auth_state.dart' as app;
import 'package:baristrator/services/admin_service.dart';

class MockSupabaseClient extends Mock implements SupabaseClient {}

class MockGoTrueClient extends Mock implements GoTrueClient {}

class MockAdminService extends Mock implements AdminService {}

class MockUserResponse extends Mock implements UserResponse {}

void main() {
  late MockSupabaseClient client;
  late MockGoTrueClient auth;
  late MockAdminService adminService;
  late StreamController<AuthState> authEvents;

  const user = User(
    id: 'user-1',
    appMetadata: {},
    userMetadata: {'full_name': 'Test Manager'},
    aud: 'authenticated',
    email: 'manager@example.com',
    createdAt: '2026-01-01T00:00:00Z',
  );

  final session = Session(
    accessToken: 'header.payload.sig',
    tokenType: 'bearer',
    expiresIn: 3600,
    refreshToken: 'refresh-token',
    user: user,
  );

  setUp(() {
    client = MockSupabaseClient();
    auth = MockGoTrueClient();
    adminService = MockAdminService();
    authEvents = StreamController<AuthState>.broadcast();

    final userResponse = MockUserResponse();
    when(() => userResponse.user).thenReturn(user);

    when(() => client.auth).thenReturn(auth);
    when(() => auth.onAuthStateChange).thenAnswer((_) => authEvents.stream);
    when(() => auth.currentSession).thenReturn(session);
    when(() => auth.currentUser).thenReturn(user);
    when(() => auth.getUser()).thenAnswer((_) async => userResponse);
    when(() => auth.signOut()).thenAnswer((_) async {});

    // Not an admin — normal for a manager.
    when(() => adminService.isSystemAdmin()).thenAnswer((_) async => false);
  });

  tearDown(() => authEvents.close());

  // THE BUG: an unanswered role query used to be read as "this account has no
  // role", logging the user out with "Access denied: No valid role found".
  test('an unanswered role query keeps the session and shows a retry',
      () async {
    when(() => client.from(any()))
        .thenThrow(const SocketException('no route to host'));

    final cubit = AuthCubit(
      supabase: client,
      adminService: adminService,
      retryDelay: Duration.zero,
    );
    final seen = <app.AuthState>[];
    final sub = cubit.stream.listen(seen.add);

    await Future<void>.delayed(const Duration(milliseconds: 200));

    expect(cubit.state, isA<app.AuthConnectionError>());
    expect(
      seen.whereType<app.AuthError>(),
      isEmpty,
      reason: 'a failed query must not be shown as an access problem',
    );
    verifyNever(() => auth.signOut());

    await sub.cancel();
    await cubit.close();
  });

  // The other likely trigger at ~1h: the token dies mid-check. Refreshing is
  // what actually fixes that, so it must happen before the retry.
  test('refreshes the session before retrying an expired-token failure',
      () async {
    when(() => client.from(any())).thenThrow(_JwtExpired());

    final cubit = AuthCubit(
      supabase: client,
      adminService: adminService,
      retryDelay: Duration.zero,
    );
    final sub = cubit.stream.listen((_) {});

    await Future<void>.delayed(const Duration(milliseconds: 200));

    // getUser() is _ensureValidSession's first move: proof we refreshed
    // rather than blindly re-asking.
    verify(() => auth.getUser()).called(greaterThan(1));
    expect(cubit.state, isA<app.AuthConnectionError>());
    verifyNever(() => auth.signOut());

    await sub.cancel();
    await cubit.close();
  });
}

class _JwtExpired implements Exception {
  @override
  String toString() =>
      'PostgrestException(message: JWT expired, code: PGRST301)';
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd app/baristrator && flutter test test/bloc/auth/auth_role_lookup_test.dart`
Expected: FAIL to compile — `AuthCubit` has no `retryDelay` parameter yet. Add the parameter (Step 3a) and re-run to see the real behavioural red: both tests fail with `Actual: AuthError('Access denied: No valid role found')` and the `verifyNever(signOut)` failing. **That failure is the production bug reproduced.**

- [ ] **Step 3a: Add the retry delay seam**

In `app/baristrator/lib/bloc/auth/auth_cubit.dart`, replace the field block and constructor — everything from `class AuthCubit extends Cubit<AuthState> {` down to and including the line `super(AuthInitial()) {` — with:

```dart
class AuthCubit extends Cubit<AuthState> {
  final SupabaseClient _supabase;
  final AdminService _adminService;
  final Duration _retryDelay;
  RealtimeChannel? _venueChannel;
  RealtimeChannel? _employeeLogoutChannel;

  /// Gotrue auth state stream (type name clashes with local [AuthState]).
  StreamSubscription? _authStateSubscription;

  /// [supabase] and [adminService] default to the app-wide instances; tests
  /// inject fakes to drive startup without a live backend. [retryDelay] exists
  /// so tests need not wait on the real pause between attempts.
  AuthCubit({
    SupabaseClient? supabase,
    AdminService? adminService,
    Duration retryDelay = const Duration(milliseconds: 400),
  })  : _supabase = supabase ?? Supabase.instance.client,
        _adminService = adminService ?? AdminService(),
        _retryDelay = retryDelay,
        super(AuthInitial()) {
```

Everything after that (the `_authStateSubscription` listener body and the `_initializeAuth();` call) stays exactly as it is.

- [ ] **Step 3b: Let the lookups fail honestly**

In `app/baristrator/lib/services/admin_service.dart`, replace the whole `isSystemAdmin()` method with:

```dart
  /// Throws if the query cannot be answered. Callers must not read a thrown
  /// exception as "not an admin" — that is what logged users out on a blip.
  Future<bool> isSystemAdmin() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return false;

    final response = await _supabase
        .from('system_admins')
        .select('id')
        .eq('user_id', userId)
        .maybeSingle();

    return response != null;
  }
```

In `app/baristrator/lib/bloc/auth/auth_cubit.dart`, replace `_getManagerInfo` with:

```dart
  /// Returns `null` only when there is genuinely no manager membership.
  /// Query failures throw, so [_checkUserRole] can tell them apart.
  Future<Map<String, dynamic>?> _getManagerInfo(String userId) async {
    final membershipResponse = await _supabase
        .from('memberships')
        .select('venue_id')
        .eq('user_id', userId)
        .eq('role', 'manager')
        .eq('active', true)
        .maybeSingle();

    if (membershipResponse == null) return null;

    final venueId = membershipResponse['venue_id'] as String;

    final venueResponse = await _supabase
        .from('venues')
        .select('name, active')
        .eq('id', venueId)
        .single();

    return <String, dynamic>{
      'venue_id': venueId,
      'venue_name': venueResponse['name'] as String,
      'venue_active': venueResponse['active'] as bool,
    };
  }
```

and `_getEmployeeInfo` with:

```dart
  /// Returns `null` only when there is genuinely no employee membership.
  /// Query failures throw, so [_checkUserRole] can tell them apart.
  Future<Map<String, dynamic>?> _getEmployeeInfo(String userId) async {
    final membershipResponse = await _supabase
        .from('memberships')
        .select('venue_id, employee_name')
        .eq('user_id', userId)
        .eq('role', 'employee')
        .eq('active', true)
        .maybeSingle();

    if (membershipResponse == null) return null;

    final venueId = membershipResponse['venue_id'] as String;
    final employeeName = membershipResponse['employee_name'] as String?;

    final venueResponse = await _supabase
        .from('venues')
        .select('name, active')
        .eq('id', venueId)
        .single();

    return <String, dynamic>{
      'venue_id': venueId,
      'venue_name': venueResponse['name'] as String,
      'venue_active': venueResponse['active'] as bool,
      if (employeeName != null) 'employee_name': employeeName,
    };
  }
```

- [ ] **Step 3c: Retry once, then keep the session**

The body of `_checkUserRole` between the `try {` and its `} catch` is **unchanged** — do not retype it. Only two things change: the signature gains a parameter, and the catch block is replaced.

Change the signature line from `Future<void> _checkUserRole() async {` to:

```dart
  /// [allowRetry] is false on the recursive call below, so one failed check
  /// is retried at most once. It is a parameter rather than a field so it
  /// cannot go stale and silently disable the retry later in the app's life.
  Future<void> _checkUserRole({bool allowRetry = true}) async {
```

Replace the whole catch block at the end — currently `} catch (e) { print(...); emit(AuthError('Error checking user role: ${e.toString()}')); }` — with:

```dart
    } catch (e) {
      // We could not get an answer. Never read that as "no role": the session
      // is still good, so retry once and then let the user decide.
      if (allowRetry) {
        if (_isExpiredSessionError(e)) {
          // A refresh is what actually fixes this one.
          await _ensureValidSession();
        } else {
          await Future<void>.delayed(_retryDelay);
        }
        await _checkUserRole(allowRetry: false);
        return;
      }
      _emitLookupUnavailable();
    }
  }

  /// True when [e] means the access token is no longer good. Mirrors the
  /// mapping already used in `user_facing_error.dart`.
  static bool _isExpiredSessionError(Object e) {
    final text = e.toString().toLowerCase();
    return text.contains('jwt expired') ||
        text.contains('invalid jwt') ||
        text.contains('pgrst301');
  }

  void _emitLookupUnavailable() {
    if (isClosed) return;
    emit(const AuthConnectionError(
      'Nije moguće provjeriti vaš pristup. Provjerite internet vezu i pokušajte ponovo.',
    ));
  }
```

Note what is deliberately **not** here: no `signOut()` on the failure path. `_ensureValidSession()` returns false on a dead network as readily as on a revoked session, so signing out there would recreate the very bug this plan removes. A user whose session really is revoked reaches the login screen the next time a lookup returns a definite answer, or via the screen's "Odjavi se".

- [ ] **Step 4: Run the whole suite and the analyzer**

Run: `cd app/baristrator && flutter test test/bloc/auth/auth_role_lookup_test.dart`
Expected: `+2: All tests passed!`

Run: `cd app/baristrator && flutter test`
Expected: `All tests passed!` — 20 tests (17 existing + 1 Task 1 + 2 here).

Run: `cd app/baristrator && flutter analyze 2>&1 | grep -E "error •|warning •"`
Expected: no output.

Run: `cd app/baristrator && flutter analyze 2>&1 | grep -E "connection_error_screen|auth_role_lookup"`
Expected: no output.

Run: `cd app/baristrator && flutter analyze | tail -1`
Expected: roughly **220** issues — down from 242, because 22 `avoid_print` infos are deleted (15 in `_checkUserRole`, 2 in the membership lookups, 5 in `isSystemAdmin`). A *rise* is the regression signal.

- [ ] **Step 5: Commit**

```bash
git add app/baristrator/lib/services/admin_service.dart \
        app/baristrator/lib/bloc/auth/auth_cubit.dart \
        app/baristrator/test/bloc/auth/auth_role_lookup_test.dart
git commit -m "fix(auth): stop an unanswered role query logging the user out"
```

---

## What changes for the user

| Situation | Today | After |
|---|---|---|
| Brief connection blip on open | Logged out + "Access denied: No valid role found" | Retried once. Usually nothing is seen. |
| Server unreachable | Logged out + wrong message | "Nije moguće provjeriti vaš pristup…" with **Pokušajte ponovo** and **Odjavi se**. Still signed in. |
| Token expired while away | Logged out + wrong message | Session refreshed, check re-run. Usually nothing is seen. |
| Any other unexpected error | Logged out, or a raw English error string | Retry screen. Session kept. |
| Account really has no role | Logged out + that message | **Unchanged.** |
| Venue disabled | Logged out + venue message | **Unchanged.** |

**Cost:** nothing on a healthy start — success never retries. On a failing start, one extra attempt: a 400ms pause, or a session refresh if the token expired. Each attempt can also burn an HTTP timeout, so a black-holing network could still mean a slow spinner before the retry screen. All three lookups are plain SELECTs, so retrying is safe. Client-side only — ships as an ordinary app release.

## Deliberately not tested

The "account genuinely has no role → still logged out" path is **not** covered by a new test. Testing it means mocking the full Postgrest builder chain (`from().select().eq().eq().eq().maybeSingle()`) to resolve `null`, which is a lot of fragile scaffolding for a code path this plan does not modify — the logout branch is untouched. Flagging it rather than pretending coverage exists.

## Still not fixed by this plan

- **The silent cold-start logout.** If `_ensureValidSession()` fails during `_initializeAuth`, the app calls `signOut()` and drops the user on the login screen with **no** message. Same root idea — a network failure treated as a verdict — but a different call path. Should be the next change.
- **`refreshSessionOnResume`** signs the user out when validation fails on a dead network. Same family.
- The `GlobalAppResumeListener` / `VenueSessionResumeListener` race is real but **cannot** cause this bug — it does no role lookup and is not mounted at cold start.

## Out of scope

- `completePasswordRecovery` never clears `must_change_password`, unlike `completePasswordChange`.
- `ResetPasswordRecoveryScreen` has no escape action.

## Unverified

- Production JWT expiry is a Supabase dashboard setting; `backend/supabase/config.toml:154` only proves the local-dev value of 3600 (also the hosted default).
- Which exception users actually hit — no logs available. This design no longer depends on knowing: every failure shape reaches the retry screen, and the expired-token string match only decides whether a refresh is attempted first.
