import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../models/shift.dart';
import '../../models/shift_cost_entry.dart';
import '../../services/shift_service.dart';
import 'shift_state.dart';

class ShiftCubit extends Cubit<ShiftState> {
  final ShiftService _shiftService = ShiftService();

  RealtimeChannel? _realtimeChannel;
  String? _venueId;
  bool _holdEndedScreen = false;

  ShiftCubit() : super(ShiftInitial());

  /// One-time initialization per venue: loads current state and starts realtime listener.
  Future<void> initialize(String venueId) async {
    _venueId = venueId;
    await loadShiftStatus(venueId);
    _subscribeToRealtime(venueId);
  }

  Future<void> loadShiftStatus(String venueId) async {
    await _syncFromServer(venueId, silent: false);
  }

  /// After app returns to foreground: catch up from API without loading flicker,
  /// then recreate the Supabase Realtime channel (socket may have died in background).
  Future<void> onAppResumed(String venueId) async {
    await _syncFromServer(venueId, silent: true);
    _subscribeToRealtime(venueId);
  }

  Future<void> _syncFromServer(String venueId, {required bool silent}) async {
    try {
      // Keep ShiftEnded visible until user explicitly acknowledges it.
      if (silent && _holdEndedScreen && state is ShiftEnded) {
        return;
      }

      if (!silent) {
        emit(ShiftLoading());
      }

      final activeShift = await _shiftService.getActiveShift(venueId);
      if (activeShift != null) {
        emit(ShiftActive(activeShift));
      } else {
        final history = await _shiftService.getShiftHistory(venueId);
        emit(ShiftNoActive(history: history));
      }
    } catch (e) {
      if (!silent) {
        emit(ShiftError('Failed to load shift status: ${e.toString()}'));
      }
    }
  }

