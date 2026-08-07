import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:baristrator/services/account_service.dart';
import 'package:baristrator/widgets/delete_account_sheet.dart';

/// Stand-in for AccountService so the sheet can be driven without Supabase.
/// Only public members are part of the interface, so implementing the two
/// methods is enough.
class _FakeAccountService implements AccountService {
  _FakeAccountService({this.throwMessage});

  final String? throwMessage;
  int deleteCalls = 0;
  String? lastPassword;

  @override
  Future<void> deleteOwnAccount(String password) async {
    deleteCalls++;
    lastPassword = password;
    if (throwMessage != null) throw Exception(throwMessage);
  }

  @override
  Future<AccountDeletionPreview> deletionPreview() async =>
      throw UnimplementedError('the sheet never loads its own preview');
}

/// Stand-in whose `deleteOwnAccount` hangs until [completer] is resolved, so
/// tests can observe in-flight state (double-submit, pop-blocking) instead of
/// racing against an instantly-resolving future.
class _DelayedFakeAccountService implements AccountService {
  _DelayedFakeAccountService(this.completer);

  final Completer<void> completer;
  int deleteCalls = 0;

  @override
  Future<void> deleteOwnAccount(String password) async {
    deleteCalls++;
    await completer.future;
  }

  @override
  Future<AccountDeletionPreview> deletionPreview() async =>
      throw UnimplementedError('the sheet never loads its own preview');
}

Future<void> pumpSheet(
  WidgetTester tester, {
  required AccountDeletionPreview preview,
  required AccountService service,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: DeleteAccountSheet(preview: preview, service: service),
      ),
    ),
  );
}

