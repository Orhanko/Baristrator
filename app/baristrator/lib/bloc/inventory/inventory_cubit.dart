import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../models/inventory_item.dart';
import '../../models/serving_option.dart';
import '../../services/manager_service.dart';
import '../../utils/user_facing_error.dart';
import 'inventory_batch_apply_result.dart';
import 'inventory_state.dart';

class InventoryCubit extends Cubit<InventoryState> {
  final ManagerService _managerService = ManagerService();
  RealtimeChannel? _realtimeChannel;
  String? _venueId;
  Future<void>? _refreshInFlight;
  Timer? _realtimeRefreshTimer;
  String? _pendingRealtimeRefreshVenueId;

  InventoryCubit() : super(InventoryInitial());

  /// One-time initialization per venue: loads current inventory and starts realtime listener.
  Future<void> initialize(String venueId) async {
    _venueId = venueId;
    await loadInventory(venueId);
    _subscribeToRealtime(venueId);
  }

  Future<void> loadInventory(String venueId, {bool showLoading = true}) async {
    try {
      if (showLoading) emit(InventoryLoading());
      final items = await _managerService.getInventoryItems(venueId);
      emit(InventoryLoaded(items));
    } catch (e) {
      debugPrint('[InventoryCubit] loadInventory failed: $e');
      final hadLoadedData = state is InventoryLoaded;
      if (showLoading || !hadLoadedData) {
        emit(InventoryError(userFacingError(
          e,
          fallback: 'Nije moguće učitati inventar. Pokušajte ponovo.',
        )));
      }
    }
  }

  /// Coalesces concurrent background refreshes (e.g. rapid realtime events).
  Future<void> _coalescedLoadInventory(String venueId) {
    final inFlight = _refreshInFlight;
    if (inFlight != null) return inFlight;
    _refreshInFlight =
        loadInventory(venueId, showLoading: false).whenComplete(() {
      _refreshInFlight = null;
    });
    return _refreshInFlight!;
  }

  void _scheduleRealtimeRefresh(String venueId) {
    _pendingRealtimeRefreshVenueId = venueId;
    _realtimeRefreshTimer?.cancel();
    _realtimeRefreshTimer = Timer(const Duration(milliseconds: 300), () {
      final id = _pendingRealtimeRefreshVenueId;
      _pendingRealtimeRefreshVenueId = null;
      if (id == null || isClosed) return;
      // ignore: unawaited_futures
      _coalescedLoadInventory(id);
    });
  }

  Never _rethrowStockError(Object e, String fallback) {
    throw Exception(userFacingError(e, fallback: fallback));
  }

  Future<void> refreshInventory(String venueId) async {
    // RefreshIndicator already shows progress; avoid list flicker.
    await loadInventory(venueId, showLoading: false);
  }

  /// After app returns to foreground: refresh from API, then recreate Realtime channel.
  Future<void> onAppResumed(String venueId) async {
    await refreshInventory(venueId);
    _subscribeToRealtime(venueId);
  }

