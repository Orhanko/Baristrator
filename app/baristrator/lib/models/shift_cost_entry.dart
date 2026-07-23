class ShiftCostEntry {
  final String id;
  final String shiftId;
  final String venueId;

  /// 'withdrawal' – manager took cash from the register during the shift.
  /// 'consumption' – drinks/items consumed but not paid.
  final String type;

  final double amount;
  final String? description;
  final DateTime createdAt;

  const ShiftCostEntry({
    required this.id,
    required this.shiftId,
    required this.venueId,
    required this.type,
    required this.amount,
    this.description,
    required this.createdAt,
  });

  bool get isWithdrawal => type == 'withdrawal';
  bool get isConsumption => type == 'consumption';

  factory ShiftCostEntry.fromJson(Map<String, dynamic> json) {
    return ShiftCostEntry(
      id: json['id'] as String,
      shiftId: json['shift_id'] as String,
      venueId: json['venue_id'] as String,
      type: json['type'] as String,
      amount: (json['amount'] as num).toDouble(),
      description: json['description'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'shift_id': shiftId,
        'venue_id': venueId,
        'type': type,
        'amount': amount,
        'description': description,
        'created_at': createdAt.toIso8601String(),
      };
}
