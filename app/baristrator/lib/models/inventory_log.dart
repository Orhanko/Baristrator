import 'package:equatable/equatable.dart';

import '../utils/inventory_unit.dart';
import 'inventory_item.dart';

enum LogAction {
  add,
  remove,
  move,
  shiftCash,
  correction,
}

class InventoryLog extends Equatable {
  final String id;
  final String venueId;
  final String itemName;
  final double quantity;
  final String unit;
  final LogAction action;
  final Location? fromLocation;
  final Location? toLocation;
  final String? employeeName;
  final String? notes;
  final DateTime createdAt;

  const InventoryLog({
    required this.id,
    required this.venueId,
    required this.itemName,
    required this.quantity,
    required this.unit,
    required this.action,
    this.fromLocation,
    this.toLocation,
    this.employeeName,
    this.notes,
    required this.createdAt,
  });

  factory InventoryLog.fromJson(Map<String, dynamic> json) {
    return InventoryLog(
      id: json['id'] as String,
      venueId: json['venue_id'] as String,
      itemName: json['item_name'] as String,
      quantity: (json['quantity'] as num).toDouble(),
      unit: json['unit'] as String,
      action: _parseAction(json['action'] as String),
      fromLocation: json['from_location'] != null
          ? _parseLocation(json['from_location'] as String)
          : null,
      toLocation: json['to_location'] != null
          ? _parseLocation(json['to_location'] as String)
          : null,
      employeeName: json['employee_name'] as String?,
      notes: json['notes'] as String?,
      // Server timestamptz is UTC; convert once so UI/filters match local wall clock.
      createdAt:
          DateTime.parse(json['created_at'] as String).toUtc().toLocal(),
    );
  }

  static LogAction _parseAction(String action) {
    switch (action.toLowerCase()) {
      case 'add':
        return LogAction.add;
      case 'remove':
        return LogAction.remove;
      case 'move':
        return LogAction.move;
      case 'shift_cash':
        return LogAction.shiftCash;
      case 'correction':
        return LogAction.correction;
      default:
        return LogAction.add;
    }
  }

  static Location _parseLocation(String loc) {
    switch (loc.toLowerCase()) {
      case 'bar':
        return Location.bar;
      case 'storage':
        return Location.storage;
      default:
        return Location.bar;
    }
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'venue_id': venueId,
      'item_name': itemName,
      'quantity': quantity,
      'unit': unit,
      'action': action == LogAction.add
          ? 'add'
          : action == LogAction.remove
              ? 'remove'
              : action == LogAction.move
                  ? 'move'
                  : action == LogAction.shiftCash
                      ? 'shift_cash'
                      : 'correction',
      'from_location': fromLocation == null
          ? null
          : fromLocation == Location.bar
              ? 'bar'
              : 'storage',
      'to_location': toLocation == null
          ? null
          : toLocation == Location.bar
              ? 'bar'
              : 'storage',
      'employee_name': employeeName,
      'notes': notes,
      'created_at': createdAt.toIso8601String(),
    };
  }

  String getLocationDescription() {
    if (action == LogAction.shiftCash) {
      return 'Smjena';
    }
    if (action == LogAction.move &&
        fromLocation != null &&
        toLocation != null) {
      final from = fromLocation == Location.bar ? 'Šank' : 'Skladište';
      final to = toLocation == Location.bar ? 'Šank' : 'Skladište';
      return '$from → $to';
    } else if (action == LogAction.add && toLocation != null) {
      final to = toLocation == Location.bar ? 'šank' : 'skladište';
      return 'Dodano u $to';
    } else if (action == LogAction.remove && fromLocation != null) {
      final from = fromLocation == Location.bar ? 'šank' : 'skladište';
      return 'Uklonjeno iz $from';
    } else if (action == LogAction.correction && fromLocation != null) {
      final from = fromLocation == Location.bar ? 'šanku' : 'skladištu';
      return 'Ispravka na $from';
    }
    return '';
  }

  String getQuantityDisplay() {
    final unitLabel = inventoryUnitDisplayLabel(unit);
    if (unit.toLowerCase() == 'kg' ||
        unit.toLowerCase() == 'l' ||
        unit.toLowerCase() == 'liters') {
      return '$quantity $unitLabel';
    } else {
      final intQuantity = quantity.toInt();
      if (intQuantity == quantity) {
        return '$intQuantity $unitLabel';
      }
      return '$quantity $unitLabel';
    }
  }

  @override
  List<Object?> get props => [
        id,
        venueId,
        itemName,
        quantity,
        unit,
        action,
        fromLocation,
        toLocation,
        employeeName,
        notes,
        createdAt,
      ];
}
