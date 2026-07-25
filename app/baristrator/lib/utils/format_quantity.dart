/// Formats an inventory quantity for display: whole numbers render bare
/// (12, not 12.00), fractional values to at most 2 decimals.
///
/// Every screen that shows a quantity must use this, so the same stored value
/// never renders differently in two places.
///
/// Not for prices — those keep a fixed 2 decimals (`3.50 KM`, never `3.5 KM`).
String formatQuantity(double value) {
  assert(value.isFinite, 'formatQuantity got a non-finite quantity: $value');
  final fixed = value.toStringAsFixed(2);
  // Drop trailing zeros, then a bare decimal point: 12.00 -> 12, 0.70 -> 0.7.
  return fixed.replaceFirst(RegExp(r'\.?0+$'), '');
}
