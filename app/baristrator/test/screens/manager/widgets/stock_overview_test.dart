import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:baristrator/screens/manager/widgets/stock_overview.dart';

void main() {
  Future<void> pumpTile(
    WidgetTester tester, {
    required double total,
    required double bar,
    required double storage,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StockOverviewTile(
            name: 'Medovača',
            total: total,
            unit: 'l',
            barQuantity: bar,
            storageQuantity: storage,
          ),
        ),
      ),
    );
  }

  group('StockOverviewTile', () {
    // Regression: Ukupno stanje rounded 0.65 to 0.7 while Početna showed 0.65.
    testWidgets('shows a fractional total at full precision', (tester) async {
      await pumpTile(tester, total: 0.65, bar: 0.65, storage: 0);

      expect(find.text('0.65'), findsOneWidget);
      expect(find.text('0.7'), findsNothing);
    });

    testWidgets('shows fractional location badges at full precision',
        (tester) async {
      await pumpTile(tester, total: 0.9, bar: 0.65, storage: 0.25);

      expect(find.text('0.65 l'), findsOneWidget);
      expect(find.text('0.25 l'), findsOneWidget);
    });

    testWidgets('renders whole numbers without decimals', (tester) async {
      await pumpTile(tester, total: 12, bar: 12, storage: 0);

      expect(find.text('12'), findsOneWidget);
      expect(find.text('12 l'), findsOneWidget);
      expect(find.text('0 l'), findsOneWidget);
    });
  });
}
