import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:baristrator/widgets/correction_chooser.dart';

void main() {
  Widget wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

  CorrectionOption opt(
    String title,
    String desc,
    VoidCallback onTap, {
    bool dividerAbove = false,
  }) =>
      CorrectionOption(
        icon: Icons.edit_outlined,
        color: Colors.amber,
        title: title,
        description: desc,
        onSelected: onTap,
        dividerAbove: dividerAbove,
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

  testWidgets('tapping a row invokes only that option callback',
      (tester) async {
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

  testWidgets(
      'category marker paints the accent on a tile and bar, not the title',
      (tester) async {
    await tester.pumpWidget(wrap(CorrectionChooserSheet(
      itemName: 'Cola',
      options: [
        CorrectionOption(
          icon: Icons.local_shipping_outlined,
          color: Colors.green,
          title: 'Pogrešno evidentirano dodavanje zaliha',
          description: 'Dodavanje robe je pogrešno evidentirano.',
          onSelected: () {},
          categoryMarker: true,
        ),
      ],
    )));

    final title = tester.widget<Text>(
      find.text('Pogrešno evidentirano dodavanje zaliha'),
    );
    expect(title.style?.color, isNot(Colors.green));

    final icon =
        tester.widget<Icon>(find.byIcon(Icons.local_shipping_outlined));
    expect(icon.color, Colors.green);

    final tile = find.byWidgetPredicate((widget) {
      if (widget is! Container) return false;
      final decoration = widget.decoration;
      return decoration is BoxDecoration &&
          decoration.color == Colors.green.withValues(alpha: 0.2);
    });
    expect(tile, findsOneWidget);

    final bar = find.byWidgetPredicate(
      (widget) => widget is Container && widget.color == Colors.green,
    );
    expect(bar, findsOneWidget);
    expect(tester.getSize(bar).width, 4);

    final chevron = tester.widget<Icon>(find.byIcon(Icons.chevron_right));
    expect(chevron.color, isNot(Colors.green));

    final card = find.byWidgetPredicate((widget) {
      if (widget is! Container) return false;
      final decoration = widget.decoration;
      return decoration is BoxDecoration &&
          decoration.color == const Color(0xFFEEEEEE);
    });
    expect(card, findsOneWidget);
  });

  testWidgets('category marker uses a lighter grey card in dark mode',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(brightness: Brightness.dark),
      home: Scaffold(
        body: CorrectionChooserSheet(
          itemName: 'Cola',
          options: [
            CorrectionOption(
              icon: Icons.remove_shopping_cart_outlined,
              color: Colors.red,
              title: 'Pogrešno evidentirana prodaja',
              description: 'Prodano je drugačije.',
              onSelected: () {},
              categoryMarker: true,
            ),
          ],
        ),
      ),
    ));

    final card = find.byWidgetPredicate((widget) {
      if (widget is! Container) return false;
      final decoration = widget.decoration;
      return decoration is BoxDecoration &&
          decoration.color == const Color(0xFF3A3A3A);
    });
    expect(card, findsOneWidget);
  });

  testWidgets('a plain option still paints its title in the option color',
      (tester) async {
    await tester.pumpWidget(wrap(CorrectionChooserSheet(
      itemName: 'Cola',
      options: [
        CorrectionOption(
          icon: Icons.local_shipping_outlined,
          color: Colors.green,
          title: 'Stigla je roba',
          description: 'Dodavanje zaliha.',
          onSelected: () {},
        ),
      ],
    )));

    final title = tester.widget<Text>(find.text('Stigla je roba'));
    expect(title.style?.color, Colors.green);
  });

  testWidgets('draws no divider when no option asks for one', (tester) async {
    await tester.pumpWidget(wrap(CorrectionChooserSheet(
      itemName: 'Cola',
      options: [
        opt('Stigla je roba', 'x', () {}),
        opt('Prodano', 'y', () {}),
      ],
    )));

    expect(find.byType(Divider), findsNothing);
  });

  testWidgets('draws a divider above an option that asks for one',
      (tester) async {
    await tester.pumpWidget(wrap(CorrectionChooserSheet(
      itemName: 'Cola',
      options: [
        opt('Stigla je roba', 'x', () {}),
        opt('Prodano', 'y', () {}),
        opt('Ispravi stanje', 'z', () {}, dividerAbove: true),
      ],
    )));

    expect(find.byType(Divider), findsOneWidget);
  });

  testWidgets('keeps the category marker through showCorrectionChooser',
      (tester) async {
    await tester.pumpWidget(wrap(Builder(
      builder: (context) => ElevatedButton(
        onPressed: () => showCorrectionChooser(
          context,
          itemName: 'Cola',
          options: [
            CorrectionOption(
              icon: Icons.local_shipping_outlined,
              color: Colors.green,
              title: 'Pogrešno evidentirano dodavanje zaliha',
              description: 'Dodavanje robe je pogrešno evidentirano.',
              onSelected: () {},
              categoryMarker: true,
            ),
          ],
        ),
        child: const Text('open'),
      ),
    )));

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    final title = tester.widget<Text>(
      find.text('Pogrešno evidentirano dodavanje zaliha'),
    );
    expect(title.style?.color, isNot(Colors.green));
    expect(
      find.byWidgetPredicate(
        (widget) => widget is Container && widget.color == Colors.green,
      ),
      findsOneWidget,
    );
  });

  testWidgets('keeps the divider flag through showCorrectionChooser',
      (tester) async {
    await tester.pumpWidget(wrap(Builder(
      builder: (context) => ElevatedButton(
        onPressed: () => showCorrectionChooser(
          context,
          itemName: 'Cola',
          options: [
            opt('Prodano', 'y', () {}),
            opt('Ispravi stanje', 'z', () {}, dividerAbove: true),
          ],
        ),
        child: const Text('open'),
      ),
    )));

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.byType(Divider), findsOneWidget);
  });

  testWidgets('scrolls to later options when large text exceeds the sheet',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var corrected = 0;
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: const TextScaler.linear(3),
        ),
        child: child!,
      ),
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => showCorrectionChooser(
              context,
              itemName: 'Heineken 0% Pivo',
              title: 'Šta se desilo — Heineken 0% Pivo?',
              subtitle: 'Šank: 10 kom · Skladište: 0 kom',
              headerIcon: Icons.sync_alt,
              options: [
                opt(
                  'Stigla je roba',
                  'Dodavanje zaliha u šank (nabavka). Povećava se stanje u šanku.',
                  () {},
                ),
                opt(
                  'Prodano',
                  'Uklanja se iz šanka i ubraja se u prodaju aktivne smjene.',
                  () {},
                ),
                opt(
                  'Premjesti u skladište',
                  'Prebacivanje između šanka i skladišta. Ukupno stanje ostaje isto.',
                  () {},
                ),
                opt(
                  'Ispravi stanje',
                  'Stanje je pogrešno. Za više opcija, kliknite ovdje.',
                  () => corrected++,
                  dividerAbove: true,
                ),
              ],
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    final scrollable = find.byType(Scrollable);
    final position = tester.state<ScrollableState>(scrollable).position;
    expect(position.maxScrollExtent, greaterThan(0));

    await tester.drag(scrollable, Offset(0, -position.maxScrollExtent));
    await tester.pumpAndSettle();

    final correct = find.text('Ispravi stanje');
    expect(
      tester.getRect(correct).bottom,
      lessThanOrEqualTo(tester.view.physicalSize.height),
    );
    await tester.tap(correct);
    await tester.pumpAndSettle();

    expect(corrected, 1);
  });
}
