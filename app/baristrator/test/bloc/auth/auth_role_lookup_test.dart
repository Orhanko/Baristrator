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
