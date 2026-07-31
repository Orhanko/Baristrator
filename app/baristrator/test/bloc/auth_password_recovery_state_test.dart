import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:baristrator/bloc/auth/auth_state.dart';

void main() {
  const user = User(
    id: 'u1',
    appMetadata: {},
    userMetadata: {},
    aud: 'authenticated',
    createdAt: '2026-07-29T00:00:00Z',
  );

  group('AuthPasswordRecovery', () {
    test('submitting is a distinct state from idle', () {
      // If isSubmitting were left out of props, bloc would treat the submit
      // transition as a duplicate and drop it — the button would never show
      // its spinner and the screen would look frozen.
      expect(
        const AuthPasswordRecovery(user: user, isSubmitting: true),
        isNot(const AuthPasswordRecovery(user: user)),
      );
    });

    test('an error after submitting is a distinct state', () {
      expect(
        const AuthPasswordRecovery(user: user, errorMessage: 'Greška'),
        isNot(const AuthPasswordRecovery(user: user, isSubmitting: true)),
      );
    });

    test('defaults to not submitting', () {
      expect(const AuthPasswordRecovery(user: user).isSubmitting, isFalse);
    });
  });
}
