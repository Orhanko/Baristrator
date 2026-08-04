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
/// [expand] true: segments share the parent width equally (for a full-width
/// row); long labels scale down to fit rather than ellipsize.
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final children = <Widget>[];
    for (var i = 0; i < segments.length; i++) {
      if (i > 0) children.add(const SizedBox(width: 4));
      final seg = _segment(context, segments[i]);
      children.add(expand ? Expanded(child: seg) : seg);
    }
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
        padding: const EdgeInsets.all(4),
        child: Row(
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          children: children,
        ),
      ),
    );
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
