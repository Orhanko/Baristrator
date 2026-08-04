import 'package:flutter/material.dart';

const double kAppBarFilterPillRadius = 12;

/// Row of filter pills for [SliverAppBar.bottom].
///
/// Each pill sizes to its label (no equal-width stretch). If the row is wider
/// than the screen, it scales down uniformly via [FittedBox].
class AppBarFilterPillsRow extends StatelessWidget {
  const AppBarFilterPillsRow({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Align(
        alignment: Alignment.center,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) const SizedBox(width: 12),
                children[i],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Rounded pill used under the title in branded [SliverAppBar]s.
///
/// Pill width follows label content; ellipsizes only if width is constrained.
class AppBarFilterPill extends StatelessWidget {
  final String label;
  final IconData leadingIcon;
  final VoidCallback? onTap;
  final Color? leadingIconColor;
  final Color? chevronColor;
  final Color? labelColor;
  final bool showChevron;
  final bool isActive;

  /// When true, draws a subtle border even when [isActive] is false (Total tab).
  final bool showInactiveBorder;
  final double elevation;
  final double horizontalPadding;
  final double borderRadius;

  const AppBarFilterPill({
    super.key,
    required this.label,
    required this.leadingIcon,
    this.onTap,
    this.leadingIconColor,
    this.chevronColor,
    this.labelColor,
    this.showChevron = true,
    this.isActive = false,
    this.showInactiveBorder = false,
    this.elevation = 2,
    this.horizontalPadding = 12,
    this.borderRadius = kAppBarFilterPillRadius,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final BorderSide? side;
    if (isActive) {
      side = BorderSide(
        color: isDark ? Colors.amber.shade400 : Colors.red.shade600,
        width: isDark ? 2.5 : 2.25,
      );
    } else if (showInactiveBorder) {
      side = BorderSide(
        color: theme.dividerColor.withValues(alpha: 0.2),
        width: 1.5,
      );
    } else {
      side = null;
    }

    final resolvedIconColor = leadingIconColor ??
        (isActive
            ? (isDark ? Colors.amber.shade300 : Colors.red.shade700)
            : theme.iconTheme.color);
    final resolvedChevronColor = chevronColor ??
        resolvedIconColor?.withValues(
          alpha: isActive ? 1 : 0.7,
        );
    final resolvedLabelColor = labelColor ??
        (isActive && isDark ? Colors.amber.shade50 : null);

    final textStyle = TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w500,
      color: resolvedLabelColor ?? theme.textTheme.bodyMedium?.color,
    );

    return Material(
      color: theme.cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(borderRadius),
        side: side ?? BorderSide.none,
      ),
      elevation: elevation,
      shadowColor: Colors.black26,
      child: InkWell(
        borderRadius: BorderRadius.circular(borderRadius),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: horizontalPadding,
            vertical: 10,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(leadingIcon, color: resolvedIconColor, size: 20),
              const SizedBox(width: 8),
              Text(
                label,
                maxLines: 1,
                style: textStyle,
              ),
              if (showChevron) ...[
                const SizedBox(width: 4),
                Icon(
                  Icons.keyboard_arrow_down,
                  size: 20,
                  color: resolvedChevronColor,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Positions a [showMenu] popup below [anchorKey]'s render box.
Future<T?> showMenuBelowPill<T>({
  required BuildContext context,
  required GlobalKey anchorKey,
  required List<PopupMenuEntry<T>> items,
}) async {
  final box = anchorKey.currentContext?.findRenderObject() as RenderBox?;
  if (box == null) return null;
  final offset = box.localToGlobal(Offset.zero);
  final size = box.size;
  final position = RelativeRect.fromLTRB(
    offset.dx,
    offset.dy + size.height + 4,
    offset.dx + size.width,
    offset.dy + size.height + 4,
  );
  return showMenu<T>(
    context: context,
    position: position,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(
        color: Theme.of(context).dividerColor.withValues(alpha: 0.3),
        width: 1,
      ),
    ),
    color: Theme.of(context).scaffoldBackgroundColor,
    elevation: 8,
    items: items,
  );
}
