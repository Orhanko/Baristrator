import 'package:flutter/material.dart';

/// Title in the branded header (venue name, Smjene, Zapisnici, and the same
/// slot on the other tabs).
///
/// System text may enlarge it by at most one logical pixel. The Šank/Skladište
/// pill stays near its design size because the app-bar row scales it back down
/// to fit; this cap keeps the header title from growing without that limit.
class BrandedAppBarTitle extends StatelessWidget {
  const BrandedAppBarTitle(
    this.text, {
    super.key,
    this.color = Colors.white,
    this.style,
  });

  final String text;
  final Color color;

  /// When set, replaces the default title style. The one-point cap still
  /// applies to this style's font size.
  final TextStyle? style;

  static const double maxExtraPoints = 1;

  /// [system] applied to [fontSize], never more than [fontSize] + 1.
  static TextScaler scalerFor(TextScaler system, double fontSize) {
    final scaled = system.scale(fontSize);
    final cap = fontSize + maxExtraPoints;
    if (scaled <= cap) return system;
    return TextScaler.linear(cap / fontSize);
  }

  @override
  Widget build(BuildContext context) {
    final resolved = style ??
        Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
              color: color,
            );
    final fontSize = resolved?.fontSize ?? 22;
    final scaler = scalerFor(MediaQuery.textScalerOf(context), fontSize);
    return Text(
      text,
      textAlign: TextAlign.center,
      textScaler: scaler,
      style: resolved,
    );
  }
}