  void _subscribeToRealtime(String venueId) {
    final supabase = Supabase.instance.client;

    if (_realtimeChannel != null) {
      supabase.removeChannel(_realtimeChannel!);
      _realtimeChannel = null;
    }

    _realtimeChannel = supabase.channel('inventory-venue-$venueId')
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'inventory_items',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'venue_id',
          value: venueId,
        ),
        callback: (payload) {
          if (isClosed) return;
          final id = _venueId;
          if (id == null) return;

          final s = state;
          if (s is! InventoryLoaded) return;

          try {
            final event = payload.eventType;
            final newRecord = payload.newRecord;
            final oldRecord = payload.oldRecord;

            if (event == PostgresChangeEvent.delete) {
              final oldId = oldRecord['id'] as String?;
              if (oldId == null) return;
              final next =
                  s.items.where((i) => i.id != oldId).toList(growable: false);
              emit(InventoryLoaded(next));
              return;
            }

            final row = (newRecord['id'] != null) ? newRecord : oldRecord;
            final rowId = row['id'] as String?;
            if (rowId == null) return;

            // Realtime payload for a single table row won't include joined serving options.
            // Keep the existing `servingOptions` list if we already have the item.
            final existingIndex = s.items.indexWhere((i) => i.id == rowId);
            if (existingIndex == -1) {
              // If a new item was added, do a light refresh so ordering and serving options
              // stay correct.
              _scheduleRealtimeRefresh(id);
              return;
            }

            final existing = s.items[existingIndex];
            final parsed = InventoryItem.fromJson(Map<String, dynamic>.from(row));
            final merged = InventoryItem(
              id: parsed.id,
              venueId: parsed.venueId,
              name: parsed.name,
              quantity: parsed.quantity,
              unit: parsed.unit,
              price: parsed.price,
              inventoryType: parsed.inventoryType,
              location: parsed.location,
              active: parsed.active,
              createdAt: parsed.createdAt,
              updatedAt: parsed.updatedAt,
              servingOptions: existing.servingOptions,
              bottleSize: parsed.bottleSize,
              category: parsed.category,
              displayOrder: parsed.displayOrder,
            );

            final next = [...s.items];
            next[existingIndex] = merged;
            emit(InventoryLoaded(next));
          } catch (e, st) {
            debugPrint('[InventoryCubit] realtime parse failed: $e');
            debugPrint('[InventoryCubit] $st');
          }
        },
      )
      ..subscribe();
  }

  Future<void> createItem({
    required String venueId,
    required String name,
    required String unit,
    required InventoryType inventoryType,
    double? barQuantity,
    double? storageQuantity,
    double? price,
    double? bottleSize,
    ItemCategory? category,
    List<({String label, double servingSize, double price})>? servingOptions,
  }) async {
    try {
      emit(InventoryCreating());

      if (inventoryType == InventoryType.recipe) {
        final item = await _managerService.createInventoryItem(
          venueId: venueId,
          name: name,
          quantity: 0,
          unit: 'pcs',
          inventoryType: inventoryType,
          location: Location.bar,
          price: price,
          category: category,
        );
        emit(InventoryCreated(item));
      } else {
        final barItem = await _managerService.createInventoryItem(
          venueId: venueId,
          name: name,
          quantity: barQuantity ?? 0,
          unit: unit,
          inventoryType: inventoryType,
          location: Location.bar,
          price: price,
          bottleSize: bottleSize,
          category: category,
        );

        if (servingOptions != null && servingOptions.isNotEmpty) {
          await _managerService.createServingOptions(
            inventoryItemId: barItem.id,
            options: servingOptions,
          );
        }

        await _managerService.createInventoryItem(
          venueId: venueId,
          name: name,
          quantity: storageQuantity ?? 0,
          unit: unit,
          inventoryType: inventoryType,
          location: Location.storage,
          price: price,
          category: category,
        );

        emit(InventoryCreated(barItem));
      }

      await loadInventory(venueId, showLoading: false);
    } catch (e) {
      emit(InventoryError(userFacingError(
        e,
        fallback: 'Nije moguće kreirati artikal. Pokušajte ponovo.',
      )));
    }
  }

  /// Update quantity of an inventory item (optimistic update)
  Future<void> updateQuantity({
    required String itemId,
    required double newQuantity,
    required String venueId,
  }) async {
    // Optimistic update: update local state immediately
    if (state is InventoryLoaded) {
      final currentItems = (state as InventoryLoaded).items;
      final updatedItems = currentItems.map((item) {
        if (item.id == itemId) {
          return InventoryItem(
            id: item.id,
            venueId: item.venueId,
            name: item.name,
            quantity: newQuantity,
            unit: item.unit,
            price: item.price,
            inventoryType: item.inventoryType,
            location: item.location,
            active: item.active,
            createdAt: item.createdAt,
            updatedAt: DateTime.now(),
            servingOptions: item.servingOptions,
            bottleSize: item.bottleSize,
            category: item.category,
            displayOrder: item.displayOrder,
          );
        }
        return item;
      }).toList();
      emit(InventoryLoaded(updatedItems));
    }

    // Update database
    try {
      await _managerService.updateQuantity(
        itemId: itemId,
        newQuantity: newQuantity,
      );
      // Reload to ensure consistency
      await loadInventory(venueId, showLoading: false);
    } catch (e) {
      // On error, reload to get correct state (silently recover)
      // The optimistic update will be overwritten with correct data
      await loadInventory(venueId, showLoading: false);
      // Note: Error is logged but not shown to user to avoid disrupting UI
    }
  }

  /// Persist home-tab list order for one `(location, inventory_type)` group.
  ///
  /// When [categoryScope] is null, [orderedIds] must list every id in that
  /// group in the new order (full list / "Sve" on home).
  ///
  /// When [categoryScope] is set, [orderedIds] must list only ids in that
  /// category within the group; they are merged into the current global order
  /// so other categories keep their positions relative to each other.
  Future<void> reorderInventoryItems({
    required String venueId,
    required Location location,
    required InventoryType inventoryType,
    required List<String> orderedIds,
    ItemCategory? categoryScope,
  }) async {
    if (state is! InventoryLoaded) return;
    final current = (state as InventoryLoaded).items;
    final group = current
        .where((i) =>
            i.location == location && i.inventoryType == inventoryType)
        .toList();
    if (group.isEmpty) return;

    int byDisplayOrder(InventoryItem a, InventoryItem b) {
      final c = a.displayOrder.compareTo(b.displayOrder);
      if (c != 0) return c;
      return a.createdAt.compareTo(b.createdAt);
    }

    final orderedFull = List<InventoryItem>.from(group)..sort(byDisplayOrder);

    late final List<String> mergedIds;
    if (categoryScope == null) {
      final groupIds = orderedFull.map((i) => i.id).toList();
      if (groupIds.length != orderedIds.length) return;
      final idSet = groupIds.toSet();
      if (idSet.length != orderedIds.length ||
          !orderedIds.every(idSet.contains)) {
        return;
      }
      mergedIds = orderedIds;
    } else {
      final inScope =
          orderedFull.where((i) => i.category == categoryScope).toList();
      if (inScope.length != orderedIds.length) return;
      final scopeSet = inScope.map((e) => e.id).toSet();
      if (scopeSet.length != orderedIds.length ||
          !orderedIds.every(scopeSet.contains)) {
        return;
      }
      mergedIds = [];
      var placedScope = false;
      for (final item in orderedFull) {
        if (item.category == categoryScope) {
          if (!placedScope) {
            placedScope = true;
            mergedIds.addAll(orderedIds);
          }
          continue;
        }
        mergedIds.add(item.id);
      }
    }

    final orderMap = {
      for (var i = 0; i < mergedIds.length; i++) mergedIds[i]: i,
    };
    final updatedItems = current.map((item) {
      final o = orderMap[item.id];
      if (o == null) return item;
      return InventoryItem(
        id: item.id,
        venueId: item.venueId,
        name: item.name,
        quantity: item.quantity,
        unit: item.unit,
        price: item.price,
        inventoryType: item.inventoryType,
        location: item.location,
        active: item.active,
        createdAt: item.createdAt,
        updatedAt: item.updatedAt,
        servingOptions: item.servingOptions,
        bottleSize: item.bottleSize,
        category: item.category,
        displayOrder: o,
      );
    }).toList();
    emit(InventoryLoaded(updatedItems));

    try {
      await _managerService.updateDisplayOrders([
        for (var i = 0; i < mergedIds.length; i++)
          (id: mergedIds[i], order: i),
      ]);
    } catch (e) {
      await loadInventory(venueId, showLoading: false);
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
      await _managerService.moveStock(
        venueId: venueId,
        itemName: itemName,
        fromLocation: fromLocation,
        toLocation: toLocation,
        quantity: quantity,
        employeeName: employeeName,
        notes: notes,
      );
      await _coalescedLoadInventory(venueId);
    } catch (e) {
      debugPrint('[InventoryCubit] moveStock failed: $e');
      try {
        await _coalescedLoadInventory(venueId);
      } catch (_) {}
      _rethrowStockError(
        e,
        'Nije moguće premjestiti zalihe. Pokušajte ponovo.',
      );
    }
  }

  /// Add stock (delivery)
  Future<void> addStock({
    required String itemId,
    required double quantity,
    required String venueId,
    String? employeeName,
    String? notes,
    bool reloadAfter = true,
  }) async {
    try {
      await _managerService.addStock(
        itemId: itemId,
        quantity: quantity,
        employeeName: employeeName,
        notes: notes,
      );
      if (reloadAfter) await _coalescedLoadInventory(venueId);
    } catch (e) {
      debugPrint('[InventoryCubit] addStock failed: $e');
      if (reloadAfter) {
        try {
          await _coalescedLoadInventory(venueId);
        } catch (_) {}
      }
      _rethrowStockError(
        e,
        'Nije moguće dodati zalihe. Pokušajte ponovo.',
      );
    }
  }

  /// Remove stock (waste)
  Future<void> removeStock({
    required String itemId,
    required double quantity,
    required String venueId,
    String? employeeName,
    String? notes,
    bool reloadAfter = true,
  }) async {
    try {
      await _managerService.removeStock(
        itemId: itemId,
        quantity: quantity,
        employeeName: employeeName,
        notes: notes,
      );
      if (reloadAfter) await _coalescedLoadInventory(venueId);
    } catch (e) {
      debugPrint('[InventoryCubit] removeStock failed: $e');
      if (reloadAfter) {
        try {
          await _coalescedLoadInventory(venueId);
        } catch (_) {}
      }
      _rethrowStockError(
        e,
        'Nije moguće ukloniti zalihe. Pokušajte ponovo.',
      );
    }
  }

  /// Manager stock correction during shift (not a sale).
  Future<void> correctStock({
    required String itemId,
    required double quantity,
    required String venueId,
    String? employeeName,
    String? notes,
    bool reloadAfter = true,
  }) async {
    try {
      await _managerService.correctStock(
        itemId: itemId,
        quantity: quantity,
        employeeName: employeeName,
        notes: notes,
      );
      if (reloadAfter) await _coalescedLoadInventory(venueId);
    } catch (e) {
      debugPrint('[InventoryCubit] correctStock failed: $e');
      if (reloadAfter) {
        try {
          await _coalescedLoadInventory(venueId);
        } catch (_) {}
      }
      _rethrowStockError(
        e,
        'Nije moguće ispraviti zalihe. Pokušajte ponovo.',
      );
    }
  }

  Future<InventoryBatchApplyResult> applyPendingQuantityChanges({
    required String venueId,
    required Map<String, double> pendingChanges,
    String? employeeName,
    String? notes,
  }) async {
    final s = state;
    if (s is! InventoryLoaded) {
      throw StateError('Inventory must be loaded before applying changes.');
    }

    final itemsById = {for (final i in s.items) i.id: i};
    final failures = <String, String>{};
    final succeeded = <String>{};

    for (final entry in pendingChanges.entries) {
      final item = itemsById[entry.key];
      if (item == null) continue;

      final newQty = entry.value;
      final diff = newQty - item.quantity;
      if (diff.abs() < 1e-9) continue;

      try {
        if (diff > 0) {
          await _managerService.addStock(
            itemId: item.id,
            quantity: diff,
            employeeName: employeeName,
            notes: notes,
          );
        } else {
          await _managerService.removeStock(
            itemId: item.id,
            quantity: -diff,
            employeeName: employeeName,
            notes: notes,
          );
        }
        succeeded.add(item.id);
      } catch (e) {
        failures[item.id] = userFacingError(
          e,
          fallback: 'Nije moguće ažurirati zalihe.',
        );
      }
    }

    await _coalescedLoadInventory(venueId);
    return InventoryBatchApplyResult(succeededItemIds: succeeded, failures: failures);
  }

  /// Create serving options for an inventory item and reload inventory.
  Future<void> createServingOptions({
    required String inventoryItemId,
    required String venueId,
    required List<({String label, double servingSize, double price})> options,
  }) async {
    try {
      await _managerService.createServingOptions(
        inventoryItemId: inventoryItemId,
        options: options,
      );
      await _coalescedLoadInventory(venueId);
    } catch (e) {
      debugPrint('[InventoryCubit] createServingOptions failed: $e');
      if (state is InventoryLoaded) {
        try {
          await _coalescedLoadInventory(venueId);
        } catch (_) {}
      } else {
        emit(InventoryError(userFacingError(
          e,
          fallback: 'Nije moguće kreirati opcije točenja. Pokušajte ponovo.',
        )));
      }
    }
  }

  /// Delete a serving option and reload inventory.
  Future<void> deleteServingOption({
    required String optionId,
    required String venueId,
  }) async {
    try {
      await _managerService.deleteServingOption(optionId);
      await _coalescedLoadInventory(venueId);
    } catch (e) {
      debugPrint('[InventoryCubit] deleteServingOption failed: $e');
      if (state is InventoryLoaded) {
        try {
          await _coalescedLoadInventory(venueId);
        } catch (_) {}
      } else {
        emit(InventoryError(userFacingError(
          e,
          fallback: 'Nije moguće obrisati opciju točenja. Pokušajte ponovo.',
        )));
      }
    }
  }

  /// Sell one serving: deduct stock optimistically and return new quantity.
  Future<double> sellServing({
    required InventoryItem item,
    required ServingOption serving,
  }) async {
    try {
      final updatedQty = await _managerService.sellServing(
        itemId: item.id,
        servingSize: serving.servingSize,
      );

      // Apply the authoritative result (even if another device changed quantity).
      final s = state;
      if (s is InventoryLoaded) {
        final updatedItems = s.items.map((i) {
          if (i.id == item.id) {
            return InventoryItem(
              id: i.id,
              venueId: i.venueId,
              name: i.name,
              quantity: updatedQty,
              unit: i.unit,
              price: i.price,
              inventoryType: i.inventoryType,
              location: i.location,
              active: i.active,
              createdAt: i.createdAt,
              updatedAt: DateTime.now(),
              servingOptions: i.servingOptions,
              bottleSize: i.bottleSize,
              category: i.category,
              displayOrder: i.displayOrder,
            );
          }
          return i;
        }).toList();
        emit(InventoryLoaded(updatedItems));
      }
      return updatedQty;
    } catch (e) {
      try {
        await _coalescedLoadInventory(item.venueId);
      } catch (_) {}
      _rethrowStockError(
        e,
        'Nije moguće zabilježiti prodaju. Pokušajte ponovo.',
      );
    }
  }

  /// Check if an item exists in a specific location
  Future<bool> itemExistsInLocation({
    required String venueId,
    required String itemName,
    required Location location,
  }) async {
    try {
      final item = await _managerService.findItemByNameAndLocation(
        venueId: venueId,
        name: itemName,
        location: location,
      );
      return item != null;
    } catch (e) {
      return false;
    }
  }

  @override
  Future<void> close() async {
    _realtimeRefreshTimer?.cancel();
    _realtimeRefreshTimer = null;
    _pendingRealtimeRefreshVenueId = null;
    final supabase = Supabase.instance.client;
    if (_realtimeChannel != null) {
      supabase.removeChannel(_realtimeChannel!);
      _realtimeChannel = null;
    }
    await super.close();
  }
}
