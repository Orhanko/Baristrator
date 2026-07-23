import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:baristrator/widgets/correction_chooser.dart';

void main() {
  Widget wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

  CorrectionOption opt(String title, String desc, VoidCallback onTap) =>
      CorrectionOption(
        icon: Icons.edit_outlined,
        color: Colors.amber,
        title: title,
        description: desc,
        onSelected: onTap,
      );

  testWidgets('renders header, prompt, and one row per option', (tester) async {
    await tester.pumpWidget(wrap(CorrectionChooserSheet(
      itemName: "Jack Daniel's",
      options: [
        opt('Prebrojao/la sam stvarno stanje', 'Fizički sam izbrojao.', () {}),
        opt('Pogrešno evidentirana prodaja', 'Prodano drugačije.', () {}),
      ],
    )));

    expect(find.textContaining("Jack Daniel's"), findsOneWidget);
    expect(find.text('Šta želite ispraviti?'), findsOneWidget);
    expect(find.text('Prebrojao/la sam stvarno stanje'), findsOneWidget);
    expect(find.text('Pogrešno evidentirana prodaja'), findsOneWidget);
    expect(find.text('Fizički sam izbrojao.'), findsOneWidget);
  });

  testWidgets('tapping a row invokes only that option callback', (tester) async {
    var stock = 0;
    var sale = 0;
    await tester.pumpWidget(wrap(CorrectionChooserSheet(
      itemName: 'Cola',
      options: [
        opt('Prebrojao/la sam stvarno stanje', 'x', () => stock++),
        opt('Pogrešno evidentirana prodaja', 'y', () => sale++),
      ],
    )));

    await tester.tap(find.text('Pogrešno evidentirana prodaja'));
    await tester.pumpAndSettle();

    expect(sale, 1);
    expect(stock, 0);
  });
}
