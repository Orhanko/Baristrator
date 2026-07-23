import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/inventory_item.dart';
import '../models/serving_option.dart';
import '../models/stock_warning_threshold.dart';
import '../models/venue.dart';
import 'logs_service.dart';

class ManagerService {
  final SupabaseClient _supabase = Supabase.instance.client;
  final LogsService _logsService = LogsService();

  static String _inventoryTypeToDb(InventoryType inventoryType) {
    switch (inventoryType) {
      case InventoryType.sellable:
        return 'sellable';
      case InventoryType.recipe:
        return 'recipe';
      case InventoryType.consumable:
        return 'consumable';
    }
  }

  static String _locationToDb(Location location) =>
      location == Location.bar ? 'bar' : 'storage';

  Future<int> _nextDisplayOrder({
    required String venueId,
    required Location location,
    required InventoryType inventoryType,
  }) async {
    final response = await _supabase
        .from('inventory_items')
        .select('display_order')
        .eq('venue_id', venueId)
        .eq('location', _locationToDb(location))
        .eq('inventory_type', _inventoryTypeToDb(inventoryType))
        .order('display_order', ascending: false)
        .limit(1)
        .maybeSingle();
    if (response == null) return 0;
    return (response['display_order'] as num).toInt() + 1;
  }

  /// Persists list order for home tab (batch updates).
  Future<void> updateDisplayOrders(
      List<({String id, int order})> updates) async {
    if (updates.isEmpty) return;
    final now = DateTime.now().toIso8601String();
    await Future.wait(
      updates.map(
        (u) => _supabase.from('inventory_items').update({
          'display_order': u.order,
          'updated_at': now,
        }).eq('id', u.id),
      ),
    );
  }

  /// Get venue information for the manager
  Future<Venue?> getVenue(String venueId) async {
    try {
      final response =
          await _supabase.from('venues').select().eq('id', venueId).single();

      return Venue.fromJson(response);
    } catch (e) {
      throw Exception('Failed to fetch venue: $e');
    }
  }

  /// Get all inventory items for a venue (includes serving options).
  Future<List<InventoryItem>> getInventoryItems(String venueId) async {
    try {
      final response = await _supabase
          .from('inventory_items')
          .select('*, inventory_serving_options(*)')
          .eq('venue_id', venueId)
          .eq('active', true)
          .order('display_order', ascending: true)
          .order('created_at', ascending: true);

      return (response as List)
          .map((json) => InventoryItem.fromJson(json))
          .toList();
    } catch (e) {
      throw Exception('Failed to fetch inventory items: $e');
    }
  }

  /// Create a new inventory item
  Future<InventoryItem> createInventoryItem({
    required String venueId,
    required String name,
    required double quantity,
    required String unit,
    required InventoryType inventoryType,
    required Location location,
    double? price,
    double? bottleSize,
    ItemCategory? category,
  }) async {
    try {
      final typeString = _inventoryTypeToDb(inventoryType);
      final displayOrder = await _nextDisplayOrder(
        venueId: venueId,
        location: location,
        inventoryType: inventoryType,
      );

      final data = <String, dynamic>{
        'venue_id': venueId,
        'name': name,
        'current_quantity': quantity,
        'unit': unit,
        'inventory_type': typeString,
        'location': _locationToDb(location),
        'price': price,
        'active': true,
        'display_order': displayOrder,
      };
      if (bottleSize != null) {
        data['bottle_size'] = bottleSize;
      }
      if (category != null) {
        data['category'] = category.dbValue;
      }

      final response = await _supabase
          .from('inventory_items')
          .insert(data)
          .select()
          .single();

      return InventoryItem.fromJson(response);
    } catch (e) {
      throw Exception('Failed to create inventory item: $e');
    }
  }

