import 'package:flutter_test/flutter_test.dart';
import 'package:baristrator/services/account_service.dart';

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
}
