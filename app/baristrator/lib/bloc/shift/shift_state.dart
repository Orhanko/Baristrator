import 'package:equatable/equatable.dart';
import '../../models/shift.dart';
import '../../models/shift_cost_entry.dart';

abstract class ShiftState extends Equatable {
  const ShiftState();

  @override
  List<Object?> get props => [];
}

class ShiftInitial extends ShiftState {}

class ShiftLoading extends ShiftState {}

class ShiftNoActive extends ShiftState {
  final List<Shift> history;

  const ShiftNoActive({this.history = const []});

  @override
  List<Object?> get props => [history];
}

class ShiftActive extends ShiftState {
  final Shift shift;

  const ShiftActive(this.shift);

  @override
  List<Object?> get props => [shift];
}

class ShiftEnding extends ShiftState {
  final Shift shift;

  const ShiftEnding(this.shift);

  @override
  List<Object?> get props => [shift];
}

class ShiftEnded extends ShiftState {
  final Shift shift;
  final List<Map<String, dynamic>> itemDetails;
  final List<ShiftCostEntry> costEntries;

  const ShiftEnded(this.shift, this.itemDetails, this.costEntries);

  @override
  List<Object?> get props => [shift, itemDetails, costEntries];
}

class ShiftError extends ShiftState {
  final String message;

  const ShiftError(this.message);

  @override
  List<Object?> get props => [message];
}
