import 'package:equatable/equatable.dart';
import '../../models/stock_warning_threshold.dart';

abstract class StockWarningState extends Equatable {
  const StockWarningState();

  @override
  List<Object?> get props => [];
}

class StockWarningInitial extends StockWarningState {}

class StockWarningLoading extends StockWarningState {}

class StockWarningLoaded extends StockWarningState {
  final Map<String, StockWarningThreshold> thresholds;

  const StockWarningLoaded(this.thresholds);

  @override
  List<Object?> get props => [thresholds];
}

class StockWarningError extends StockWarningState {
  final String message;

  const StockWarningError(this.message);

  @override
  List<Object?> get props => [message];
}
