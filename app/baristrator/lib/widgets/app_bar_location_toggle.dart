import 'package:flutter/material.dart';

import '../models/inventory_item.dart';
import 'app_bar_filter_pill.dart' show kAppBarFilterPillRadius;

/// Visual identity for a stock location — a distinct icon + colour so the
/// active location reads at a glance and the same identity can be reused
/// elsewhere (cards, badges) later.
class LocationVisual {
  final String label;
  final IconData icon;

  /// Background of the active segment.
  final Color color;

  /// Foreground (icon + text) drawn on top of [color] when active.
  final Color onColor;

  const LocationVisual({
    required this.label,
    required this.icon,
    required this.color,
    required this.onColor,
  });

  static const bar = LocationVisual(
    label: 'Šank',
    icon: Icons.sports_bar,
    color: Color(0xFFF9A825), // amber 800
    onColor: Colors.black87,
  );

  static const storage = LocationVisual(
    label: 'Skladište',
    icon: Icons.warehouse_outlined,
    color: Color(0xFF1E88E5), // blue 600
    onColor: Colors.white,
  );

  static LocationVisual of(Location location) =>
      location == Location.bar ? bar : storage;
}

/// Segmented control for switching the active stock location on the home
/// screen. Unlike a dropdown, it shows both options and highlights the active
/// one with its colour identity, so "am I looking at bar or storage?" is
/// always obvious.
class AppBarLocationToggle extends StatelessWidget {
  final Location value;
  final ValueChanged<Location> onChanged;

  const AppBarLocationToggle({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.cardColor,
      elevation: 2,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(kAppBarFilterPillRadius),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _segment(context, Location.bar),
            const SizedBox(width: 4),
            _segment(context, Location.storage),
          ],
        ),
      ),
    );
  }

  Widget _segment(BuildContext context, Location location) {
    final theme = Theme.of(context);
    final visual = LocationVisual.of(location);
    final selected = value == location;

    final Color foreground = selected
        ? visual.onColor
        : (theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.6) ??
            Colors.grey);

    return Semantics(
      selected: selected,
      button: true,
      label: visual.label,
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: selected ? null : () => onChanged(location),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? visual.color : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: visual.color.withValues(alpha: 0.4),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(visual.icon, size: 18, color: foreground),
              const SizedBox(width: 6),
              Text(
                visual.label,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: foreground,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
