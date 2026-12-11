import 'package:flutter/material.dart';

import 'app_bar_filter_pill.dart' show kAppBarFilterPillRadius;

/// One segment of a [SegmentedToggle]: a value plus its visual identity.
class SegmentSpec<T> {
  final T value;
  final String label;
  final IconData icon;

  /// Background of this segment when it is the active one.
  final Color color;

  /// Foreground (icon + text) drawn on [color] when active.
  final Color onColor;

  const SegmentSpec({
    required this.value,
    required this.label,
    required this.icon,
    required this.color,
    required this.onColor,
  });
}

/// A rounded segmented control that shows every option and highlights the
/// active one with its own colour identity — so the current selection (and the
/// alternatives) read at a glance, unlike a dropdown.
///
/// [expand] false: each segment sizes to its label (for an app-bar pill row).
/// [expand] true: segments always share one row. The text scale inside the
/// control never grows past the largest size that still shows every label in
/// full, so a large system font cannot crop the words.
class SegmentedToggle<T> extends StatelessWidget {
  final List<SegmentSpec<T>> segments;
  final T value;
  final ValueChanged<T> onChanged;
  final bool expand;

  const SegmentedToggle({
    super.key,
    required this.segments,
    required this.value,
    required this.onChanged,
    this.expand = false,
  });

  static const double _outerPadding = 4;
  static const double _segmentGap = 4;
  static const double _labelFontSize = 14;
  static const double _iconSize = 18;
  static const double _iconGap = 6;
  static const double _segmentHorizontalPadding = 14;

  @override
  Widget build(BuildContext context) {
    if (!expand) return _chrome(context, _segmentRow(context));
    return LayoutBuilder(
      builder: (context, constraints) {
        final scaler = MediaQuery.textScalerOf(context);
        final current = scaler.scale(_labelFontSize) / _labelFontSize;
        final cap = _maxScaleForRow(context, constraints.maxWidth);
        if (current <= cap) {
          return _chrome(context, _segmentRow(context));
        }
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(cap),
          ),
          child: Builder(
            builder: (context) => _chrome(context, _segmentRow(context)),
          ),
        );
      },
    );
  }

  Widget _chrome(BuildContext context, Widget body) {
    final theme = Theme.of(context);
    return Material(
      color: theme.cardColor,
      elevation: 2,
      shadowColor: Colors.black26,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(kAppBarFilterPillRadius),
        side: BorderSide(
          color: theme.dividerColor.withValues(alpha: 0.2),
          width: 1.5,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(_outerPadding),
        child: body,
      ),
    );
  }

  Widget _segmentRow(BuildContext context) {
    final children = <Widget>[];
    for (var i = 0; i < segments.length; i++) {
      if (i > 0) children.add(const SizedBox(width: _segmentGap));
      final seg = _segment(context, segments[i]);
      children.add(expand ? Expanded(child: seg) : seg);
    }
    return Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      children: children,
    );
  }

  double _textBudget(double segmentWidth) =>
      segmentWidth -
      _segmentHorizontalPadding * 2 -
      _iconSize -
      _iconGap;

  /// Largest linear scale at which every label still fits on the shared row.
  double _maxScaleForRow(BuildContext context, double maxWidth) {
    final rowWidth = maxWidth - _outerPadding * 2;
    final segmentWidth =
        (rowWidth - _segmentGap * (segments.length - 1)) / segments.length;
    final budget = _textBudget(segmentWidth);
    bool fits(double scale) =>
        !_labelsExceed(context, budget, TextScaler.linear(scale));
    const maxScale = 4.0;
    const minScale = 0.5;
    if (fits(maxScale)) return maxScale;
    if (!fits(minScale)) return minScale;
    var lo = minScale;
    var hi = maxScale;
    for (var i = 0; i < 16; i++) {
      final mid = (lo + hi) / 2;
      if (fits(mid)) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    return lo;
  }

  bool _labelsExceed(BuildContext context, double budget, TextScaler scaler) {
    if (!budget.isFinite) return false;
    if (budget <= 0) return true;
    final style = DefaultTextStyle.of(context).style.copyWith(
          fontSize: _labelFontSize,
          fontWeight: FontWeight.w700,
        );
    for (final seg in segments) {
      final painter = TextPainter(
        text: TextSpan(text: seg.label, style: style),
        maxLines: 1,
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      final exceeds = painter.width > budget - 1;
      painter.dispose();
      if (exceeds) return true;
    }
    return false;
  }

  Widget _segment(BuildContext context, SegmentSpec<T> seg) {
    final theme = Theme.of(context);
    final selected = value == seg.value;

    final Color foreground = selected
        ? seg.onColor
        : (theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.6) ??
            Colors.grey);

    // No FittedBox here: a scaling transform under a Semantics node dirties the
    // semantics parent data every frame (assertion !semantics.parentDataDirty).
    // Full-width segments ellipsize instead; content-sized ones stay natural.
    final label = Text(
      seg.label,
      maxLines: 1,
      softWrap: false,
      overflow: expand ? TextOverflow.ellipsis : TextOverflow.clip,
      style: TextStyle(
        fontSize: 14,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        color: foreground,
      ),
    );

    return Semantics(
      selected: selected,
      button: true,
      label: seg.label,
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: selected ? null : () => onChanged(seg.value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          // No `alignment`: it makes the box report infinite intrinsic height,
          // which conflicts with a stretch parent. A tight width from Expanded
          // already fills the segment; the Row centres the content instead.
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? seg.color : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: seg.color.withValues(alpha: 0.4),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(seg.icon, size: 18, color: foreground),
              const SizedBox(width: 6),
              expand ? Flexible(child: label) : label,
            ],
          ),
        ),
      ),
    );
  }
}
