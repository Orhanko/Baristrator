import 'package:equatable/equatable.dart';

class ServingOption extends Equatable {
  final String id;
  final String inventoryItemId;
  final String label;
  final double servingSize;
  final double price;
  final int sortOrder;
  final bool active;
  final DateTime createdAt;

  const ServingOption({
    required this.id,
    required this.inventoryItemId,
    required this.label,
    required this.servingSize,
    required this.price,
    required this.sortOrder,
    required this.active,
    required this.createdAt,
  });

  factory ServingOption.fromJson(Map<String, dynamic> json) {
    return ServingOption(
      id: json['id'] as String,
      inventoryItemId: json['inventory_item_id'] as String,
      label: json['label'] as String,
      servingSize: (json['serving_size'] as num).toDouble(),
      price: (json['price'] as num).toDouble(),
      sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
      active: json['active'] as bool? ?? true,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'inventory_item_id': inventoryItemId,
      'label': label,
      'serving_size': servingSize,
      'price': price,
      'sort_order': sortOrder,
      'active': active,
      'created_at': createdAt.toIso8601String(),
    };
  }

  @override
  List<Object?> get props => [
        id,
        inventoryItemId,
        label,
        servingSize,
        price,
        sortOrder,
        active,
        createdAt,
      ];
}
