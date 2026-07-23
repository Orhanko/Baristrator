import '../bloc/inventory/inventory_cubit.dart';
import '../bloc/inventory/inventory_state.dart';
import '../models/inventory_item.dart';
import 'inventory_unit.dart';
import 'user_facing_error.dart';
import 'package:intl/intl.dart';

String _formatShiftDate(DateTime start) =>
    DateFormat('dd.MM.yyyy').format(start.toLocal());

String _formatShiftStartTime(DateTime start) =>
    DateFormat('HH:mm').format(start.toLocal());

/// Inventory quantity change (positive = add stock, negative = remove) that
/// matches a [saleQuantityDelta] on the shift sale line (servings for liquids,
/// [InventoryItem.unit] counts for non-liquids). Null if units cannot be mapped.
double? inventoryDeltaForShiftSaleAdjustment({
  required InventoryItem item,
  required double saleQuantityDelta,
  required String saleUnit,
}) {
  if (saleQuantityDelta.abs() < 1e-12) return 0;
  if (item.isLiquidSellable) {
    for (final o in item.servingOptions.where((o) => o.active)) {
      if (o.label == saleUnit && o.servingSize > 0) {
        return -saleQuantityDelta * o.servingSize;
      }
    }
    return null;
  }
  if (saleUnit != item.unit) return null;
  return -saleQuantityDelta;
}

/// Validates loaded inventory and stock levels for syncing zalihe after a sale
/// correction. [blocksSaleAdjustment] is true only when there is not enough
/// stock to apply the correction (sale adjustment must not proceed).
({String? error, double invDelta, bool blocksSaleAdjustment})
    precheckInventorySyncForSaleCorrection({
  required InventoryCubit invCubit,
  required String inventoryItemId,
  required double saleQuantityDelta,
  required String saleUnit,
}) {
  if (saleQuantityDelta.abs() < 1e-12) {
    return (error: null, invDelta: 0.0, blocksSaleAdjustment: false);
  }
  final state = invCubit.state;
  if (state is! InventoryLoaded) {
    return (
      error: 'Inventar nije učitan. Osvježite pa pokušajte ponovo.',
      invDelta: 0.0,
      blocksSaleAdjustment: false,
    );
  }
  InventoryItem? item;
  for (final i in state.items) {
    if (i.id == inventoryItemId) {
      item = i;
      break;
    }
  }
  if (item == null) {
    return (
      error: 'Artikl nije u učitanom inventaru — zalihe se ne mogu prilagoditi.',
      invDelta: 0.0,
      blocksSaleAdjustment: false,
    );
  }
  // Menu items (priprema po narudžbi) have no tracked stock — revenue only.
  if (item.inventoryType == InventoryType.recipe) {
    return (error: null, invDelta: 0.0, blocksSaleAdjustment: false);
  }
  final invDelta = inventoryDeltaForShiftSaleAdjustment(
    item: item,
    saleQuantityDelta: saleQuantityDelta,
    saleUnit: saleUnit,
  );
  if (invDelta == null) {
    return (
      error:
          'Jedinica prodaje ne odgovara zalihama — zalihe se ne mogu automatski prilagoditi.',
      invDelta: 0.0,
      blocksSaleAdjustment: false,
    );
  }
  if (invDelta < -1e-12 && item.quantity < -invDelta - 1e-9) {
    return (
      error:
          'Nema dovoljno zaliha (${item.quantity.toStringAsFixed(item.quantity % 1 == 0 ? 0 : 2)} ${inventoryUnitDisplayLabel(item.unit)}).',
      invDelta: 0.0,
      blocksSaleAdjustment: true,
    );
  }
  return (error: null, invDelta: invDelta, blocksSaleAdjustment: false);
}

/// Applies add/remove stock after a sale correction. Returns an error message on failure.
Future<String?> applyInventorySyncAfterSaleCorrection({
  required InventoryCubit invCubit,
  required String venueId,
  required String inventoryItemId,
  required double inventoryDelta,
  required String? employeeName,
  required String shiftId,
  DateTime? shiftStartTime,
  DateTime? shiftEndTime, // kept for compatibility; not used in notes
}) async {
  if (inventoryDelta.abs() < 1e-12) return null;
  final notes = shiftStartTime != null
      ? 'Ispravka prodaje - smjena ${_formatShiftDate(shiftStartTime)} (${_formatShiftStartTime(shiftStartTime)})'
      : 'Ispravka prodaje - smjena ${shiftId.length >= 8 ? shiftId.substring(0, 8) : shiftId}';
  try {
    if (inventoryDelta > 0) {
      await invCubit.addStock(
        itemId: inventoryItemId,
        quantity: inventoryDelta,
        venueId: venueId,
        employeeName: employeeName,
        notes: notes,
      );
    } else {
      await invCubit.removeStock(
        itemId: inventoryItemId,
        quantity: -inventoryDelta,
        venueId: venueId,
        employeeName: employeeName,
        notes: notes,
      );
    }
    return null;
  } catch (e) {
    return userFacingError(
      e,
      fallback: 'Zalihe nisu ažurirane.',
    );
  }
}
