import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:baristrator/widgets/manager_sale_correction_dialog.dart';

void main() {
  Widget wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

  // Vinjak sold as 0.05 L servings at 3.00 KM each, 2 sold so far.
  Widget servingDialog({bool isActiveShift = false}) => wrap(
        ManagerSaleCorrectionDialog(
          itemName: 'Vinjak (0.05 L)',
          price: 3.00,
          unit: '0.05 L',
          currentNetSold: 2,
          barStockUnit: 'L',
          inventoryServingSize: 0.05,
          isActiveShift: isActiveShift,
        ),
      );

  group('serving item', () {
    testWidgets('multiplies count by the serving label in both cards',
        (tester) async {
      await tester.pumpWidget(servingDialog());

      expect(find.text('2 × 0.05 L'), findsNWidgets(2));
      expect(find.textContaining('2 0.05 L'), findsNothing);
    });

    testWidgets('shows the money each card is worth', (tester) async {
      await tester.pumpWidget(servingDialog());

      expect(find.text('6.00 KM'), findsNWidgets(2));
    });

    testWidgets('marks the input as counting servings', (tester) async {
      await tester.pumpWidget(servingDialog());

      expect(find.text('× 0.05 L'), findsOneWidget);
    });

    testWidgets('updates the corrected card as the manager types',
        (tester) async {
      await tester.pumpWidget(servingDialog());

      // First field is the quantity; the second is the optional reason.
      await tester.enterText(find.byType(TextField).first, '5');
      await tester.pump();

      expect(find.text('5 × 0.05 L'), findsOneWidget);
      expect(find.text('15.00 KM'), findsOneWidget);
    });

    testWidgets('multiplies in the impact message too', (tester) async {
      await tester.pumpWidget(servingDialog());

      await tester.enterText(find.byType(TextField).first, '5');
      await tester.pump();

      expect(
        find.textContaining('se povećava za 3 × 0.05 L'),
        findsOneWidget,
      );
    });
  });

  group('piece item', () {
    testWidgets('shows the display unit with no multiplication',
        (tester) async {
      await tester.pumpWidget(wrap(const ManagerSaleCorrectionDialog(
        itemName: 'Coca Cola',
        price: 2.50,
        unit: 'pcs',
        currentNetSold: 3,
        barStockUnit: 'pcs',
        isActiveShift: false,
      )));

      expect(find.text('3 kom'), findsNWidgets(2));
      expect(find.textContaining('×'), findsNothing);
      expect(find.text('7.50 KM'), findsNWidgets(2));
    });
  });

  group('shift wording', () {
    testWidgets('closed shift does not claim the shift is active',
        (tester) async {
      await tester.pumpWidget(servingDialog());

      expect(find.textContaining('u aktivnoj smjeni'), findsNothing);
      expect(find.textContaining('u ovoj smjeni'), findsOneWidget);
    });

    testWidgets('active shift keeps the active wording', (tester) async {
      await tester.pumpWidget(servingDialog(isActiveShift: true));

      expect(find.textContaining('u aktivnoj smjeni'), findsOneWidget);
    });
  });
}
