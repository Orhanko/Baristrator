import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:baristrator/widgets/square_stretch.dart';

void main() {
  testWidgets('matches a taller sibling and stays square', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: IntrinsicHeight(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SquareStretch(
                    child: ColoredBox(
                      key: Key('button'),
                      color: Colors.red,
                      child: SizedBox.expand(),
                    ),
                  ),
                  SizedBox(width: 8),
                  ColoredBox(
                    key: Key('number'),
                    color: Colors.grey,
                    child: SizedBox(width: 44, height: 56, child: Text('0')),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    final button = tester.getSize(find.byKey(const Key('button')));
    final number = tester.getSize(find.byKey(const Key('number')));
    expect(button.height, closeTo(number.height, 0.1));
    expect(button.width, closeTo(button.height, 0.1));
  });

  testWidgets(
      'trailing square grows to the text height and keeps the text readable',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 180,
              child: TrailingMatchSquare(
                gap: 8,
                minSide: 36,
                minBodyWidth: 80,
                body: const SizedBox(
                  key: Key('body'),
                  width: 80,
                  height: 72,
                  child: Text('Kafa'),
                ),
                square: const ColoredBox(
                  key: Key('square'),
                  color: Colors.red,
                  child: SizedBox.expand(),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final square = tester.getSize(find.byKey(const Key('square')));
    final body = tester.getSize(find.byKey(const Key('body')));
    expect(square.height, closeTo(body.height, 1));
    expect(square.width, closeTo(square.height, 0.5));
    expect(
      tester.getTopLeft(find.byKey(const Key('square'))).dx,
      greaterThan(tester.getTopLeft(find.byKey(const Key('body'))).dx),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('trailing square stops at a fraction of the row width',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 200,
              child: TrailingMatchSquare(
                gap: 8,
                minSide: 36,
                maxSideFraction: 0.25,
                body: const SizedBox(
                  key: Key('body'),
                  height: 160,
                  width: 40,
                ),
                square: const ColoredBox(
                  key: Key('square'),
                  color: Colors.red,
                  child: SizedBox.expand(),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final square = tester.getSize(find.byKey(const Key('square')));
    final row = tester.getSize(find.byType(TrailingMatchSquare));
    expect(square.width, closeTo(row.width / 4, 0.5));
    expect(square.height, closeTo(square.width, 0.5));
    expect(square.height, lessThan(160));
    expect(tester.takeException(), isNull);
  });
}
