import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/shift.dart';
import '../models/shift_cost_entry.dart';

class ShiftService {
  final SupabaseClient _supabase = Supabase.instance.client;

  /// Empty when the table/RPC is not deployed yet (older DB without migration).
  Future<List<dynamic>> _shiftSaleAdjustmentsRows(String shiftId) async {
    try {
      final response = await _supabase
          .from('shift_sale_adjustments')
          .select()
          .eq('shift_id', shiftId);
      return response as List;
    } catch (e) {
      if (kDebugMode) {
        debugPrint(
          '[ShiftService] shift_sale_adjustments unavailable, using no rows: $e',
        );
      }
      return const [];
    }
  }

  Future<Shift?> getActiveShift(String venueId) async {
    try {
      final response = await _supabase
          .from('shifts')
          .select()
          .eq('venue_id', venueId)
          .eq('status', 'in_progress')
          .maybeSingle();

      if (response == null) return null;
      return Shift.fromJson(response);
    } catch (e) {
      throw Exception('Failed to get active shift: $e');
    }
  }

  /// Venue employees only for the "who can close shift" picker.
  /// Managers are excluded because they can already close any shift.
  /// Returns list of {user_id, display_name}.
  Future<List<Map<String, String>>> getVenueMembersForClosePicker(
      String venueId) async {
    try {
      final response = await _supabase
          .from('memberships')
          .select('user_id, employee_name')
          .eq('venue_id', venueId)
          .eq('role', 'employee')
          .eq('active', true)
          .order('created_at', ascending: false);

      final List<Map<String, String>> result = [];
      for (final row in response as List) {
        final userId = row['user_id'] as String?;
        if (userId == null) continue;
        final displayName =
            (row['employee_name'] as String?) ?? 'Zaposlenik';
        result.add({'user_id': userId, 'display_name': displayName});
      }
      return result;
    } catch (e) {
      throw Exception('Failed to fetch venue members: $e');
    }
  }

