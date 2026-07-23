import 'package:flutter/material.dart';

/// Square action button used on the right side of the dark/branded
/// [SliverAppBar]s across the app.
///
/// Mirrors the visual language of [ProfileAvatarButton] on the leading side
/// (32×32, white border, translucent white fill) but as a slightly rounded
/// square instead of a circle. Optionally renders a small accent dot in the
/// top-right corner when [isActive] is true to signal that a filter, sort or
/// similar option is currently applied.
class AppBarSquareAction extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final bool isActive;
  final Color? activeIndicatorColor;
  final EdgeInsetsGeometry padding;
  final double size;
  final double iconSize;
  final double borderRadius;
  final double borderWidth;

  const AppBarSquareAction({
    super.key,
    required this.icon,
    this.onPressed,
    this.tooltip,
    this.isActive = false,
    this.activeIndicatorColor,
    this.padding = const EdgeInsets.only(right: 12),
    this.size = 34,
    this.iconSize = 22,
    this.borderRadius = 8,
    this.borderWidth = 1.5,
  });

  @override
  Widget build(BuildContext context) {
    final indicatorColor = activeIndicatorColor ?? Colors.brown[300]!;
    final button = Padding(
      padding: padding,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(borderRadius),
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(borderRadius),
              color: Colors.white.withValues(alpha: 0.2),
              border: Border.all(
                color: Colors.white,
                width: borderWidth,
              ),
            ),
            alignment: Alignment.center,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                Icon(
                  icon,
                  color: Colors.white,
                  size: iconSize,
                ),
                if (isActive)
                  Positioned(
                    right: -6,
                    top: -6,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: indicatorColor,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );

    if (tooltip == null) return button;
    return Tooltip(message: tooltip!, child: button);
  }
}
