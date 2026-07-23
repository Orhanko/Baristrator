/// Whether two shift sale prices are the same for aggregation / matching.
bool shiftSalePriceClose(double a, double b) => (a - b).abs() < 1e-6;

/// True when [r] is the same logical sale line as the given identifiers.
bool shiftSaleRowMatches(
  Map<String, dynamic> r, {
  required String inventoryItemId,
  required String itemName,
  required double price,
  required String unit,
}) {
  final rid = r['inventory_item_id'] as String?;
  final rname = r['item_name'] as String?;
  final rprice = (r['price'] as num).toDouble();
  final runit = r['unit'] as String? ?? 'unit';
  return rid == inventoryItemId &&
      rname == itemName &&
      shiftSalePriceClose(rprice, price) &&
      runit == unit;
}
