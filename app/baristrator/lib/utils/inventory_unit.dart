/// Allowed inventory unit codes for new items (stored in DB as English codes).
const inventoryUnitsAllowed = [
  'pcs',
  'kg',
  'L',
  'bottles',
  'boxes',
  'units',
];

/// User-facing label for an inventory unit code.
String inventoryUnitDisplayLabel(String unit) {
  switch (unit) {
    case 'pcs':
      return 'kom';
    case 'bottles':
      return 'Boce';
    case 'boxes':
      return 'Kutije';
    case 'units':
      return 'Jedinice';
    case 'kg':
    case 'L':
      return unit;
    default:
      return unit;
  }
}
