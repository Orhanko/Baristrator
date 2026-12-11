import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:baristrator/widgets/legal_links.dart';

void main() {
  Widget host(Widget child) => MaterialApp(home: Scaffold(body: child));

  group('LegalLinks', () {
    testWidgets('offers both documents the stores require', (tester) async {
      await tester.pumpWidget(host(LegalLinks(opener: (_) async => true)));

      expect(find.text('Uslovi korištenja'), findsOneWidget);
      expect(find.text('Politika privatnosti'), findsOneWidget);
    });

    testWidgets('underlines both, so they read as links', (tester) async {
      await tester.pumpWidget(host(LegalLinks(opener: (_) async => true)));

      for (final label in ['Uslovi korištenja', 'Politika privatnosti']) {
        expect(
          tester.widget<Text>(find.text(label)).style?.decoration,
          TextDecoration.underline,
          reason: '$label should look like a link',
        );
      }
    });

    testWidgets('opens the published URL for each document', (tester) async {
      final opened = <String>[];
      await tester.pumpWidget(host(LegalLinks(
        opener: (url) async {
          opened.add(url.toString());
          return true;
        },
      )));

      await tester.tap(find.text('Uslovi korištenja'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Politika privatnosti'));
      await tester.pumpAndSettle();

      expect(opened, [termsOfUseUrl, privacyPolicyUrl]);
    });

    testWidgets('names the site when no browser can take the link',
        (tester) async {
      await tester.pumpWidget(host(LegalLinks(opener: (_) async => false)));

      await tester.tap(find.text('Politika privatnosti'));
      await tester.pumpAndSettle();

      expect(find.textContaining('baristrator.ba'), findsOneWidget);
    });
  });

  group('LegalAcknowledgement', () {
    testWidgets('reports acceptance when tapped', (tester) async {
      bool? reported;
      await tester.pumpWidget(host(LegalAcknowledgement(
        value: false,
        onChanged: (value) => reported = value,
        opener: (_) async => true,
      )));

      await tester.tap(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();

      expect(reported, isTrue);
    });

    testWidgets('reflects an acceptance already given', (tester) async {
      await tester.pumpWidget(host(LegalAcknowledgement(
        value: true,
        onChanged: (_) {},
        opener: (_) async => true,
      )));

      expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
    });

    testWidgets('still reaches both documents', (tester) async {
      final opened = <String>[];
      await tester.pumpWidget(host(LegalAcknowledgement(
        value: false,
        onChanged: (_) {},
        opener: (url) async {
          opened.add(url.toString());
          return true;
        },
      )));

      await tester.tap(find.text('Politika privatnosti'));
      await tester.pumpAndSettle();

      expect(opened, [privacyPolicyUrl]);
    });
  });
}
