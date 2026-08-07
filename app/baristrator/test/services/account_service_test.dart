import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:baristrator/services/account_service.dart';

class MockSupabaseClient extends Mock implements SupabaseClient {}

class MockFunctionsClient extends Mock implements FunctionsClient {}

void main() {
  group('accountDeletionErrorMessage', () {
    test('maps a wrong password to Bosnian', () {
      expect(
        accountDeletionErrorMessage('invalid_password'),
        'Lozinka nije tačna.',
      );
    });

    test('maps the caller\'s own open shift', () {
      expect(
        accountDeletionErrorMessage('active_shift_own'),
        'Imate otvorenu smjenu. Zatvorite je prije brisanja naloga.',
      );
    });

    test('names the person holding the shift when the venue is blocked', () {
      expect(
        accountDeletionErrorMessage('active_shift_venue', detail: 'Amina H.'),
        'Smjena je trenutno otvorena (Amina H.). '
        'Mora biti zatvorena prije brisanja naloga.',
      );
    });

    test('falls back gracefully when the holder is unknown', () {
      expect(
        accountDeletionErrorMessage('active_shift_venue'),
        'Smjena je trenutno otvorena u vašem objektu. '
        'Mora biti zatvorena prije brisanja naloga.',
      );
    });

    test('treats the server placeholder name as unknown', () {
      expect(
        accountDeletionErrorMessage('active_shift_venue', detail: 'Nepoznato'),
        'Smjena je trenutno otvorena u vašem objektu. '
        'Mora biti zatvorena prije brisanja naloga.',
      );
    });

    test('never leaks an unknown code to the user', () {
      expect(
        accountDeletionErrorMessage('some_new_backend_code'),
        'Nešto nije u redu. Pokušajte ponovo.',
      );
    });

    test('handles a null code', () {
      expect(
        accountDeletionErrorMessage(null),
        'Nešto nije u redu. Pokušajte ponovo.',
      );
    });
  });

  group('parseAccountDeletionPreview', () {
    test('a null response does not throw a raw cast error', () {
      final preview = parseAccountDeletionPreview(null);
      expect(preview.isBlocked, isFalse);
      expect(preview.cascadesVenue, isFalse);
      expect(preview.venues, isEmpty);
    });

    test('a wrongly-typed response degrades instead of throwing', () {
      final preview = parseAccountDeletionPreview({
        'mode': 'venue_cascade',
        'venues': 'not-a-list',
        'blockers': 42,
      });
      expect(preview.isBlocked, isFalse);
      expect(preview.venues, isEmpty);
    });

    test('drops non-map junk mixed into venues and blockers', () {
      final preview = parseAccountDeletionPreview({
        'mode': 'venue_cascade',
        'venues': [
          'garbage',
          {'id': 'v1', 'name': 'Kafe Centar', 'employee_count': 3},
        ],
        'blockers': [
          7,
          {'code': 'invalid_password'},
        ],
      });
      expect(preview.venues, hasLength(1));
      expect(preview.venues.single.id, 'v1');
      expect(preview.blockerMessage, 'Lozinka nije tačna.');
    });

    test('parses a well-formed blocked response', () {
      final preview = parseAccountDeletionPreview({
        'mode': 'blocked',
        'blockers': [
          {'code': 'active_shift_venue', 'shift_holder': 'Amina H.'},
        ],
      });
      expect(preview.isBlocked, isTrue);
      expect(
        preview.blockerMessage,
        'Smjena je trenutno otvorena (Amina H.). '
        'Mora biti zatvorena prije brisanja naloga.',
      );
    });
  });

  group('guardAccountNetworkCall', () {
    test('passes a successful call through untouched', () async {
      final result = await guardAccountNetworkCall(() async => 'ok');
      expect(result, 'ok');
    });

    test('maps a network failure to the generic Bosnian fallback', () async {
      await expectLater(
        guardAccountNetworkCall<String>(
          () async => throw const SocketException('no route to host'),
        ),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            'Exception: Nešto nije u redu. Pokušajte ponovo.',
          ),
        ),
      );
    });
  });

  group('AccountService.deleteOwnAccount', () {
    late MockSupabaseClient client;
    late MockFunctionsClient functionsClient;
    late AccountService service;

    setUp(() {
      client = MockSupabaseClient();
      functionsClient = MockFunctionsClient();
      when(() => client.functions).thenReturn(functionsClient);
      service = AccountService(client: client);
    });

    // FunctionsClient.invoke (functions_client 2.5.0) never *returns* a
    // FunctionResponse for a non-2xx reply — it throws a FunctionException.
    // These tests mock that thrown-exception shape, not a returned response,
    // which is unreachable in the real client.

    test('a wrong password still produces exactly the Bosnian message',
        () async {
      when(() => functionsClient.invoke(any(), body: any(named: 'body')))
          .thenThrow(const FunctionException(
        status: 401,
        details: {'error': 'invalid_password', 'code': 'invalid_password'},
      ));

      await expectLater(
        service.deleteOwnAccount('wrong-pass'),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            'Exception: Lozinka nije tačna.',
          ),
        ),
      );
    });

    test('names the shift holder read off a thrown FunctionException body',
        () async {
      when(() => functionsClient.invoke(any(), body: any(named: 'body')))
          .thenThrow(const FunctionException(
        status: 409,
        details: {'code': 'active_shift_venue', 'detail': 'Amina H.'},
      ));

      await expectLater(
        service.deleteOwnAccount('any-pass'),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            'Exception: Smjena je trenutno otvorena (Amina H.). '
            'Mora biti zatvorena prije brisanja naloga.',
          ),
        ),
      );
    });

    test(
        'a non-JSON FunctionException body maps to the generic message '
        'without a cast error', () async {
      when(() => functionsClient.invoke(any(), body: any(named: 'body')))
          .thenThrow(const FunctionException(
        status: 500,
        details: 'Internal Server Error',
      ));

      await expectLater(
        service.deleteOwnAccount('any-pass'),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            'Exception: Nešto nije u redu. Pokušajte ponovo.',
          ),
        ),
      );
    });

    test('a dropped connection maps to the Bosnian fallback, not a raw error',
        () async {
      when(() => functionsClient.invoke(any(), body: any(named: 'body')))
          .thenThrow(const SocketException('no route to host'));

      await expectLater(
        service.deleteOwnAccount('any-pass'),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            'Exception: Nešto nije u redu. Pokušajte ponovo.',
          ),
        ),
      );
    });
  });
}
