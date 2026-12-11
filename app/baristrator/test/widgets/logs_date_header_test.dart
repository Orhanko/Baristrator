import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:baristrator/widgets/logs_date_header.dart';

void main() {
  test('names each weekday in Bosnian', () {
    String name(int year, int month, int day) =>
        bosnianWeekdayName(DateTime(year, month, day));

    // 2026-09-28 is a Monday.
    expect(name(2026, 9, 28), 'Ponedjeljak');
    expect(name(2026, 9, 29), 'Utorak');
    expect(name(2026, 9, 30), 'Srijeda');
    expect(name(2026, 10, 1), 'Četvrtak');
    expect(name(2026, 10, 2), 'Petak');
    expect(name(2026, 10, 3), 'Subota');
    expect(name(2026, 10, 4), 'Nedjelja');
  });

  test('names each month in Bosnian', () {
    String name(int month) => bosnianMonthName(DateTime(2026, month, 1));

    expect(name(1), 'Januar');
    expect(name(2), 'Februar');
    expect(name(3), 'Mart');
    expect(name(4), 'April');
    expect(name(5), 'Maj');
    expect(name(6), 'Juni');
    expect(name(7), 'Juli');
    expect(name(8), 'August');
    expect(name(9), 'Septembar');
    expect(name(10), 'Oktobar');
    expect(name(11), 'Novembar');
    expect(name(12), 'Decembar');
  });

  int lineCount(WidgetTester tester) {
    const label = 'SRIJEDA, 30. SEPTEMBAR';
    final paragraph = tester.renderObject<RenderParagraph>(find.text(label));
    final boxes = paragraph.getBoxesForSelection(
      const TextSelection(baseOffset: 0, extentOffset: label.length),
    );
    final tops = <int>{};
    for (final box in boxes) {
      tops.add(box.top.round());
    }
    return tops.length;
  }

  Future<void> pumpHeader(
    WidgetTester tester, {
    required double width,
    required double scale,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scale),
          ),
          child: child!,
        ),
        home: Scaffold(
          body: SizedBox(
            width: width,
            child: LogsDateHeader(date: DateTime(2026, 9, 30)),
          ),
        ),
      ),
    );
  }

  testWidgets('keeps the date on one line when it fits', (tester) async {
    await pumpHeader(tester, width: 400, scale: 1);
    await tester.pumpAndSettle();

    expect(lineCount(tester), 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('wraps the date onto a second line when space is missing',
      (tester) async {
    await pumpHeader(tester, width: 220, scale: 3);
    await tester.pumpAndSettle();

    expect(lineCount(tester), greaterThan(1));
    expect(tester.takeException(), isNull);
  });
}
