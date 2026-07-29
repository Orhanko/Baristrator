import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:baristrator/widgets/correction_sheet_colors.dart';

/// WCAG relative luminance.
double _luminance(Color c) {
  double channel(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(c.r) +
      0.7152 * channel(c.g) +
      0.0722 * channel(c.b);
}

double _contrast(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  final hi = math.max(la, lb);
  final lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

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

  // The chooser tints each row's card at 10% over the sheet, so the row text
  // sits on something very close to the sheet background itself.
  const darkSheet = Color(0xFF121212);
  const lightSheet = Color(0xFFFFFFFF);

  for (final (name, brightness, background) in [
    ('dark', Brightness.dark, darkSheet),
    ('light', Brightness.light, lightSheet),
  ]) {
    group('$name theme', () {
      testWidgets('every row clears WCAG AA against the sheet',
          (tester) async {
        final palette = await paletteFor(tester, brightness);

        for (final (label, color) in [
          ('stock', palette.stock),
          ('sale', palette.sale),
          ('startSnapshot', palette.startSnapshot),
        ]) {
          expect(
            _contrast(color, background),
            greaterThanOrEqualTo(4.5),
            reason: '$label is not readable on the $name sheet',
          );
        }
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