  void _subscribeToRealtime(String venueId) {
    final supabase = Supabase.instance.client;

    // Tear down any existing subscription for a previous venue.
    if (_realtimeChannel != null) {
      supabase.removeChannel(_realtimeChannel!);
      _realtimeChannel = null;
    }

    _realtimeChannel = supabase
        .channel('shifts-venue-$venueId')
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'shifts',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'venue_id',
          value: venueId,
        ),
        callback: (payload) async {
          if (isClosed) return;
          final id = _venueId;
          if (id == null) return;
          await _syncFromServer(id, silent: true);
        },
      )
      ..subscribe();
  }

  Future<void> startShift({
    required String venueId,
    required double startingMoney,
    required String userId,
    required String userName,
  }) async {
    try {
      _holdEndedScreen = false;
      emit(ShiftLoading());

      final shift = await _shiftService.startShift(
        venueId: venueId,
        startingMoney: startingMoney,
        userId: userId,
        userName: userName,
      );

      emit(ShiftActive(shift));
    } catch (e) {
      emit(ShiftError('Failed to start shift: ${e.toString()}'));
    }
  }

  Future<void> endShift({
    required String shiftId,
    required String venueId,
    required double totalMoney,
  }) async {
    try {
      final currentState = state;
      if (currentState is ShiftActive) {
        emit(ShiftEnding(currentState.shift));
      } else {
        emit(ShiftLoading());
      }

      final shift = await _shiftService.endShift(
        shiftId: shiftId,
        venueId: venueId,
        totalMoney: totalMoney,
      );

      final itemDetails = await _shiftService.getShiftSalesDetail(shiftId);
      final costEntries = await getCostEntries(shiftId);

      _holdEndedScreen = true;
      emit(ShiftEnded(shift, itemDetails, costEntries));
    } catch (e) {
      emit(ShiftError('Failed to end shift: ${e.toString()}'));
    }
  }

  Future<void> recordSale({
    required String venueId,
    required String itemId,
    required String itemName,
    required double quantity,
    required double price,
    required String unit,
  }) async {
    if (state is! ShiftActive) return;
    final shift = (state as ShiftActive).shift;
    try {
      await _shiftService.recordSale(
        shiftId: shift.id,
        venueId: venueId,
        itemId: itemId,
        itemName: itemName,
        quantity: quantity,
        price: price,
        unit: unit,
      );
    } catch (e, stackTrace) {
      debugPrint('[ShiftCubit.recordSale] Failed: $e');
      debugPrint('[ShiftCubit.recordSale] Stack: $stackTrace');
      rethrow;
    }
  }

  /// Manager-only: append a sale correction row and refresh [shifts.expected_money]
  /// when the shift is already completed.
  Future<double> applyShiftSaleAdjustment({
    required String venueId,
    required String shiftId,
    required String inventoryItemId,
    required String itemName,
    required double deltaQuantity,
    required double price,
    required String unit,
    String? reason,
  }) {
    return _shiftService.applyShiftSaleAdjustment(
      shiftId: shiftId,
      venueId: venueId,
      inventoryItemId: inventoryItemId,
      itemName: itemName,
      deltaQuantity: deltaQuantity,
      price: price,
      unit: unit,
      reason: reason,
    );
  }

  Future<double?> getShiftStartSnapshotQuantity({
    required String shiftId,
    required String inventoryItemId,
  }) {
    return _shiftService.getShiftStartSnapshotQuantity(
      shiftId: shiftId,
      inventoryItemId: inventoryItemId,
    );
  }

  Future<void> updateShiftStartSnapshot({
    required String venueId,
    required String shiftId,
    required String inventoryItemId,
    required double newQuantity,
    String? reason,
  }) {
    return _shiftService.updateShiftStartSnapshot(
      shiftId: shiftId,
      venueId: venueId,
      inventoryItemId: inventoryItemId,
      newQuantity: newQuantity,
      reason: reason,
    );
  }

  Future<Shift> getShiftById(String shiftId) {
    return _shiftService.getShiftById(shiftId);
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
    return _shiftService.addCostEntry(
      shiftId: shiftId,
      venueId: venueId,
      type: type,
      amount: amount,
      description: description,
    );
  }

  Future<List<ShiftCostEntry>> getCostEntries(String shiftId) async {
    return _shiftService.getCostEntries(shiftId);
  }

  Future<void> deleteCostEntry(String entryId) async {
    return _shiftService.deleteCostEntry(entryId);
  }

  Future<double> addForgottenShiftCost({
    required String shiftId,
    required String venueId,
    required String type,
    required double amount,
    String? description,
  }) {
    return _shiftService.addForgottenShiftCost(
      shiftId: shiftId,
      venueId: venueId,
      type: type,
      amount: amount,
      description: description,
    );
  }

  /// Manager-only: update a cost entry on a completed shift and refresh ended summary.
  Future<void> updateCompletedShiftCostEntry({
    required String shiftId,
    required String venueId,
    required String entryId,
    required double amount,
    String? description,
  }) async {
    await _shiftService.updateForgottenShiftCost(
      shiftId: shiftId,
      venueId: venueId,
      entryId: entryId,
      amount: amount,
      description: description,
    );
    await refreshShiftEndedSummary(shiftId);
  }

  /// Manager-only: delete a cost entry on a completed shift and refresh ended summary.
  Future<void> deleteCompletedShiftCostEntry({
    required String shiftId,
    required String venueId,
    required String entryId,
  }) async {
    await _shiftService.deleteForgottenShiftCost(
      shiftId: shiftId,
      venueId: venueId,
      entryId: entryId,
    );
    await refreshShiftEndedSummary(shiftId);
  }

  // ---------------------------------------------------------------------------

  Future<List<Map<String, dynamic>>> getMenuItems(String venueId) async {
    return _shiftService.getMenuItems(venueId);
  }

  Future<List<Shift>> getShiftHistory(String venueId, {int limit = 20}) {
    return _shiftService.getShiftHistory(venueId, limit: limit);
  }

  Future<void> deleteCompletedShift(String shiftId, String venueId) async {
    final currentState = state;
    if (currentState is ShiftNoActive) {
      final updatedHistory =
          currentState.history.where((s) => s.id != shiftId).toList();
      emit(ShiftNoActive(history: updatedHistory));
    }

    try {
      await _shiftService.deleteShift(shiftId);
    } catch (e) {
      await loadShiftStatus(venueId);
      rethrow;
    }
  }

  Future<Map<String, double>> getShiftMenuSalesTotals(String shiftId) async {
    return _shiftService.getShiftMenuSalesTotals(shiftId);
  }

  void resetToNoActive(String venueId) {
    _holdEndedScreen = false;
    loadShiftStatus(venueId);
  }

  /// Reload shift row + line items after a manager sale correction (same [ShiftEnded] screen).
  Future<void> refreshShiftEndedSummary(String shiftId) async {
    if (state is! ShiftEnded) return;
    try {
      final shift = await _shiftService.getShiftById(shiftId);
      final itemDetails = await _shiftService.getShiftSalesDetail(shiftId);
      final costEntries = await _shiftService.getCostEntries(shiftId);
      emit(ShiftEnded(shift, itemDetails, costEntries));
    } catch (e, st) {
      debugPrint('[ShiftCubit.refreshShiftEndedSummary] $e');
      debugPrint('[ShiftCubit.refreshShiftEndedSummary] $st');
    }
  }

  Future<List<Map<String, dynamic>>> getShiftSalesDetail(String shiftId) async {
    return _shiftService.getShiftSalesDetail(shiftId);
  }

  Future<List<Map<String, String>>> getVenueMembersForClosePicker(
      String venueId) async {
    return _shiftService.getVenueMembersForClosePicker(venueId);
  }

  Future<void> setShiftCloseAllowedUser({
    required String venueId,
    required String shiftId,
    String? userId,
    String? userName,
  }) async {
    try {
      final shift = await _shiftService.updateShiftCloseAllowedUser(
        shiftId: shiftId,
        venueId: venueId,
        userId: userId,
        userName: userName,
      );
      if (state is ShiftActive && (state as ShiftActive).shift.id == shiftId) {
        emit(ShiftActive(shift));
      }
    } catch (e) {
      emit(ShiftError('Failed to set who can close shift: ${e.toString()}'));
    }
  }

  Future<void> updateStartingMoney({
    required String venueId,
    required String shiftId,
    required double startingMoney,
    required String userName,
  }) async {
    try {
      final shift = await _shiftService.updateStartingMoney(
        shiftId: shiftId,
        venueId: venueId,
        startingMoney: startingMoney,
        userName: userName,
      );
      if (state is ShiftActive && (state as ShiftActive).shift.id == shiftId) {
        emit(ShiftActive(shift));
      }
    } catch (e) {
      emit(ShiftError('Failed to update starting money: ${e.toString()}'));
    }
  }

  /// Manager-only: change `starting_money` (početni novac) on a completed shift,
  /// then refresh the currently shown ended-shift summary (if any).
  Future<void> updateCompletedShiftStartingMoney({
    required String venueId,
    required String shiftId,
    required double startingMoney,
    String? userName,
  }) async {
    await _shiftService.updateStartingMoneyForCompletedShift(
      shiftId: shiftId,
      venueId: venueId,
      startingMoney: startingMoney,
      userName: userName,
    );

    await refreshShiftEndedSummary(shiftId);
  }

  /// Manager-only: change `total_money` (stvarna gotovina) on a completed shift,
  /// then refresh the currently shown ended-shift summary (if any).
  Future<void> updateCompletedShiftTotalMoney({
    required String venueId,
    required String shiftId,
    required double totalMoney,
    String? userName,
  }) async {
    await _shiftService.updateTotalMoneyForCompletedShift(
      shiftId: shiftId,
      venueId: venueId,
      totalMoney: totalMoney,
      userName: userName,
    );

    await refreshShiftEndedSummary(shiftId);
  }

  @override
  Future<void> close() async {
    final supabase = Supabase.instance.client;
    if (_realtimeChannel != null) {
      supabase.removeChannel(_realtimeChannel!);
      _realtimeChannel = null;
    }
    await super.close();
  }
}
