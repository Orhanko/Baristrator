import 'package:flutter/material.dart';

import '../models/inventory_item.dart';
import 'segmented_toggle.dart';

/// Visual identity for a stock location — a distinct icon + colour so the
/// active location reads at a glance and the same identity can be reused
/// elsewhere (cards, badges) later.
class LocationVisual {
  final String label;
  final IconData icon;
  final Color color;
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

  SegmentSpec<Location> spec(Location location) => SegmentSpec(
        value: location,
        label: label,
        icon: icon,
        color: color,
        onColor: onColor,
      );
}

/// Segmented control for switching the active stock location on the home
/// screen. Content-sized so it fits in the app-bar pill row.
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
    return SegmentedToggle<Location>(
      value: value,
      onChanged: onChanged,
      segments: [
        LocationVisual.bar.spec(Location.bar),
        LocationVisual.storage.spec(Location.storage),
      ],
    );
  }
}
