import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:baristrator/bloc/auth/auth_cubit.dart';
import 'package:baristrator/bloc/auth/auth_state.dart' as app;
import 'package:baristrator/services/admin_service.dart';

class MockSupabaseClient extends Mock implements SupabaseClient {}

class MockGoTrueClient extends Mock implements GoTrueClient {}

class MockFunctionsClient extends Mock implements FunctionsClient {}

class MockAdminService extends Mock implements AdminService {}

class MockRealtimeChannel extends Mock implements RealtimeChannel {}

class MockUserResponse extends Mock implements UserResponse {}

void main() {
  late MockSupabaseClient client;
  late MockGoTrueClient auth;
  late MockFunctionsClient functions;
  late MockAdminService adminService;
  late MockRealtimeChannel channel;
  late StreamController<AuthState> authEvents;

  const email = 'manager@example.com';
  const newPassword = 'nova-lozinka';

  const user = User(
    id: 'user-1',
    appMetadata: {'must_change_password': true},
    userMetadata: {'full_name': 'Test Manager'},
    aud: 'authenticated',
    email: email,
    createdAt: '2026-01-01T00:00:00Z',
  );

  final session = Session(
    accessToken: 'header.payload.sig',
    tokenType: 'bearer',
    expiresIn: 3600,
    refreshToken: 'refresh-token',
    user: user,
  );

  /// What Supabase actually returns once the forced change has gone through.
  /// The Edge Function must use the admin API to write app_metadata, and an
  /// admin password update deletes every session the user has — including the
  /// caller's — so the refresh token held by this client no longer exists.
  AuthApiException revokedRefreshToken() => AuthApiException(
        'Invalid Refresh Token: Refresh Token Not Found',
        statusCode: '400',
        code: 'refresh_token_not_found',
      );

  setUpAll(() {
    registerFallbackValue(PostgresChangeEvent.insert);
    registerFallbackValue(
      PostgresChangeFilter(
        type: PostgresChangeFilterType.eq,
        column: 'id',
        value: 'x',
      ),
    );
    registerFallbackValue((PostgresChangePayload _) {});
  });

  setUp(() {
    client = MockSupabaseClient();
    auth = MockGoTrueClient();
    functions = MockFunctionsClient();
    adminService = MockAdminService();
    channel = MockRealtimeChannel();
    authEvents = StreamController<AuthState>.broadcast();

    final userResponse = MockUserResponse();
    when(() => userResponse.user).thenReturn(user);

    when(() => client.auth).thenReturn(auth);
    when(() => client.functions).thenReturn(functions);
    when(() => auth.onAuthStateChange).thenAnswer((_) => authEvents.stream);
    when(() => auth.currentSession).thenReturn(session);
    when(() => auth.currentUser).thenReturn(user);
    when(() => auth.getUser()).thenAnswer((_) async => userResponse);
    when(() => auth.signOut()).thenAnswer((_) async {});

    // Every session of this user is gone the moment the password changes.
    when(() => auth.refreshSession()).thenThrow(revokedRefreshToken());

    when(() => auth.signInWithPassword(
          email: any(named: 'email'),
          password: any(named: 'password'),
        )).thenAnswer((_) async => AuthResponse(session: session));

    // The role lookup is not what is under test here: short-circuit it so the
    // cubit reaches a settled state without a Postgrest fake.
    when(() => adminService.isSystemAdmin()).thenAnswer((_) async => true);

    when(() => client.channel(any())).thenReturn(channel);
    when(() => channel.onPostgresChanges(
          event: any(named: 'event'),
          schema: any(named: 'schema'),
          table: any(named: 'table'),
          filter: any(named: 'filter'),
          callback: any(named: 'callback'),
        )).thenReturn(channel);
    when(() => channel.subscribe()).thenReturn(channel);
    when(() => channel.unsubscribe()).thenAnswer((_) async => 'ok');
  });

  tearDown(() => authEvents.close());

  void stubFunctionResult({required int status, Object? data}) {
    when(() => functions.invoke(
          'complete-password-change',
          body: any(named: 'body'),
        )).thenAnswer((_) async => FunctionResponse(status: status, data: data));
  }

  Future<AuthCubit> startedCubit() async {
    final cubit = AuthCubit(
      supabase: client,
      adminService: adminService,
      retryDelay: Duration.zero,
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));
    return cubit;
  }

  // THE BUG: a manager created by the superadmin set their new password, the
  // change succeeded, and the app then tried to refresh the session it had just
  // caused the server to delete — leaving the user stuck on the password screen
  // reading "refresh_token_not_found" even though the password had changed.
  test('signs in with the new password instead of refreshing a dead session',
      () async {
    stubFunctionResult(status: 200, data: {'success': true});

    final cubit = await startedCubit();
    final seen = <app.AuthState>[];
    final sub = cubit.stream.listen(seen.add);

    await cubit.completePasswordChange(newPassword);

    verify(() => auth.signInWithPassword(
          email: email,
          password: newPassword,
        )).called(1);
    expect(cubit.state, isA<app.AuthAuthenticated>());
    expect(
      seen.whereType<app.AuthError>(),
      isEmpty,
      reason: 'a successful password change must not surface an error',
    );

    await sub.cancel();
    await cubit.close();
  });

  // The change already went through, so telling the user it failed would send
  // them back to a password that no longer works.
  test('tells the user the password changed when the re-login fails', () async {
    stubFunctionResult(status: 200, data: {'success': true});
    when(() => auth.signInWithPassword(
          email: any(named: 'email'),
          password: any(named: 'password'),
        )).thenThrow(AuthRetryableFetchException(message: 'no connection'));

    final cubit = await startedCubit();
    await cubit.completePasswordChange(newPassword);

    expect(cubit.state, isA<app.AuthError>());
    expect(
      (cubit.state as app.AuthError).message,
      contains('Lozinka je promijenjena'),
    );

    await cubit.close();
  });

  // The other half: when the function itself fails nothing changed server-side,
  // so the old password still works and the user must simply try again.
  test('reports a failed change without claiming the password changed',
      () async {
    stubFunctionResult(status: 400, data: {'error': 'Lozinka je prekratka'});

    final cubit = await startedCubit();
    await cubit.completePasswordChange(newPassword);

    verifyNever(() => auth.signInWithPassword(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ));
    expect(cubit.state, isA<app.AuthError>());
    expect(
      (cubit.state as app.AuthError).message,
      contains('Lozinka je prekratka'),
    );

    await cubit.close();
  });
}
