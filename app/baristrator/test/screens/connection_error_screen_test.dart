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
