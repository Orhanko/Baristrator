import 'package:equatable/equatable.dart';
import '../../models/inventory_log.dart';

abstract class LogsState extends Equatable {
  const LogsState();

  @override
  List<Object?> get props => [];
}

class LogsInitial extends LogsState {}

class LogsLoading extends LogsState {}

class LogsLoaded extends LogsState {
  final List<InventoryLog> logs;

  const LogsLoaded(this.logs);

  @override
  List<Object?> get props => [logs];
}

class LogsError extends LogsState {
  final String message;

  const LogsError(this.message);

  @override
  List<Object?> get props => [message];
}