  /// Update quantity of an inventory item
  Future<InventoryItem> updateQuantity({
    required String itemId,
    required double newQuantity,
  }) async {
    try {
      final response = await _supabase
          .from('inventory_items')
          .update({
            'current_quantity': newQuantity,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', itemId)
          .select()
          .single();

      return InventoryItem.fromJson(response);
    } catch (e) {
      throw Exception('Failed to update inventory item: $e');
    }
  }

  /// Find an inventory item by name and location
  Future<InventoryItem?> findItemByNameAndLocation({
    required String venueId,
    required String name,
    required Location location,
  }) async {
    try {
      final response = await _supabase
          .from('inventory_items')
          .select()
          .eq('venue_id', venueId)
          .eq('name', name)
          .eq('location', location == Location.bar ? 'bar' : 'storage')
          .eq('active', true)
          .maybeSingle();

      if (response == null) return null;
      return InventoryItem.fromJson(response);
    } catch (e) {
      return null;
    }
  }

  /// Move stock from one location to another
  Future<void> moveStock({
    required String venueId,
    required String itemName,
    required Location fromLocation,
    required Location toLocation,
    required double quantity,
    String? employeeName,
    String? notes,
  }) async {
    try {
      // Find source item
      final sourceItem = await findItemByNameAndLocation(
        venueId: venueId,
        name: itemName,
        location: fromLocation,
      );

      if (sourceItem == null) {
        throw Exception(
            'Item not found in ${fromLocation == Location.bar ? 'bar' : 'storage'}');
      }

      if (sourceItem.quantity < quantity) {
        throw Exception(
            'Insufficient quantity. Available: ${sourceItem.quantity}');
      }

      // Update source item quantity
      final newSourceQuantity = sourceItem.quantity - quantity;
      await updateQuantity(
        itemId: sourceItem.id,
        newQuantity: newSourceQuantity,
      );

      // Find or create target item
      final targetItem = await findItemByNameAndLocation(
        venueId: venueId,
        name: itemName,
        location: toLocation,
      );

      if (targetItem != null) {
        // Update existing target item
        await updateQuantity(
          itemId: targetItem.id,
          newQuantity: targetItem.quantity + quantity,
        );
      } else {
        // Create new item in target location
        await createInventoryItem(
          venueId: venueId,
          name: itemName,
          quantity: quantity,
          unit: sourceItem.unit,
          inventoryType: sourceItem.inventoryType,
          location: toLocation,
          price: sourceItem.price,
          category: sourceItem.category,
        );
      }

      // Create log entry
      await _logsService.createMoveLog(
        venueId: venueId,
        itemName: itemName,
        quantity: quantity,
        unit: sourceItem.unit,
        fromLocation: fromLocation,
        toLocation: toLocation,
        employeeName: employeeName,
        notes: notes,
      );
    } catch (e) {
      throw Exception('Failed to move stock: ${e.toString()}');
    }
  }

  /// Add stock (delivery)
  Future<void> addStock({
    required String itemId,
    required double quantity,
    String? employeeName,
    String? notes,
  }) async {
    try {
      // Get current item
      final response = await _supabase
          .from('inventory_items')
          .select()
          .eq('id', itemId)
          .single();

      final item = InventoryItem.fromJson(response);
      await _supabase.rpc(
        'adjust_inventory_quantity_atomic',
        params: {
          'p_item_id': itemId,
          'p_delta': quantity,
          'p_min_quantity': 0,
        },
      );

      // Create log entry
      await _logsService.createAddLog(
        venueId: item.venueId,
        itemName: item.name,
        quantity: quantity,
        unit: item.unit,
        toLocation: item.location,
        employeeName: employeeName,
        notes: notes,
      );
    } catch (e) {
      throw Exception('Failed to add stock: ${e.toString()}');
    }
  }

  // ---------------------------------------------------------------------------
  // Serving Options
  // ---------------------------------------------------------------------------

  /// Create serving options for an inventory item (batch insert).
  Future<List<ServingOption>> createServingOptions({
    required String inventoryItemId,
    required List<({String label, double servingSize, double price})> options,
  }) async {
    try {
      final rows = options.asMap().entries.map((e) => {
            'inventory_item_id': inventoryItemId,
            'label': e.value.label,
            'serving_size': e.value.servingSize,
            'price': e.value.price,
            'sort_order': e.key,
            'active': true,
          }).toList();

      final response = await _supabase
          .from('inventory_serving_options')
          .insert(rows)
          .select();

      return (response as List)
          .map((json) => ServingOption.fromJson(json))
          .toList();
    } catch (e) {
      throw Exception('Failed to create serving options: $e');
    }
  }

  /// Delete a single serving option.
  Future<void> deleteServingOption(String optionId) async {
    try {
      await _supabase
          .from('inventory_serving_options')
          .delete()
          .eq('id', optionId);
    } catch (e) {
      throw Exception('Failed to delete serving option: $e');
    }
  }

  /// Deduct serving-based stock and record the sale in one helper.
  /// Returns the updated item quantity.
  Future<double> sellServing({
    required String itemId,
    required double servingSize,
  }) async {
    try {
      final response = await _supabase.rpc(
        'adjust_inventory_quantity_atomic',
        params: {
          'p_item_id': itemId,
          'p_delta': -servingSize,
          'p_min_quantity': 0,
        },
      );
      return (response as num).toDouble();
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Remove stock (waste)
  Future<void> removeStock({
    required String itemId,
    required double quantity,
    String? employeeName,
    String? notes,
  }) async {
    try {
      // Get current item
      final response = await _supabase
          .from('inventory_items')
          .select()
          .eq('id', itemId)
          .single();

      final item = InventoryItem.fromJson(response);
      await _supabase.rpc(
        'adjust_inventory_quantity_atomic',
        params: {
          'p_item_id': itemId,
          'p_delta': -quantity,
          'p_min_quantity': 0,
        },
      );

      // Create log entry
      await _logsService.createRemoveLog(
        venueId: item.venueId,
        itemName: item.name,
        quantity: quantity,
        unit: item.unit,
        fromLocation: item.location,
        employeeName: employeeName,
        notes: notes,
      );
    } catch (e) {
      throw Exception('Failed to remove stock: ${e.toString()}');
    }
  }

  /// Manager stock correction: remove quantity without counting as waste/sale.
  Future<void> correctStock({
    required String itemId,
    required double quantity,
    String? employeeName,
    String? notes,
  }) async {
    try {
      final response = await _supabase
          .from('inventory_items')
          .select()
          .eq('id', itemId)
          .single();

      final item = InventoryItem.fromJson(response);
      await _supabase.rpc(
        'adjust_inventory_quantity_atomic',
        params: {
          'p_item_id': itemId,
          'p_delta': -quantity,
          'p_min_quantity': 0,
        },
      );

      await _logsService.createCorrectionLog(
        venueId: item.venueId,
        itemName: item.name,
        quantity: quantity,
        unit: item.unit,
        fromLocation: item.location,
        employeeName: employeeName,
        notes: notes,
      );
    } catch (e) {
      throw Exception('Failed to correct stock: ${e.toString()}');
    }
  }

  // ---------------------------------------------------------------------------
  // Stock Warning Thresholds
  // ---------------------------------------------------------------------------

  Future<List<StockWarningThreshold>> getStockWarningThresholds(
      String venueId) async {
    try {
      final response = await _supabase
          .from('stock_warning_thresholds')
          .select()
          .eq('venue_id', venueId);
      return (response as List)
          .map((json) =>
              StockWarningThreshold.fromJson(json as Map<String, dynamic>))
          .toList();
    } catch (e) {
      throw Exception('Failed to load stock warning thresholds: $e');
    }
  }

  Future<StockWarningThreshold> upsertStockWarningThreshold({
    required String venueId,
    required String unit,
    required double lowStockMin,
    required double lowStockMax,
  }) async {
    try {
      final response = await _supabase
          .from('stock_warning_thresholds')
          .upsert(
            {
              'venue_id': venueId,
              'unit': unit,
              'low_stock_min': lowStockMin,
              'low_stock_max': lowStockMax,
              'updated_at': DateTime.now().toIso8601String(),
            },
            onConflict: 'venue_id,unit',
          )
          .select()
          .single();
      return StockWarningThreshold.fromJson(response);
    } catch (e) {
      throw Exception('Failed to save stock warning threshold: $e');
    }
  }

  /// Update an inventory item's name and/or price.
  Future<void> updateInventoryItemDetails({
    required String itemId,
    required String name,
    double? price,
    bool clearPrice = false,
  }) async {
    try {
      final data = <String, dynamic>{
        'name': name,
        'updated_at': DateTime.now().toIso8601String(),
      };
      if (clearPrice) {
        data['price'] = null;
      } else if (price != null) {
        data['price'] = price;
      }
      await _supabase
          .from('inventory_items')
          .update(data)
          .eq('id', itemId);
    } catch (e) {
      throw Exception('Failed to update inventory item: $e');
    }
  }

  /// Update a serving option's price.
  Future<void> updateServingOptionPrice({
    required String optionId,
    required double price,
  }) async {
    try {
      await _supabase
          .from('inventory_serving_options')
          .update({'price': price})
          .eq('id', optionId);
    } catch (e) {
      throw Exception('Failed to update serving option price: $e');
    }
  }

  /// Hard-delete an inventory item from the database.
  ///
  /// This also deletes dependent serving options first to avoid FK violations
  /// when cascade rules are not present.
  Future<void> deleteInventoryItem(String itemId) async {
    try {
      await _supabase
          .from('inventory_serving_options')
          .delete()
          .eq('inventory_item_id', itemId);

      await _supabase.from('inventory_items').delete().eq('id', itemId);
    } catch (e) {
      throw Exception('Failed to delete inventory item: $e');
    }
  }

  Future<List<String>> getDistinctUnitsForVenue(String venueId) async {
    try {
      final response = await _supabase
          .from('inventory_items')
          .select('unit')
          .eq('venue_id', venueId)
          .eq('active', true);
      final units = <String>{};
      for (final row in response as List) {
        units.add(row['unit'] as String);
      }
      return units.toList()..sort();
    } catch (e) {
      throw Exception('Failed to load units: $e');
    }
  }
}
