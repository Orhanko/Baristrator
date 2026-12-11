import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:baristrator/widgets/branded_app_bar_title.dart';

void main() {
  test('grows a header title by at most one point', () {
    final capped = BrandedAppBarTitle.scalerFor(
      const TextScaler.linear(3),
      22,
    );
    expect(capped.scale(22), closeTo(23, 0.001));
  });

  test('keeps a system scale that is already within one point', () {
    final system = const TextScaler.linear(1.02);
    final capped = BrandedAppBarTitle.scalerFor(system, 22);
    expect(capped.scale(22), closeTo(22.44, 0.001));
  });

  testWidgets('applies the one-point cap on the painted title', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(3),
          ),
          child: child!,
        ),
        home: const Scaffold(
          body: BrandedAppBarTitle('Caffe bar Bordeaux'),
        ),
      ),
    );

    final text = tester.widget<Text>(find.text('Caffe bar Bordeaux'));
    final fontSize = text.style!.fontSize!;
    expect(text.textScaler!.scale(fontSize), closeTo(fontSize + 1, 0.001));
  });

  testWidgets('caps a smaller header line by one point too', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(3),
          ),
          child: child!,
        ),
        home: const Scaffold(
          body: BrandedAppBarTitle(
            'Osvježeno: prije 5 min',
            style: TextStyle(fontSize: 10, color: Colors.white70),
          ),
        ),
      ),
    );

    final text = tester.widget<Text>(find.text('Osvježeno: prije 5 min'));
    expect(text.style!.fontSize, 10);
    expect(text.textScaler!.scale(10), closeTo(11, 0.001));
  });
}
