import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:baristrator/widgets/manager_sale_correction_dialog.dart';
import 'package:baristrator/widgets/shift_start_snapshot_correction_dialog.dart';

void main() {
  Widget wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

  testWidgets('sale correction dialog shows its consequence banner',
      (tester) async {
    await tester.pumpWidget(wrap(const ManagerSaleCorrectionDialog(
      itemName: 'Cola',
      price: 2.5,
      unit: 'kom',
      currentNetSold: 8,
      barStockUnit: 'kom',
    )));

    expect(find.textContaining('Mijenja prodani iznos smjene'), findsOneWidget);
  });

  testWidgets('snapshot correction dialog shows its consequence banner',
      (tester) async {
    await tester.pumpWidget(wrap(const ShiftStartSnapshotCorrectionDialog(
      itemName: 'Cola',
      unit: 'kom',
      currentStartQuantity: 15,
      currentBarStockQuantity: 5,
    )));

    expect(
      find.textContaining('Trenutne zalihe na šanku se pomjeraju'),
      findsOneWidget,
    );
  });
}
