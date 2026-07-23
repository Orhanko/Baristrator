import 'package:equatable/equatable.dart';

class Shift extends Equatable {
  final String id;
  final String venueId;
  final DateTime startTime;
  final DateTime? endTime;
  final String status;
  final double startingMoney;
  final double? totalMoney;
  final double? cost;
  final double? expectedMoney;
  final String? openedByUserId;
  final String? openedByName;
  final String? closeShiftAllowedUserId;
  final String? closeShiftAllowedUserName;
  final String? notes;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Shift({
    required this.id,
    required this.venueId,
    required this.startTime,
    this.endTime,
    required this.status,
    required this.startingMoney,
    this.totalMoney,
    this.cost,
    this.expectedMoney,
    this.openedByUserId,
    this.openedByName,
    this.closeShiftAllowedUserId,
    this.closeShiftAllowedUserName,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isActive => status == 'in_progress';
  bool get isCompleted => status == 'completed';

  double get calculatedAmount =>
      startingMoney + (expectedMoney ?? 0) - (cost ?? 0);

  double? get difference {
    if (totalMoney == null) return null;
    return totalMoney! - calculatedAmount;
  }

  /// 'ok' | 'surplus' (calculated > actual) | 'shortage' (calculated < actual)
  String get resultStatus {
    final diff = difference;
    if (diff == null) return 'unknown';
    if (diff.abs() < 0.01) return 'ok';
    if (diff > 0) return 'surplus';
    return 'shortage';
  }

  factory Shift.fromJson(Map<String, dynamic> json) {
    return Shift(
      id: json['id'] as String,
      venueId: json['venue_id'] as String,
      startTime: DateTime.parse(json['start_time'] as String),
      endTime: json['end_time'] != null
          ? DateTime.parse(json['end_time'] as String)
          : null,
      status: json['status'] as String,
      startingMoney: (json['starting_money'] as num?)?.toDouble() ?? 0,
      totalMoney: json['total_money'] != null
          ? (json['total_money'] as num).toDouble()
          : null,
      cost: json['cost'] != null ? (json['cost'] as num).toDouble() : null,
      expectedMoney: json['expected_money'] != null
          ? (json['expected_money'] as num).toDouble()
          : null,
      openedByUserId: json['opened_by_user_id'] as String?,
      openedByName: json['opened_by_name'] as String?,
      closeShiftAllowedUserId: json['close_shift_allowed_user_id'] as String?,
      closeShiftAllowedUserName: json['close_shift_allowed_user_name'] as String?,
      notes: json['notes'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  @override
  List<Object?> get props => [
        id,
        venueId,
        startTime,
        endTime,
        status,
        startingMoney,
        totalMoney,
        cost,
        expectedMoney,
        openedByUserId,
        openedByName,
        closeShiftAllowedUserId,
        closeShiftAllowedUserName,
      ];
}
