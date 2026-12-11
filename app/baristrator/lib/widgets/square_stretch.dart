import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// A square whose side is the height given by a stretch parent.
///
/// Reports no intrinsic height, so in an [IntrinsicHeight] row the sibling
/// (the quantity box) sets the height and this widget matches it on both axes.
class SquareStretch extends SingleChildRenderObjectWidget {
  const SquareStretch({super.key, required Widget super.child});

  @override
  RenderSquareStretch createRenderObject(BuildContext context) =>
      RenderSquareStretch();
}

class RenderSquareStretch extends RenderProxyBox {
  @override
  double computeMinIntrinsicHeight(double width) => 0;

  @override
  double computeMaxIntrinsicHeight(double width) => 0;

  @override
  double computeMinIntrinsicWidth(double height) =>
      height.isFinite ? height : 0;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      height.isFinite ? height : 0;

  @override
  Size computeDryLayout(BoxConstraints constraints) => _sizeFor(constraints);

  Size _sizeFor(BoxConstraints constraints) {
    final side = constraints.maxHeight.isFinite
        ? constraints.maxHeight
        : (constraints.minHeight.isFinite ? constraints.minHeight : 0.0);
    return constraints.constrain(Size(side, side));
  }

  @override
  void performLayout() {
    size = _sizeFor(constraints);
    child?.layout(BoxConstraints.tight(size));
  }
}

/// A row whose trailing child is a square.
///
/// By default the square grows with [body]. Set [preferredSide] to keep a
/// chosen size instead, still limited by [maxSideFraction] of the row width.
/// [body] keeps the width that remains after the square and [gap].
class TrailingMatchSquare extends MultiChildRenderObjectWidget {
  TrailingMatchSquare({
    super.key,
    required Widget body,
    required Widget square,
    this.gap = 0,
    this.minSide = 0,
    this.minBodyWidth = 0,
    this.maxSideFraction = 1,
    this.preferredSide,
  }) : super(children: [body, square]);

  final double gap;
  final double minSide;

  /// Width kept for [body] so a tall square cannot squeeze the text away.
  final double minBodyWidth;

  /// Largest square side as a fraction of the row width. `0.25` is one quarter.
  final double maxSideFraction;

  /// Square side to use instead of matching [body]. Still clamped to the caps.
  final double? preferredSide;

  @override
  RenderTrailingMatchSquare createRenderObject(BuildContext context) {
    return RenderTrailingMatchSquare(
      gap: gap,
      minSide: minSide,
      minBodyWidth: minBodyWidth,
      maxSideFraction: maxSideFraction,
      preferredSide: preferredSide,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    RenderTrailingMatchSquare renderObject,
  ) {
    renderObject
      ..gap = gap
      ..minSide = minSide
      ..minBodyWidth = minBodyWidth
      ..maxSideFraction = maxSideFraction
      ..preferredSide = preferredSide;
  }
}

class TrailingMatchSquareParentData extends ContainerBoxParentData<RenderBox> {}

class RenderTrailingMatchSquare extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, TrailingMatchSquareParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox,
            TrailingMatchSquareParentData> {
  RenderTrailingMatchSquare({
    required double gap,
    required double minSide,
    required double minBodyWidth,
    required double maxSideFraction,
    required double? preferredSide,
  })  : _gap = gap,
        _minSide = minSide,
        _minBodyWidth = minBodyWidth,
        _maxSideFraction = maxSideFraction,
        _preferredSide = preferredSide;

  double _gap;
  double _minSide;
  double _minBodyWidth;
  double _maxSideFraction;
  double? _preferredSide;

  set gap(double value) {
    if (_gap == value) return;
    _gap = value;
    markNeedsLayout();
  }

  set minSide(double value) {
    if (_minSide == value) return;
    _minSide = value;
    markNeedsLayout();
  }

  set minBodyWidth(double value) {
    if (_minBodyWidth == value) return;
    _minBodyWidth = value;
    markNeedsLayout();
  }

  set maxSideFraction(double value) {
    if (_maxSideFraction == value) return;
    _maxSideFraction = value;
    markNeedsLayout();
  }

  set preferredSide(double? value) {
    if (_preferredSide == value) return;
    _preferredSide = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! TrailingMatchSquareParentData) {
      child.parentData = TrailingMatchSquareParentData();
    }
  }

  @override
  void performLayout() {
    final body = firstChild!;
    final square = childAfter(body)!;
    final maxWidth = constraints.maxWidth;
    final gap = maxWidth.isFinite ? _gap : 0.0;
    final available =
        maxWidth.isFinite ? math.max(0.0, maxWidth - gap) : double.infinity;
    final bodyFloor =
        available.isFinite ? math.min(_minBodyWidth, available) : 0.0;
    final roomCap =
        available.isFinite ? available - bodyFloor : double.infinity;
    final fractionCap = maxWidth.isFinite
        ? math.max(0.0, maxWidth * _maxSideFraction)
        : double.infinity;
    final maxSide = math.min(roomCap, fractionCap);

    var side = math.min(_minSide, maxSide);
    var bodySize = Size.zero;

    for (var i = 0; i < 8; i++) {
      final bodyMaxWidth = maxWidth.isFinite
          ? math.max(0.0, maxWidth - gap - side)
          : double.infinity;
      body.layout(
        BoxConstraints(maxWidth: bodyMaxWidth),
        parentUsesSize: true,
      );
      bodySize = body.size;
      final target = _preferredSide ?? bodySize.height;
      final nextSide = math.min(maxSide, math.max(_minSide, target));
      final settled = (nextSide - side).abs() < 0.5;
      side = nextSide;
      if (settled) break;
    }

    square.layout(BoxConstraints.tight(Size(side, side)));

    final height = math.max(side, bodySize.height);
    final width = maxWidth.isFinite ? maxWidth : bodySize.width + _gap + side;
    size = constraints.constrain(Size(width, height));

    (body.parentData! as TrailingMatchSquareParentData).offset = Offset(
      0,
      (height - bodySize.height) / 2,
    );
    (square.parentData! as TrailingMatchSquareParentData).offset = Offset(
      size.width - side,
      (height - side) / 2,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    defaultPaint(context, offset);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    return defaultHitTestChildren(result, position: position);
  }
}
