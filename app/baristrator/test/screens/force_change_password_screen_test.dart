import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:baristrator/bloc/auth/auth_cubit.dart';
import 'package:baristrator/bloc/auth/auth_state.dart' as app;
import 'package:baristrator/screens/force_change_password_screen.dart';
import 'package:baristrator/services/admin_service.dart';
import 'package:baristrator/widgets/app_button.dart';

class MockSupabaseClient extends Mock implements SupabaseClient {}

class MockGoTrueClient extends Mock implements GoTrueClient {}

class MockAdminService extends Mock implements AdminService {}

void main() {
  late MockSupabaseClient client;
  late MockGoTrueClient auth;
  late MockAdminService adminService;
  late StreamController<AuthState> authEvents;
  late AuthCubit cubit;

  const user = User(
    id: 'user-1',
    appMetadata: {'must_change_password': true},
    userMetadata: {'full_name': 'Test Manager'},
    aud: 'authenticated',
    email: 'manager@example.com',
    createdAt: '2026-01-01T00:00:00Z',
  );

  const mustChange = app.AuthMustChangePassword(
    user: user,
    isEmployee: false,
    venueId: 'venue-1',
    venueName: 'Kafić Test',
    userName: 'Test Manager',
  );

  setUp(() {
    client = MockSupabaseClient();
    auth = MockGoTrueClient();
    adminService = MockAdminService();
    authEvents = StreamController<AuthState>.broadcast();

    when(() => client.auth).thenReturn(auth);
    when(() => auth.onAuthStateChange).thenAnswer((_) => authEvents.stream);
    when(() => auth.currentSession).thenReturn(null);
    when(() => auth.currentUser).thenReturn(null);
    when(() => auth.signOut()).thenAnswer((_) async {});
    when(() => adminService.isSystemAdmin()).thenAnswer((_) async => false);

    cubit = AuthCubit(supabase: client, adminService: adminService);
  });

  tearDown(() async {
    await cubit.close();
    await authEvents.close();
  });

  Future<void> pumpScreen(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider<AuthCubit>.value(
          value: cubit,
          child: const ForceChangePasswordScreen(state: mustChange),
        ),
      ),
    );
    await tester.pump();
  }

  AppButton submitButton(WidgetTester tester) => tester.widget<AppButton>(
        find.widgetWithText(AppButton, 'Spremi lozinku'),
      );

  testWidgets('asks every first-time user to accept the terms',
      (tester) async {
    await pumpScreen(tester);

    expect(find.byType(CheckboxListTile), findsOneWidget);
    expect(find.text('Uslovi korištenja'), findsOneWidget);
    expect(find.text('Politika privatnosti'), findsOneWidget);
  });

  testWidgets('will not let the password be saved before the terms are accepted',
      (tester) async {
    await pumpScreen(tester);

    expect(submitButton(tester).onPressed, isNull);

    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();

    expect(submitButton(tester).onPressed, isNotNull);
  });

  testWidgets('lets the user withdraw acceptance again', (tester) async {
    await pumpScreen(tester);

    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    expect(submitButton(tester).onPressed, isNotNull);

    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    expect(submitButton(tester).onPressed, isNull);
  });
}
