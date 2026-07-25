import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:baristrator/bloc/auth/auth_cubit.dart';
import 'package:baristrator/bloc/auth/auth_state.dart' as app;
import 'package:baristrator/services/admin_service.dart';

class MockSupabaseClient extends Mock implements SupabaseClient {}

class MockGoTrueClient extends Mock implements GoTrueClient {}

class MockAdminService extends Mock implements AdminService {}

class MockRealtimeChannel extends Mock implements RealtimeChannel {}

class MockUserResponse extends Mock implements UserResponse {}

/// Builds a JWT whose payload carries [amr], mimicking a Supabase access token.
String _jwtWithAmr(List<Map<String, dynamic>> amr) {
  String seg(Map<String, dynamic> m) =>
      base64Url.encode(utf8.encode(jsonEncode(m))).replaceAll('=', '');
  return '${seg({'alg': 'HS256', 'typ': 'JWT'})}.${seg({'amr': amr})}.sig';
}

void main() {
  late MockSupabaseClient client;
  late MockGoTrueClient auth;
  late MockAdminService adminService;
  late MockRealtimeChannel channel;
  late StreamController<AuthState> authEvents;

  const user = User(
    id: 'user-1',
    appMetadata: {},
    userMetadata: {'full_name': 'Test Manager'},
    aud: 'authenticated',
    email: 'manager@example.com',
    createdAt: '2026-01-01T00:00:00Z',
  );

  /// A session minted from a password-recovery link: its `amr` records that the
  /// session was *born* from a recovery, and Supabase never clears that claim
  /// when the password is subsequently changed.
  final recoverySession = Session(
    accessToken: _jwtWithAmr([
      {'method': 'recovery', 'timestamp': 1},
    ]),
    tokenType: 'bearer',
    expiresIn: 3600,
    refreshToken: 'refresh-token',
    user: user,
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
    adminService = MockAdminService();
    channel = MockRealtimeChannel();
    authEvents = StreamController<AuthState>.broadcast();

    final userResponse = MockUserResponse();
    when(() => userResponse.user).thenReturn(user);

    when(() => client.auth).thenReturn(auth);
    when(() => auth.onAuthStateChange).thenAnswer((_) => authEvents.stream);
    when(() => auth.currentSession).thenReturn(recoverySession);
    when(() => auth.currentUser).thenReturn(user);
    when(() => auth.getUser()).thenAnswer((_) async => userResponse);

    // Admin short-circuits the role lookup, so no Postgrest mocking is needed.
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
  });

  tearDown(() => authEvents.close());

  group('AuthCubit startup with a recovery-born session', () {
    // Regression: after a completed reset, updateUser leaves the recovery
    // access token in place and supabase_flutter persists it. Deriving
    // "user is resetting their password" from that token dropped the user
    // back onto the "Nova lozinka" screen on every cold start.
    test('does not re-enter password recovery when no recovery event fires',
        () async {
      final cubit = AuthCubit(supabase: client, adminService: adminService);
      final seen = <app.AuthState>[];
      final sub = cubit.stream.listen(seen.add);

      await Future<void>.delayed(const Duration(milliseconds: 100));

      expect(
        seen.whereType<app.AuthPasswordRecovery>(),
        isEmpty,
        reason: 'a persisted recovery token must not re-trigger the reset flow',
      );
      expect(cubit.state, isA<app.AuthAuthenticated>());

      await sub.cancel();
      await cubit.close();
    });

    // Guard against over-correcting: a genuine deep-link recovery must still work.
    test('still enters password recovery on a real passwordRecovery event',
        () async {
      final cubit = AuthCubit(supabase: client, adminService: adminService);
      final seen = <app.AuthState>[];
      final sub = cubit.stream.listen(seen.add);

      authEvents.add(AuthState(AuthChangeEvent.passwordRecovery, recoverySession));
      await Future<void>.delayed(const Duration(milliseconds: 100));

      expect(seen.whereType<app.AuthPasswordRecovery>(), isNotEmpty);

      await sub.cancel();
      await cubit.close();
    });
  });
}
