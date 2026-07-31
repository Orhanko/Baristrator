import 'package:flutter_test/flutter_test.dart';
import 'package:baristrator/utils/user_facing_error.dart';

void main() {
  group('password change', () {
    test('translates the same-password rejection', () {
      // Verbatim from Supabase, as it reached the SnackBar.
      const raw = 'AuthApiException(message: New password should be different '
          'from the old password., statusCode: 422, code: same_password)';

      expect(
        userFacingError(raw),
        'Nova lozinka mora biti različita od stare',
      );
    });

    test('never leaks an exception type to the user', () {
      const raw = 'AuthApiException(message: Some unmapped backend complaint, '
          'statusCode: 500, code: unexpected_failure)';

      final shown = userFacingError(
        raw,
        fallback: 'Lozinka nije promijenjena. Pokušajte ponovo.',
      );

      expect(shown, 'Lozinka nije promijenjena. Pokušajte ponovo.');
      expect(shown, isNot(contains('Exception')));
      expect(shown, isNot(contains('statusCode')));
    });
  });
}
