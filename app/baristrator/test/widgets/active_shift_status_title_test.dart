import 'package:baristrator/widgets/shift_detail_rows.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const label = 'Smjena aktivna';
  const fontSize = 18.0;

  Future<void> pumpTitle(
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
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width,
              child: const ActiveShiftStatusTitle(),
            ),
          ),
        ),
      ),
    );
  }

  double intrinsicWidth(TextStyle style, TextScaler scaler) {
    final painter = TextPainter(
      text: TextSpan(text: label, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  testWidgets('keeps the status title on one line at the largest size that fits',
      (tester) async {
    const width = 160.0;
    const scale = 3.0;
    await pumpTitle(tester, width: width, scale: scale);

    expect(tester.takeException(), isNull);
    expect(find.text(label), findsOneWidget);

    final paragraph = tester.renderObject<RenderParagraph>(find.text(label));
    expect(paragraph.didExceedMaxLines, isFalse);
    final boxes = paragraph.getBoxesForSelection(
      const TextSelection(baseOffset: 0, extentOffset: label.length),
    );
    expect(boxes.map((box) => box.top.round()).toSet(), hasLength(1));

    final text = tester.widget<Text>(find.text(label));
    expect(text.maxLines, 1);
    expect(text.softWrap, isFalse);
    expect(text.overflow, isNot(TextOverflow.ellipsis));

    final applied = text.textScaler!;
    final style = (paragraph.text as TextSpan).style!;
    const budget = width - 12 - 8;
    expect(intrinsicWidth(style, applied), lessThanOrEqualTo(budget));
    expect(
      intrinsicWidth(style, TextScaler.linear(scale)),
      greaterThan(budget),
    );
    expect(
      intrinsicWidth(
        style,
        TextScaler.linear(applied.scale(fontSize) / fontSize + 0.08),
      ),
      greaterThan(budget),
    );
  });

  testWidgets('lets the status title grow while it still fits the row',
      (tester) async {
    await pumpTitle(tester, width: 400, scale: 1.2);

    expect(tester.takeException(), isNull);
    final text = tester.widget<Text>(find.text(label));
    expect(text.textScaler!.scale(fontSize), closeTo(fontSize * 1.2, 0.01));
    final paragraph = tester.renderObject<RenderParagraph>(find.text(label));
    expect(paragraph.didExceedMaxLines, isFalse);
  });
}
