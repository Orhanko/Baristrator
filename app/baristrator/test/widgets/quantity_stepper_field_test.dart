import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:baristrator/widgets/quantity_stepper_field.dart';
import 'package:baristrator/widgets/square_stretch.dart';

void main() {
  Future<void> pumpField(WidgetTester tester, {required double scale}) {
    return tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scale),
          ),
          child: child!,
        ),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: QuantityStepperField(
              controller: TextEditingController(),
              stepQty: 1,
              onDecrement: () {},
              onIncrement: () {},
            ),
          ),
        ),
      ),
    );
  }

  void expectSquareButtons(WidgetTester tester) {
    final field = tester.getSize(find.byType(TextFormField));
    for (final icon in [Icons.remove, Icons.add]) {
      final button = tester.getSize(
        find.ancestor(
          of: find.byIcon(icon),
          matching: find.byType(SquareStretch),
        ),
      );
      expect(button.height, closeTo(field.height, 1));
      expect(button.width, closeTo(button.height, 0.5));
      final mark = tester.getSize(
        find.ancestor(
          of: find.byIcon(icon),
          matching: find.byType(FittedBox),
        ),
      );
      expect(mark.width, greaterThan(button.width * 0.5));
      expect(mark.height, greaterThan(button.height * 0.5));
    }
    expect(tester.takeException(), isNull);
  }

  testWidgets('quantity buttons match the field and stay square',
      (tester) async {
    await pumpField(tester, scale: 1);
    expectSquareButtons(tester);
  });

  testWidgets('quantity buttons stay square when text is large',
      (tester) async {
    await pumpField(tester, scale: 2);
    expectSquareButtons(tester);
  });
}