void main() {
  const noBlockers = AccountDeletionPreview(
    cascadesVenue: false,
    venues: [],
    blockerMessage: null,
  );

  testWidgets('self deletion asks only for the password', (tester) async {
    await pumpSheet(tester, preview: noBlockers, service: _FakeAccountService());

    expect(find.text('Obriši nalog'), findsWidgets);
    expect(find.byType(TextField), findsOneWidget);
    // No venue warning when only the caller's own account goes.
    expect(find.textContaining('zaposlenika'), findsNothing);
  });

  testWidgets('venue cascade names the venue and its employee count',
      (tester) async {
    await pumpSheet(
      tester,
      preview: const AccountDeletionPreview(
        cascadesVenue: true,
        venues: [
          AccountDeletionVenue(
            id: 'v1',
            name: 'Kafe Bar Sarajevo',
            employeeCount: 4,
          ),
        ],
        blockerMessage: null,
      ),
      service: _FakeAccountService(),
    );

    expect(find.textContaining('Kafe Bar Sarajevo'), findsOneWidget);
    expect(find.textContaining('trenutno ih je 4'), findsOneWidget);
  });

  testWidgets('the employee count is described as the ACTIVE headcount only',
      (tester) async {
    // employee_count counts active non-manager memberships; former employees'
    // records are destroyed too. The sheet must not present the number as the
    // total, or it understates an irreversible action.
    await pumpSheet(
      tester,
      preview: const AccountDeletionPreview(
        cascadesVenue: true,
        venues: [
          AccountDeletionVenue(id: 'v1', name: 'Kafe A', employeeCount: 2),
        ],
        blockerMessage: null,
      ),
      service: _FakeAccountService(),
    );

    expect(find.textContaining('aktivnih (trenutno ih je 2) i bivših'),
        findsOneWidget);
    // The bare "N zaposlenika" phrasing implied the count was the whole story.
    expect(find.textContaining('2 zaposlenika'), findsNothing);
  });

  testWidgets('a multi-venue cascade names every venue, not just the first',
      (tester) async {
    await pumpSheet(
      tester,
      preview: const AccountDeletionPreview(
        cascadesVenue: true,
        venues: [
          AccountDeletionVenue(id: 'v1', name: 'Kafe A', employeeCount: 2),
          AccountDeletionVenue(id: 'v2', name: 'Kafe B', employeeCount: 3),
        ],
        blockerMessage: null,
      ),
      service: _FakeAccountService(),
    );

    expect(find.textContaining('Kafe A'), findsOneWidget);
    expect(find.textContaining('Kafe B'), findsOneWidget);
    // Counts are summed across venues, not taken from the first one.
    expect(find.textContaining('trenutno ih je 5'), findsOneWidget);
  });

  testWidgets('a blocker replaces the password field', (tester) async {
    await pumpSheet(
      tester,
      preview: const AccountDeletionPreview(
        cascadesVenue: false,
        venues: [],
        blockerMessage:
            'Imate otvorenu smjenu. Zatvorite je prije brisanja naloga.',
      ),
      service: _FakeAccountService(),
    );

    expect(find.textContaining('Imate otvorenu smjenu'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('an empty password does not call the service', (tester) async {
    final service = _FakeAccountService();
    await pumpSheet(tester, preview: noBlockers, service: service);

    await tester.tap(find.text('Obriši nalog').last);
    await tester.pumpAndSettle();

    expect(service.deleteCalls, 0);
    expect(find.text('Unesite lozinku.'), findsOneWidget);
  });

  testWidgets('a failed deletion shows the Bosnian message inline',
      (tester) async {
    final service = _FakeAccountService(throwMessage: 'Lozinka nije tačna.');
    await pumpSheet(tester, preview: noBlockers, service: service);

    await tester.enterText(find.byType(TextField), 'wrong-password');
    await tester.tap(find.text('Obriši nalog').last);
    await tester.pumpAndSettle();

    expect(service.deleteCalls, 1);
    expect(service.lastPassword, 'wrong-password');
    expect(find.text('Lozinka nije tačna.'), findsOneWidget);
  });

  testWidgets('a second tap while deleting does not call the service again',
      (tester) async {
    final completer = Completer<void>();
    final service = _DelayedFakeAccountService(completer);
    await pumpSheet(tester, preview: noBlockers, service: service);

    await tester.enterText(find.byType(TextField), 'my-password');
    // Both taps land against the same still-mounted closure: setState marks
    // the widget dirty but does not rebuild synchronously, so a second tap
    // arriving before the next frame reaches _confirmDelete just like a real
    // fast double-tap would.
    await tester.tap(find.text('Obriši nalog').last);
    await tester.tap(find.text('Obriši nalog').last);
    await tester.pump();

    expect(service.deleteCalls, 1);

    completer.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('a deletion in flight blocks the pop', (tester) async {
    final completer = Completer<void>();
    final service = _DelayedFakeAccountService(completer);
    await pumpSheet(tester, preview: noBlockers, service: service);

    expect(tester.widget<PopScope>(find.byType(PopScope)).canPop, isTrue);

    await tester.enterText(find.byType(TextField), 'my-password');
    await tester.tap(find.text('Obriši nalog').last);
    await tester.pump();

    expect(tester.widget<PopScope>(find.byType(PopScope)).canPop, isFalse);

    completer.complete();
    await tester.pumpAndSettle();
  });

  group('showAccountDeletedDialog', () {
    testWidgets('confirms the deletion in Bosnian and cannot be dismissed by '
        'tapping the barrier', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showAccountDeletedDialog(context),
                child: const Text('go'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.text('Nalog obrisan'), findsOneWidget);
      expect(find.textContaining('trajno obrisani'), findsOneWidget);

      // barrierDismissible: false — an irreversible action's acknowledgement
      // must not be dismissed by a stray tap outside it.
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);

      await tester.tap(find.text('U redu'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('the caller tears down only after the dialog is dismissed',
        (tester) async {
      // The ordering finding: the dialog must not outlive the route it is
      // anchored to, so the teardown has to wait on it.
      final events = <String>[];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (rootContext) => ElevatedButton(
                onPressed: () => Navigator.of(rootContext).push(
                  MaterialPageRoute<void>(
                    builder: (_) => Scaffold(
                      body: Builder(
                        builder: (pushedContext) => ElevatedButton(
                          onPressed: () async {
                            await showAccountDeletedDialog(pushedContext);
                            events.add('dialog dismissed');
                            Navigator.of(pushedContext)
                                .popUntil((route) => route.isFirst);
                            events.add('torn down');
                          },
                          child: const Text('delete'),
                        ),
                      ),
                    ),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('delete'));
      await tester.pumpAndSettle();

      // Dialog is up and nothing has been torn down yet.
      expect(find.text('Nalog obrisan'), findsOneWidget);
      expect(events, isEmpty);
      expect(find.text('open'), findsNothing);

      await tester.tap(find.text('U redu'));
      await tester.pumpAndSettle();

      expect(events, ['dialog dismissed', 'torn down']);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('open'), findsOneWidget);
    });
  });
}
