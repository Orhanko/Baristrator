import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:baristrator/widgets/correction_sheet_colors.dart';

/// Smallest distance between two hues on the 360° wheel.
double _hueGap(Color a, Color b) {
  final diff = (HSLColor.fromColor(a).hue - HSLColor.fromColor(b).hue).abs();
  return math.min(diff, 360 - diff);
}

void main() {
  Future<CorrectionOptionPalette> paletteFor(
    WidgetTester tester,
    Brightness brightness,
  ) async {
    late CorrectionOptionPalette palette;
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(brightness: brightness),
      home: Builder(builder: (context) {
        palette = CorrectionOptionPalette.of(context);
        return const SizedBox();
      }),
    ));
    return palette;
  }

  for (final (name, brightness) in [
    ('dark', Brightness.dark),
    ('light', Brightness.light),
  ]) {
    group('$name theme', () {
      testWidgets('stock and sale match the incoming and sold actions',
          (tester) async {
        final palette = await paletteFor(tester, brightness);

        // Markers, not title ink: the same swatches as "Stigla je roba" and
        // "Prodano" on the action sheet.
        expect(palette.stock, Colors.green);
        expect(palette.sale, Colors.red);
      });

      testWidgets('no two rows share a hue', (tester) async {
        final palette = await paletteFor(tester, brightness);

        // The bug this replaced: amber.shade800 and orange were 2° apart.
        expect(_hueGap(palette.stock, palette.sale), greaterThan(60));
        expect(_hueGap(palette.sale, palette.startSnapshot), greaterThan(60));
        expect(_hueGap(palette.stock, palette.startSnapshot), greaterThan(60));
      });
    });
  }

  // One pump per test: re-pumping a second theme inside a single test reuses
  // the element and hands back the first palette.
  testWidgets('the snapshot row stays purple on dark', (tester) async {
    final palette = await paletteFor(tester, Brightness.dark);

    // Lightened for legibility, but the hue is the one that was there before.
    expect(HSLColor.fromColor(palette.startSnapshot).hue, closeTo(291, 10));
  });

  testWidgets('the snapshot row stays purple on light', (tester) async {
    final palette = await paletteFor(tester, Brightness.light);

    expect(HSLColor.fromColor(palette.startSnapshot).hue, closeTo(285, 10));
  });
}
