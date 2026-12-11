import 'package:baristrator/models/shift.dart';
import 'package:baristrator/models/shift_cost_entry.dart';
import 'package:baristrator/widgets/shift_history.dart';
import 'package:baristrator/widgets/square_stretch.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final shift = Shift(
    id: 'shift-1',
    venueId: 'venue-1',
    startTime: DateTime(2026, 9, 30, 8),
    endTime: DateTime(2026, 9, 30, 16),
    status: 'completed',
    startingMoney: 0,
    totalMoney: 0,
    cost: 0,
    expectedMoney: 0,
    createdAt: DateTime(2026, 9, 30),
    updatedAt: DateTime(2026, 9, 30),
  );

  Future<void> pumpSoldItem(
    WidgetTester tester, {
    required double textScale,
  }) {
    tester.view.physicalSize = const Size(320, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    return tester.pumpWidget(
      MaterialApp(
        builder: (context, child) {
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
            ),
            child: child!,
          );
        },
        home: Scaffold(
          body: ClosedShiftDetailContent(
            venueId: 'venue-1',
            userName: 'Ana',
            shift: shift,
            itemDetails: const [
              {
                'sold': 109,
                'price': 2.0,
                'revenue': 218.0,
                'inventory_item_id': 'item-1',
                'item_name': 'Kafa',
                'unit': 'pcs',
              },
            ],
            costEntries: const <ShiftCostEntry>[],
            enableManagerSaleCorrection: true,
            bottomButton: SizedBox.shrink(),
          ),
        ),
      ),
    );
  }

  Size editButtonSize(WidgetTester tester) {
    return tester.getSize(
      find.ancestor(
        of: find.byIcon(Icons.edit_outlined),
        matching: find.byType(Ink),
      ),
    );
  }

  testWidgets(
      'puts the line total under the quantity and grows the edit button',
      (tester) async {
    await pumpSoldItem(tester, textScale: 1);

    final qty = tester.getRect(find.text('109 × 2.00'));
    final total = tester.getRect(find.text('218.00 KM'));
    final name = tester.getRect(find.text('Kafa'));
    final button = editButtonSize(tester);

    expect(total.top, greaterThan(qty.bottom - 0.5));
    expect(total.left, closeTo(qty.left, 1));
    expect(button.height, closeTo(36, 1));
    expect(button.width, closeTo(button.height, 0.5));
    expect(button.height, lessThan(total.bottom - name.top));
    expect(
      button.width,
      lessThanOrEqualTo(
          tester.getSize(find.byType(TrailingMatchSquare)).width / 4 + 0.5),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'larger item text does not push the edit button past a quarter row',
      (tester) async {
    await pumpSoldItem(tester, textScale: 1);
    final compact = editButtonSize(tester).height;

    await pumpSoldItem(tester, textScale: 1.6);
    await tester.scrollUntilVisible(
      find.text('Evidentirani troškovi'),
      400,
    );
    final row = tester.getSize(find.byType(TrailingMatchSquare));
    final larger = editButtonSize(tester).height;

    expect(larger, closeTo(36 * 1.6, 1));
    expect(larger, greaterThan(compact + 8));
    expect(larger, lessThanOrEqualTo(row.width / 4 + 0.5));
    final title = tester.getSize(find.text('Evidentirani troškovi'));
    expect(title.width, greaterThan(100));
    expect(title.height, lessThan(120));
    expect(tester.takeException(), isNull);
  });

  testWidgets('edit button stays within a quarter of a tall sold item row',
      (tester) async {
    tester.view.physicalSize = const Size(320, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) {
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(2),
            ),
            child: child!,
          );
        },
        home: Scaffold(
          body: ClosedShiftDetailContent(
            venueId: 'venue-1',
            userName: 'Ana',
            shift: shift,
            itemDetails: const [
              {
                'sold': 4,
                'price': 2.5,
                'revenue': 10.0,
                'inventory_item_id': 'item-1',
                'item_name': 'Jabukovača (0.05 L)',
                'unit': '0.05 L',
              },
            ],
            costEntries: const <ShiftCostEntry>[],
            enableManagerSaleCorrection: true,
            bottomButton: SizedBox.shrink(),
          ),
        ),
      ),
    );

    final row = tester.getSize(find.byType(TrailingMatchSquare));
    final button = editButtonSize(tester);
    final name = tester.getSize(find.text('Jabukovača (0.05 L)'));

    expect(button.width, closeTo(row.width / 4, 1));
    expect(button.height, closeTo(button.width, 0.5));
    expect(name.width, greaterThan(button.width));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'cost edit and delete grow with text and stay smaller than the sold item button',
      (tester) async {
    Future<void> pump(double textScale) {
      tester.view.physicalSize = const Size(320, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      return tester.pumpWidget(
        MaterialApp(
          builder: (context, child) {
            return MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(textScale),
              ),
              child: child!,
            );
          },
          home: Scaffold(
            body: ClosedShiftDetailContent(
              venueId: 'venue-1',
              userName: 'Ana',
              shift: shift,
              itemDetails: const [
                {
                  'sold': 1,
                  'price': 2.5,
                  'revenue': 2.5,
                  'inventory_item_id': 'item-1',
                  'item_name': 'Kafa',
                  'unit': 'pcs',
                },
              ],
              costEntries: [
                ShiftCostEntry(
                  id: 'cost-1',
                  shiftId: 'shift-1',
                  venueId: 'venue-1',
                  type: 'withdrawal',
                  amount: 5,
                  description: 'Namirnice',
                  createdAt: DateTime(2026, 9, 30, 12),
                ),
              ],
              enableManagerSaleCorrection: true,
              bottomButton: const SizedBox.shrink(),
            ),
          ),
        ),
      );
    }

    await pump(1);
    await tester.scrollUntilVisible(find.byTooltip('Uredi trošak'), 400);
    final normalEdit = tester.getSize(find.byTooltip('Uredi trošak'));
    final normalDelete = tester.getSize(find.byTooltip('Obriši trošak'));
    expect(normalEdit.width, closeTo(36, 1));
    expect(normalEdit.height, closeTo(normalEdit.width, 0.5));
    expect(normalDelete.width, closeTo(normalEdit.width, 0.5));

    await pump(1.6);
    await tester.scrollUntilVisible(find.byTooltip('Uredi trošak'), 400);
    final grownEdit = tester.getSize(find.byTooltip('Uredi trošak'));
    final grownDelete = tester.getSize(find.byTooltip('Obriši trošak'));
    final sold = tester.getSize(
      find.byTooltip('Ispravka prodaje (menadžer)'),
    );

    expect(grownEdit.width, greaterThan(normalEdit.width + 6));
    expect(grownEdit.width, lessThan(sold.width - 6));
    expect(grownDelete.width, closeTo(grownEdit.width, 0.5));
    expect(grownEdit.height, closeTo(grownEdit.width, 0.5));
    expect(tester.takeException(), isNull);
  });
}
