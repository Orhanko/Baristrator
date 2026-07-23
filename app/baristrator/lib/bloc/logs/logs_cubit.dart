import 'package:flutter_bloc/flutter_bloc.dart';
import '../../services/logs_service.dart';
import 'logs_state.dart';

class LogsCubit extends Cubit<LogsState> {
  final LogsService _logsService = LogsService();

  LogsCubit() : super(LogsInitial());

  Future<void> loadLogs(String venueId) async {
    try {
      emit(LogsLoading());
      final logs = await _logsService.getLogs(venueId);
      emit(LogsLoaded(logs));
    } catch (e) {
      emit(LogsError('Failed to load logs: ${e.toString()}'));
    }
  }

  Future<void> refreshLogs(String venueId) async {
    await loadLogs(venueId);
  }

  Future<void> deleteLog(String logId, String venueId) async {
    // Optimistically remove the log from the current state
    final currentState = state;
    if (currentState is LogsLoaded) {
      final updatedLogs = currentState.logs.where((log) => log.id != logId).toList();
      emit(LogsLoaded(updatedLogs));
    }

    try {
      await _logsService.deleteLog(logId);
    } catch (e) {
      // If deletion fails, reload to get the correct state
      await refreshLogs(venueId);
      emit(LogsError('Failed to delete log: ${e.toString()}'));
    }
  }
}
