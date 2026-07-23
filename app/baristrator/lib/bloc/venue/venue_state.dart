import 'package:equatable/equatable.dart';
import '../../models/venue.dart';

abstract class VenueState extends Equatable {
  const VenueState();

  @override
  List<Object?> get props => [];
}

class VenueInitial extends VenueState {}

class VenueLoading extends VenueState {}

class VenueLoaded extends VenueState {
  final List<Venue> venues;

  const VenueLoaded(this.venues);

  @override
  List<Object?> get props => [venues];
}

class VenueCreating extends VenueState {}

class VenueCreated extends VenueState {
  final Venue venue;

  const VenueCreated(this.venue);

  @override
  List<Object?> get props => [venue];
}

class VenueError extends VenueState {
  final String message;

  const VenueError(this.message);

  @override
  List<Object?> get props => [message];
}