  Future<Shift> updateShiftCloseAllowedUser({
    required String shiftId,
    required String venueId,
    String? userId,
    String? userName,
  }) async {
    try {
      final currentUserId = _supabase.auth.currentUser?.id;
      if (currentUserId == null) {
        throw Exception('Not authenticated');
      }

      final existing = await _supabase
          .from('shifts')
          .select('opened_by_user_id, status')
          .eq('id', shiftId)
          .maybeSingle();

      if (existing == null) {
        throw Exception('Shift not found');
      }
      if (existing['status'] != 'in_progress') {
        throw Exception('Shift is not in progress');
      }
      if (existing['opened_by_user_id'] != currentUserId) {
        throw Exception('Only the user who opened the shift can set who may close it.');
      }

      final response = await _supabase
          .from('shifts')
          .update({
            'close_shift_allowed_user_id': userId,
            'close_shift_allowed_user_name': userName,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', shiftId)
          .select()
          .single();

      return Shift.fromJson(response);
    } catch (e) {
      throw Exception('Failed to update shift close allowed user: $e');
    }
  }

  Future<Shift> startShift({
    required String venueId,
    required double startingMoney,
    required String userId,
    required String userName,
  }) async {
    try {
      final existing = await getActiveShift(venueId);
      if (existing != null) {
        throw Exception('A shift is already active for this venue');
      }

      // Omit start_time: DB default now() (timestamptz UTC) avoids client/simulator
      // timezone or ISO encoding mismatches vs DateTime.now() / toLocal() display.
      final response = await _supabase
          .from('shifts')
          .insert({
            'venue_id': venueId,
            'status': 'in_progress',
            'starting_money': startingMoney,
            'opened_by_user_id': userId,
            'opened_by_name': userName,
          })
          .select()
          .single();

      final shift = Shift.fromJson(response);

      await _takeSnapshot(shift.id, venueId, 'start');

      return shift;
    } catch (e) {
      throw Exception('Failed to start shift: $e');
    }
  }

  Future<Shift> endShift({
    required String shiftId,
    required String venueId,
    required double totalMoney,
  }) async {
    try {
      final currentUserId = _supabase.auth.currentUser?.id;
      if (currentUserId == null) {
        throw Exception('Not authenticated');
      }

      final existing = await _supabase
          .from('shifts')
          .select('opened_by_user_id, close_shift_allowed_user_id, status')
          .eq('id', shiftId)
          .maybeSingle();

      if (existing == null) {
        throw Exception('Shift not found');
      }
      if (existing['status'] != 'in_progress') {
        throw Exception('Shift is not in progress');
      }
      final openedBy = existing['opened_by_user_id'] as String?;
      final allowedToClose = existing['close_shift_allowed_user_id'] as String?;
      bool canClose = openedBy == currentUserId || allowedToClose == currentUserId;
      if (!canClose) {
        final managerCheck = await _supabase
            .from('memberships')
            .select('id')
            .eq('venue_id', venueId)
            .eq('user_id', currentUserId)
            .eq('active', true)
            .eq('role', 'manager')
            .maybeSingle();
        canClose = managerCheck != null;
      }
      if (!canClose && openedBy != null) {
        throw Exception(
            'Only the user who opened the shift, the user designated to close it, or a manager can close it.');
      }

      await _takeSnapshot(shiftId, venueId, 'end');

      final expectedMoney = await _calculateExpectedMoney(shiftId);
      final cost = await _calculateCost(shiftId);

      // end_time = now() in Postgres (see migration end_shift_at_server_time)
      final response = await _supabase.rpc(
        'end_shift_at_server_time',
        params: {
          'p_shift_id': shiftId,
          'p_total_money': totalMoney,
          'p_cost': cost,
          'p_expected_money': expectedMoney,
        },
      );

      if (response == null || response is! Map) {
        throw Exception(
            'Failed to end shift: shift not found, not in progress, or not allowed');
      }
      return Shift.fromJson(Map<String, dynamic>.from(response));
    } catch (e) {
      throw Exception('Failed to end shift: $e');
    }
  }

  Future<Shift> updateStartingMoney({
    required String shiftId,
    required String venueId,
    required double startingMoney,
    required String userName,
  }) async {
    try {
      final response = await _supabase.rpc(
        'update_shift_starting_money',
        params: {
          'p_shift_id': shiftId,
          'p_venue_id': venueId,
          'p_new_starting_money': startingMoney,
          'p_employee_name': userName,
        },
      );

      if (response == null || response is! Map) {
        throw Exception(
            'Failed to update starting money: shift not found, not in progress, or not allowed');
      }

      return Shift.fromJson(Map<String, dynamic>.from(response));
    } catch (e) {
      throw Exception('Failed to update starting money: $e');
    }
  }

  /// Manager-only: adjust starting cash (početni novac) for a completed shift.
  Future<Shift> updateStartingMoneyForCompletedShift({
    required String shiftId,
    required String venueId,
    required double startingMoney,
    String? userName,
  }) async {
    try {
      final response = await _supabase.rpc(
        'update_shift_starting_money_completed',
        params: {
          'p_shift_id': shiftId,
          'p_venue_id': venueId,
          'p_new_starting_money': startingMoney,
          'p_employee_name': userName,
        },
      );

      if (response == null || response is! Map) {
        throw Exception('No response from update_shift_starting_money_completed');
      }

      return Shift.fromJson(Map<String, dynamic>.from(response));
    } catch (e) {
      throw Exception('Failed to update shift starting money: $e');
    }
  }

  /// Manager-only: adjust total cash (stvarna gotovina) for a completed shift.
  Future<Shift> updateTotalMoneyForCompletedShift({
    required String shiftId,
    required String venueId,
    required double totalMoney,
    String? userName,
  }) async {
    try {
      final response = await _supabase.rpc(
        'update_shift_total_money',
        params: {
          'p_shift_id': shiftId,
          'p_venue_id': venueId,
          'p_new_total_money': totalMoney,
          'p_employee_name': userName,
        },
      );

      if (response == null || response is! Map) {
        throw Exception('No response from update_shift_total_money');
      }

      return Shift.fromJson(Map<String, dynamic>.from(response));
    } catch (e) {
      throw Exception('Failed to update shift total money: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // Cost entries
  // ---------------------------------------------------------------------------

  Future<ShiftCostEntry> addCostEntry({
    required String shiftId,
    required String venueId,
    required String type,
    required double amount,
    String? description,
  }) async {
    try {
      final response = await _supabase
          .from('shift_costs')
          .insert({
            'shift_id': shiftId,
            'venue_id': venueId,
            'type': type,
            'amount': amount,
            'description': description,
          })
          .select()
          .single();

      return ShiftCostEntry.fromJson(response);
    } catch (e) {
      throw Exception('Failed to add cost entry: $e');
    }
  }

  Future<List<ShiftCostEntry>> getCostEntries(String shiftId) async {
    try {
      final response = await _supabase
          .from('shift_costs')
          .select()
          .eq('shift_id', shiftId)
          .order('created_at', ascending: true);

      return (response as List)
          .map((json) => ShiftCostEntry.fromJson(json))
          .toList();
    } catch (e) {
      throw Exception('Failed to get cost entries: $e');
    }
  }

  Future<void> deleteCostEntry(String entryId) async {
    try {
      await _supabase.from('shift_costs').delete().eq('id', entryId);
    } catch (e) {
      throw Exception('Failed to delete cost entry: $e');
    }
  }

  /// Manager-only (RPC). Adds cost to a completed shift and returns new total.
  Future<double> addForgottenShiftCost({
    required String shiftId,
    required String venueId,
    required String type,
    required double amount,
    String? description,
  }) async {
    try {
      final response = await _supabase.rpc(
        'add_shift_cost_and_refresh',
        params: {
          'p_shift_id': shiftId,
          'p_venue_id': venueId,
          'p_type': type,
          'p_amount': amount,
          'p_description': description,
        },
      );
      if (response == null) {
        throw Exception('No response from add_shift_cost_and_refresh');
      }
      return (response as num).toDouble();
    } catch (e) {
      throw Exception('Failed to add forgotten shift cost: $e');
    }
  }

  /// Manager-only (RPC). Updates cost on a completed shift and returns new total.
  Future<double> updateForgottenShiftCost({
    required String shiftId,
    required String venueId,
    required String entryId,
    required double amount,
    String? description,
  }) async {
    try {
      final response = await _supabase.rpc(
        'update_shift_cost_and_refresh',
        params: {
          'p_shift_cost_id': entryId,
          'p_shift_id': shiftId,
          'p_venue_id': venueId,
          'p_amount': amount,
          'p_description': description,
        },
      );
      if (response == null) {
        throw Exception('No response from update_shift_cost_and_refresh');
      }
      return (response as num).toDouble();
    } catch (e) {
      throw Exception('Failed to update shift cost: $e');
    }
  }

  /// Manager-only (RPC). Deletes cost on a completed shift and returns new total.
  Future<double> deleteForgottenShiftCost({
    required String shiftId,
    required String venueId,
    required String entryId,
  }) async {
    try {
      final response = await _supabase.rpc(
        'delete_shift_cost_and_refresh',
        params: {
          'p_shift_cost_id': entryId,
          'p_shift_id': shiftId,
          'p_venue_id': venueId,
        },
      );
      if (response == null) {
        throw Exception('No response from delete_shift_cost_and_refresh');
      }
      return (response as num).toDouble();
    } catch (e) {
      throw Exception('Failed to delete shift cost: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // Snapshots
  // ---------------------------------------------------------------------------

  Future<void> _takeSnapshot(
      String shiftId, String venueId, String snapshotType) async {
    try {
      final items = await _supabase
          .from('inventory_items')
          .select()
          .eq('venue_id', venueId)
          .eq('active', true)
          .eq('location', 'bar')
          .eq('inventory_type', 'sellable');

      for (final item in items) {
        // Idempotent snapshot writes: if an end-snapshot already exists (e.g. user retries),
        // update it instead of failing on the unique constraint.
        await _supabase.from('shift_inventory_snapshots').upsert(
          {
            'shift_id': shiftId,
            'inventory_item_id': item['id'],
            'quantity': item['current_quantity'],
            'snapshot_type': snapshotType,
            'price': item['price'],
            'item_name': item['name'],
            'unit': item['unit'],
          },
          onConflict: 'shift_id,inventory_item_id,snapshot_type',
        );
      }
    } catch (e) {
      throw Exception('Failed to take snapshot: $e');
    }
  }

  Future<void> recordSale({
    required String shiftId,
    required String venueId,
    required String itemId,
    required String itemName,
    required double quantity,
    required double price,
    required String unit,
  }) async {
    try {
      await _supabase.from('shift_sales').insert({
        'shift_id': shiftId,
        'venue_id': venueId,
        'inventory_item_id': itemId,
        'item_name': itemName,
        'quantity': quantity,
        'price': price,
        'unit': unit,
      });
    } catch (e) {
      throw Exception('Failed to record sale: $e');
    }
  }

  /// Manager-only (RPC). Returns new expected revenue for the shift (sales + adjustments).
  Future<double> applyShiftSaleAdjustment({
    required String shiftId,
    required String venueId,
    required String inventoryItemId,
    required String itemName,
    required double deltaQuantity,
    required double price,
    required String unit,
    String? reason,
  }) async {
    try {
      final response = await _supabase.rpc(
        'apply_shift_sale_adjustment',
        params: {
          'p_shift_id': shiftId,
          'p_venue_id': venueId,
          'p_inventory_item_id': inventoryItemId,
          'p_item_name': itemName,
          'p_delta_quantity': deltaQuantity,
          'p_price': price,
          'p_unit': unit,
          'p_reason': reason,
        },
      );
      if (response == null) {
        throw Exception('No response from apply_shift_sale_adjustment');
      }
      return (response as num).toDouble();
    } catch (e) {
      throw Exception('Failed to apply sale adjustment: $e');
    }
  }

  /// Start-of-shift snapshot quantity for one bar sellable row (null if none).
  Future<double?> getShiftStartSnapshotQuantity({
    required String shiftId,
    required String inventoryItemId,
  }) async {
    try {
      final row = await _supabase
          .from('shift_inventory_snapshots')
          .select('quantity')
          .eq('shift_id', shiftId)
          .eq('inventory_item_id', inventoryItemId)
          .eq('snapshot_type', 'start')
          .maybeSingle();
      if (row == null) return null;
      return (row['quantity'] as num).toDouble();
    } catch (e) {
      throw Exception('Failed to load start snapshot: $e');
    }
  }

  /// Manager-only (RPC): correct wrong opening count for an active shift.
  Future<void> updateShiftStartSnapshot({
    required String shiftId,
    required String venueId,
    required String inventoryItemId,
    required double newQuantity,
    String? reason,
  }) async {
    try {
      await _supabase.rpc(
        'update_shift_start_snapshot',
        params: {
          'p_shift_id': shiftId,
          'p_venue_id': venueId,
          'p_inventory_item_id': inventoryItemId,
          'p_new_quantity': newQuantity,
          'p_reason': reason,
        },
      );
    } catch (e) {
      throw Exception('Failed to update start snapshot: $e');
    }
  }

  Future<Shift> getShiftById(String shiftId) async {
    try {
      final response =
          await _supabase.from('shifts').select().eq('id', shiftId).single();
      return Shift.fromJson(response);
    } catch (e) {
      throw Exception('Failed to load shift: $e');
    }
  }

  static String _shiftSaleAggregateKey(
    String inventoryItemId,
    String itemName,
    double price,
  ) =>
      '$inventoryItemId\u001F$itemName\u001F$price';

  Future<double> _calculateExpectedMoney(String shiftId) async {
    try {
      final sales = await _supabase
          .from('shift_sales')
          .select()
          .eq('shift_id', shiftId);

      double expectedMoney = 0;
      for (final sale in sales as List) {
        final qty = (sale['quantity'] as num).toDouble();
        final price = (sale['price'] as num).toDouble();
        expectedMoney += qty * price;
      }

      final adjustments = await _shiftSaleAdjustmentsRows(shiftId);

      for (final row in adjustments) {
        final dq = (row['delta_quantity'] as num).toDouble();
        final price = (row['price'] as num).toDouble();
        expectedMoney += dq * price;
      }

      return expectedMoney;
    } catch (e) {
      throw Exception('Failed to calculate expected money: $e');
    }
  }

  Future<double> _calculateCost(String shiftId) async {
    try {
      final entries = await _supabase
          .from('shift_costs')
          .select('amount')
          .eq('shift_id', shiftId);

      double total = 0;
      for (final entry in entries) {
        total += (entry['amount'] as num).toDouble();
      }
      return total;
    } catch (e) {
      throw Exception('Failed to calculate cost: $e');
    }
  }

  Future<List<Map<String, dynamic>>> getMenuItems(String venueId) async {
    try {
      final response = await _supabase
          .from('inventory_items')
          .select()
          .eq('venue_id', venueId)
          .eq('active', true)
          .eq('inventory_type', 'recipe')
          .order('name', ascending: true);

      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      throw Exception('Failed to fetch menu items: $e');
    }
  }

  Future<Map<String, double>> getShiftMenuSalesTotals(String shiftId) async {
    try {
      final sales = await _supabase
          .from('shift_sales')
          .select()
          .eq('shift_id', shiftId);

      final Map<String, double> totals = {};
      for (final sale in sales as List) {
        final itemId = sale['inventory_item_id'] as String;
        final qty = (sale['quantity'] as num).toDouble();
        totals[itemId] = (totals[itemId] ?? 0) + qty;
      }

      final adjustments = await _shiftSaleAdjustmentsRows(shiftId);

      for (final row in adjustments) {
        final itemId = row['inventory_item_id'] as String;
        final dq = (row['delta_quantity'] as num).toDouble();
        totals[itemId] = (totals[itemId] ?? 0) + dq;
      }

      return totals;
    } catch (e) {
      throw Exception('Failed to fetch menu sales totals: $e');
    }
  }

  Future<List<Shift>> getShiftHistory(String venueId, {int limit = 20}) async {
    try {
      final response = await _supabase
          .from('shifts')
          .select()
          .eq('venue_id', venueId)
          .eq('status', 'completed')
          .order('end_time', ascending: false)
          .limit(limit);

      return (response as List).map((json) => Shift.fromJson(json)).toList();
    } catch (e) {
      throw Exception('Failed to get shift history: $e');
    }
  }

  Future<void> deleteShift(String shiftId) async {
    try {
      await _supabase.from('shifts').delete().eq('id', shiftId);
    } catch (e) {
      throw Exception('Failed to delete shift: $e');
    }
  }

  Future<List<Map<String, dynamic>>> getShiftSalesDetail(String shiftId) async {
    try {
      final sales = await _supabase
          .from('shift_sales')
          .select()
          .eq('shift_id', shiftId);

      final Map<String, Map<String, dynamic>> aggregated = {};
      for (final sale in sales as List) {
        final itemId = sale['inventory_item_id'] as String;
        final itemName = sale['item_name'] as String? ?? 'Unknown';
        final qty = (sale['quantity'] as num).toDouble();
        final price = (sale['price'] as num).toDouble();
        final unit = sale['unit'] as String? ?? 'unit';
        final key = _shiftSaleAggregateKey(itemId, itemName, price);

        if (aggregated.containsKey(key)) {
          aggregated[key]!['sold'] =
              (aggregated[key]!['sold'] as double) + qty;
          aggregated[key]!['revenue'] =
              (aggregated[key]!['revenue'] as double) + (qty * price);
        } else {
          aggregated[key] = {
            'inventory_item_id': itemId,
            'item_name': itemName,
            'unit': unit,
            'sold': qty,
            'price': price,
            'revenue': qty * price,
          };
        }
      }

      final adjustments = await _shiftSaleAdjustmentsRows(shiftId);

      for (final row in adjustments) {
        final itemId = row['inventory_item_id'] as String;
        final itemName = row['item_name'] as String? ?? 'Unknown';
        final price = (row['price'] as num).toDouble();
        final unit = row['unit'] as String? ?? 'unit';
        final dq = (row['delta_quantity'] as num).toDouble();
        final key = _shiftSaleAggregateKey(itemId, itemName, price);

        if (aggregated.containsKey(key)) {
          aggregated[key]!['sold'] =
              (aggregated[key]!['sold'] as double) + dq;
          aggregated[key]!['revenue'] =
              (aggregated[key]!['revenue'] as double) + (dq * price);
        } else {
          aggregated[key] = {
            'inventory_item_id': itemId,
            'item_name': itemName,
            'unit': unit,
            'sold': dq,
            'price': price,
            'revenue': dq * price,
          };
        }
      }

      return aggregated.values.toList();
    } catch (e) {
      throw Exception('Failed to get shift sales detail: $e');
    }
  }
}
