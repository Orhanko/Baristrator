import 'package:equatable/equatable.dart';
import 'serving_option.dart';

enum InventoryType {
  sellable,
  consumable,
  recipe,
}

enum Location {
  bar,
  storage,
}

/// Category assigned to an inventory item at creation time.
/// Sellable items use the first five values; consumable items use [ostalo].
enum ItemCategory {
  topliNapitci,
  gaziranoPrice,
  negaziranoPrice,
  zestokoPrice,
  alkoholnoPrice,
  ostalo,
}

extension ItemCategoryX on ItemCategory {
  String get dbValue {
    switch (this) {
      case ItemCategory.topliNapitci:
        return 'topli_napitci';
      case ItemCategory.gaziranoPrice:
        return 'gazirano_pice';
      case ItemCategory.negaziranoPrice:
        return 'negazirano_pice';
      case ItemCategory.zestokoPrice:
        return 'zestoko_pice';
      case ItemCategory.alkoholnoPrice:
        return 'alkoholno_pice';
      case ItemCategory.ostalo:
        return 'ostalo';
    }
  }

  String get label {
    switch (this) {
      case ItemCategory.topliNapitci:
        return 'Topli napitci';
      case ItemCategory.gaziranoPrice:
        return 'Gazirano piće';
      case ItemCategory.negaziranoPrice:
        return 'Negazirano piće';
      case ItemCategory.zestokoPrice:
        return 'Žestoko piće';
      case ItemCategory.alkoholnoPrice:
        return 'Alkoholno piće';
      case ItemCategory.ostalo:
        return 'Ostalo';
    }
  }
}

class InventoryItem extends Equatable {
  final String id;
  final String venueId;
  final String name;
  final double quantity;
  final String unit;
  final double? price;
  final InventoryType inventoryType;
  final Location location;
  final bool active;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<ServingOption> servingOptions;
  final double? bottleSize;
  final ItemCategory? category;
  /// Sort position within `(venue_id, location, inventory_type)` for home list.
  final int displayOrder;

  const InventoryItem({
    required this.id,
    required this.venueId,
    required this.name,
    required this.quantity,
    required this.unit,
    this.price,
    required this.inventoryType,
    required this.location,
    required this.active,
    required this.createdAt,
    required this.updatedAt,
    this.servingOptions = const [],
    this.bottleSize,
    this.category,
    this.displayOrder = 0,
  });

  /// True when this item is a liquid sold by volume with predefined pour sizes.
  bool get isLiquidSellable =>
      unit == 'L' &&
      inventoryType == InventoryType.sellable &&
      servingOptions.isNotEmpty;

  factory InventoryItem.fromJson(Map<String, dynamic> json) {
    final rawOptions = json['inventory_serving_options'];
    final List<ServingOption> options;
    if (rawOptions is List) {
      options = rawOptions
          .map((e) => ServingOption.fromJson(e as Map<String, dynamic>))
          .toList()
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    } else {
      options = <ServingOption>[];
    }

    return InventoryItem(
      id: json['id'] as String,
      venueId: json['venue_id'] as String,
      name: json['name'] as String,
      quantity: (json['current_quantity'] as num).toDouble(),
      unit: json['unit'] as String? ?? 'unit',
      price: json['price'] != null ? (json['price'] as num).toDouble() : null,
      inventoryType: _parseInventoryType(json['inventory_type'] as String?),
      location: _parseLocation(json['location'] as String?),
      active: json['active'] as bool? ?? true,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      servingOptions: options,
      bottleSize: json['bottle_size'] != null
          ? (json['bottle_size'] as num).toDouble()
          : null,
      category: _parseCategory(json['category'] as String?),
      displayOrder: json['display_order'] != null
          ? (json['display_order'] as num).toInt()
          : 0,
    );
  }

  static InventoryType _parseInventoryType(String? type) {
    if (type == null) {
      // Default to consumable if not specified (backward compatibility)
      return InventoryType.consumable;
    }
    switch (type.toLowerCase()) {
      case 'sellable':
        return InventoryType.sellable;
      case 'consumable':
        return InventoryType.consumable;
      case 'recipe':
        return InventoryType.recipe;
      default:
        return InventoryType.consumable;
    }
  }

  static ItemCategory? _parseCategory(String? raw) {
    if (raw == null) return null;
    for (final c in ItemCategory.values) {
      if (c.dbValue == raw) return c;
    }
    return null;
  }

  static Location _parseLocation(String? loc) {
    if (loc == null) {
      return Location.bar;
    }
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
      'name': name,
      'current_quantity': quantity,
      'unit': unit,
      'price': price,
      'inventory_type': inventoryType == InventoryType.sellable
          ? 'sellable'
          : inventoryType == InventoryType.recipe
              ? 'recipe'
              : 'consumable',
      'location': location == Location.bar ? 'bar' : 'storage',
      'active': active,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
      if (category != null) 'category': category!.dbValue,
      'display_order': displayOrder,
    };
  }

  @override
  List<Object?> get props => [
        id,
        venueId,
        name,
        quantity,
        unit,
        price,
        inventoryType,
        location,
        active,
        createdAt,
        updatedAt,
        servingOptions,
        bottleSize,
        category,
        displayOrder,
      ];
}
