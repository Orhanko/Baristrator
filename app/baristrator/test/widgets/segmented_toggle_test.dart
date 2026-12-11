import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:baristrator/widgets/segmented_toggle.dart';

void main() {
  List<SegmentSpec<int>> segs() => const [
        SegmentSpec(
          value: 0,
          label: 'Artikli za prodaju',
          icon: Icons.shopping_cart_outlined,
          color: Colors.green,
          onColor: Colors.white,
        ),
        SegmentSpec(
          value: 1,
          label: 'Operativne zalihe',
          icon: Icons.inventory_2_outlined,
          color: Colors.blueGrey,
          onColor: Colors.white,
        ),
      ];

  // Root-cause guard: a paint transform (FittedBox/Transform) under a segment's
  // Semantics node dirties the semantics parent data every frame — that was the
  // `!semantics.parentDataDirty` crash on the home screen. Keep segments free of
  // transforms so it cannot come back.
  testWidgets('segments contain no paint transform under Semantics',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 320,
              height: 48,
              child: SegmentedToggle<int>(
                expand: true,
                value: 0,
                onChanged: (_) {},
                segments: segs(),
              ),
            ),
          ),
        ),
      ),
    );

    final inToggle = find.ancestor(
      of: find.byType(Row),
      matching: find.byType(SegmentedToggle<int>),
    );
    expect(inToggle, findsWidgets); // sanity: toggle built
    expect(
      find.descendant(
        of: find.byType(SegmentedToggle<int>),
        matching: find.byType(FittedBox),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byType(SegmentedToggle<int>),
        matching: find.byType(Transform),
      ),
      findsNothing,
    );
  });

  // Behavioural smoke test in the real home structure: a pinned SliverAppBar
  // toggle plus a fixed-height full-width toggle in the scroll body, with
  // semantics on. Exercises the compile path that previously asserted.
  testWidgets('toggles compile semantics in a pinned-appbar + scroll tree',
      (tester) async {
    final handle = tester.ensureSemantics();

    await tester.pumpWidget(MaterialApp(home: _Host(segments: segs())));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Operativne zalihe'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Skladište'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -200));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  List<SegmentSpec<int>> typeSegs() => const [
        SegmentSpec(
          value: 0,
          label: 'Za prodaju',
          icon: Icons.shopping_cart_outlined,
          color: Colors.green,
          onColor: Colors.white,
        ),
        SegmentSpec(
          value: 1,
          label: 'Materijal',
          icon: Icons.inventory_2_outlined,
          color: Colors.blueGrey,
          onColor: Colors.white,
        ),
      ];

  Widget typeToggle({required double width, double? height, double scale = 1}) {
    return MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(scale),
        ),
        child: child!,
      ),
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: width,
            height: height,
            child: SegmentedToggle<int>(
              expand: true,
              value: 0,
              onChanged: (_) {},
              segments: typeSegs(),
            ),
          ),
        ),
      ),
    );
  }

  bool labelClipped(WidgetTester tester, String label) {
    final paragraph = tester.renderObject<RenderParagraph>(find.text(label));
    return paragraph.didExceedMaxLines;
  }

  testWidgets('keeps sale and material labels on one row at normal text size',
      (tester) async {
    await tester.pumpWidget(typeToggle(width: 420));
    await tester.pumpAndSettle();

    final sale = tester.getRect(find.text('Za prodaju'));
    final material = tester.getRect(find.text('Materijal'));
    expect(sale.center.dy, closeTo(material.center.dy, 1));
    expect(labelClipped(tester, 'Za prodaju'), isFalse);
    expect(labelClipped(tester, 'Materijal'), isFalse);
    final applied = MediaQuery.textScalerOf(
      tester.element(find.text('Za prodaju')),
    ).scale(14) /
        14;
    expect(applied, closeTo(1, 0.01));
  });

  testWidgets('keeps sale and material on one row by capping a large text scale',
      (tester) async {
    await tester.pumpWidget(typeToggle(width: 320, scale: 2.5));
    await tester.pumpAndSettle();

    final sale = tester.getRect(find.text('Za prodaju'));
    final material = tester.getRect(find.text('Materijal'));
    expect(sale.center.dy, closeTo(material.center.dy, 1));
    expect(labelClipped(tester, 'Za prodaju'), isFalse);
    expect(labelClipped(tester, 'Materijal'), isFalse);
    final applied = MediaQuery.textScalerOf(
      tester.element(find.text('Za prodaju')),
    ).scale(14) /
        14;
    expect(applied, lessThan(2.5));
    expect(applied, greaterThan(0.5));
    expect(
      find.descendant(
        of: find.byType(SegmentedToggle<int>),
        matching: find.byType(Column),
      ),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('narrow full-width toggle ellipsizes without overflow',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 150,
              height: 48,
              child: SegmentedToggle<int>(
                expand: true,
                value: 0,
                onChanged: (_) {},
                segments: segs(),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}

class _Host extends StatefulWidget {
  final List<SegmentSpec<int>> segments;
  const _Host({required this.segments});

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  int _location = 0;
  int _type = 0;

  static const _locationSegs = [
    SegmentSpec(
      value: 0,
      label: 'Šank',
      icon: Icons.sports_bar,
      color: Color(0xFFF9A825),
      onColor: Colors.black87,
    ),
    SegmentSpec(
      value: 1,
      label: 'Skladište',
      icon: Icons.warehouse_outlined,
      color: Color(0xFF1E88E5),
      onColor: Colors.white,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            title: const Text('Bordeaux'),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(56),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: SegmentedToggle<int>(
                  value: _location,
                  onChanged: (v) => setState(() => _location = v),
                  segments: _locationSegs,
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: SegmentedToggle<int>(
                        expand: true,
                        value: _type,
                        onChanged: (v) => setState(() => _type = v),
                        segments: widget.segments,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const SizedBox(width: 48, height: 48),
                ],
              ),
            ),
          ),
          SliverList.builder(
            itemCount: 20,
            itemBuilder: (context, i) => ListTile(title: Text('Stavka $i')),
          ),
        ],
      ),
    );
  }
}
