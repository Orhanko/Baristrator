class StockWarningThreshold {
  final String id;
  final String venueId;
  final String unit;
  final double lowStockMin;
  final double lowStockMax;

  const StockWarningThreshold({
    required this.id,
    required this.venueId,
    required this.unit,
    required this.lowStockMin,
    required this.lowStockMax,
  });

  /// Quantity at or below [lowStockMin] is critical (red).
  /// Quantity between [lowStockMin] and [lowStockMax] is low stock (orange).
  /// Quantity above [lowStockMax] is normal.
  bool isCritical(double totalQuantity) => totalQuantity <= lowStockMin;
  bool isLowStock(double totalQuantity) =>
      totalQuantity > lowStockMin && totalQuantity <= lowStockMax;

  factory StockWarningThreshold.fromJson(Map<String, dynamic> json) {
    return StockWarningThreshold(
      id: json['id'] as String,
      venueId: json['venue_id'] as String,
      unit: json['unit'] as String,
      lowStockMin: (json['low_stock_min'] as num).toDouble(),
      lowStockMax: (json['low_stock_max'] as num).toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'venue_id': venueId,
      'unit': unit,
      'low_stock_min': lowStockMin,
      'low_stock_max': lowStockMax,
    };
  }
}
