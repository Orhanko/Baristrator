import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/inventory_log.dart';
import '../models/inventory_item.dart';

class LogsService {
  final SupabaseClient _supabase = Supabase.instance.client;

  /// Get all logs for a venue, ordered by most recent first
  Future<List<InventoryLog>> getLogs(String venueId) async {
    try {
      final response = await _supabase
          .from('inventory_logs')
          .select()
          .eq('venue_id', venueId)
          .order('created_at', ascending: false);

      return (response as List)
          .map((json) => InventoryLog.fromJson(json))
          .toList();
    } catch (e) {
      throw Exception('Failed to fetch logs: $e');
    }
  }

  /// Create a log entry for adding stock
  Future<void> createAddLog({
    required String venueId,
    required String itemName,
    required double quantity,
    required String unit,
    required Location toLocation,
    String? employeeName,
    String? notes,
  }) async {
    try {
      await _supabase.from('inventory_logs').insert({
        'venue_id': venueId,
        'item_name': itemName,
        'quantity': quantity,
        'unit': unit,
        'action': 'add',
        'to_location': toLocation == Location.bar ? 'bar' : 'storage',
        'employee_name': employeeName,
        'notes': notes,
      });
    } catch (e) {
      throw Exception('Failed to create add log: $e');
    }
  }

  /// Create a log entry for removing stock
  Future<void> createRemoveLog({
    required String venueId,
    required String itemName,
    required double quantity,
    required String unit,
    required Location fromLocation,
    String? employeeName,
    String? notes,
  }) async {
    try {
      await _supabase.from('inventory_logs').insert({
        'venue_id': venueId,
        'item_name': itemName,
        'quantity': quantity,
        'unit': unit,
        'action': 'remove',
        'from_location': fromLocation == Location.bar ? 'bar' : 'storage',
        'employee_name': employeeName,
        'notes': notes,
      });
    } catch (e) {
      throw Exception('Failed to create remove log: $e');
    }
  }

  /// Create a log entry for manager stock correction (not a sale)
  Future<void> createCorrectionLog({
    required String venueId,
    required String itemName,
    required double quantity,
    required String unit,
    required Location fromLocation,
    String? employeeName,
    String? notes,
  }) async {
    try {
      await _supabase.from('inventory_logs').insert({
        'venue_id': venueId,
        'item_name': itemName,
        'quantity': quantity,
        'unit': unit,
        'action': 'correction',
        'from_location': fromLocation == Location.bar ? 'bar' : 'storage',
        'employee_name': employeeName,
        'notes': notes,
      });
    } catch (e) {
      throw Exception('Failed to create correction log: $e');
    }
  }

  /// Create a log entry for moving stock
  Future<void> createMoveLog({
    required String venueId,
    required String itemName,
    required double quantity,
    required String unit,
    required Location fromLocation,
    required Location toLocation,
    String? employeeName,
    String? notes,
  }) async {
    try {
      await _supabase.from('inventory_logs').insert({
        'venue_id': venueId,
        'item_name': itemName,
        'quantity': quantity,
        'unit': unit,
        'action': 'move',
        'from_location': fromLocation == Location.bar ? 'bar' : 'storage',
        'to_location': toLocation == Location.bar ? 'bar' : 'storage',
        'employee_name': employeeName,
        'notes': notes,
      });
    } catch (e) {
      throw Exception('Failed to create move log: $e');
    }
  }

  /// Delete a log entry
  Future<void> deleteLog(String logId) async {
    try {
      await _supabase
          .from('inventory_logs')
          .delete()
          .eq('id', logId);
    } catch (e) {
      throw Exception('Failed to delete log: $e');
    }
  }
}
