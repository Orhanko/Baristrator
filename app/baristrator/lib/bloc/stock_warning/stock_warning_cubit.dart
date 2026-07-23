import 'package:flutter_bloc/flutter_bloc.dart';
import '../../models/stock_warning_threshold.dart';
import '../../services/manager_service.dart';
import 'stock_warning_state.dart';

class StockWarningCubit extends Cubit<StockWarningState> {
  final ManagerService _managerService = ManagerService();

  StockWarningCubit() : super(StockWarningInitial());

  Future<void> loadThresholds(String venueId) async {
    try {
      emit(StockWarningLoading());
      final thresholds =
          await _managerService.getStockWarningThresholds(venueId);
      final map = <String, StockWarningThreshold>{};
      for (final t in thresholds) {
        map[t.unit] = t;
      }
      emit(StockWarningLoaded(map));
    } catch (e) {
      emit(StockWarningLoaded(const {}));
    }
  }

  Future<void> upsertThreshold({
    required String venueId,
    required String unit,
    required double lowStockMin,
    required double lowStockMax,
  }) async {
    try {
      await _managerService.upsertStockWarningThreshold(
        venueId: venueId,
        unit: unit,
        lowStockMin: lowStockMin,
        lowStockMax: lowStockMax,
      );
      await loadThresholds(venueId);
    } catch (e) {
      emit(StockWarningError('Failed to save threshold: ${e.toString()}'));
    }
  }

  Map<String, StockWarningThreshold> get currentThresholds {
    if (state is StockWarningLoaded) {
      return (state as StockWarningLoaded).thresholds;
    }
    return const {};
  }
}
