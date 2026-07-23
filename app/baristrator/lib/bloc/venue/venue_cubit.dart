import 'package:flutter_bloc/flutter_bloc.dart';
import '../../services/admin_service.dart';
import 'venue_state.dart';

class VenueCubit extends Cubit<VenueState> {
  final AdminService _adminService = AdminService();

  VenueCubit() : super(VenueInitial());

  Future<void> loadVenues() async {
    try {
      emit(VenueLoading());
      final venues = await _adminService.getVenues();
      emit(VenueLoaded(venues));
    } catch (e) {
      emit(VenueError('Failed to load venues: ${e.toString()}'));
    }
  }

  Future<void> createVenue({
    required String name,
    String? address,
    String? city,
    String? country,
  }) async {
    try {
      emit(VenueCreating());
      final venue = await _adminService.createVenue(
        name: name,
        address: address,
        city: city,
        country: country,
      );
      emit(VenueCreated(venue));
      // Reload venues after creation
      await loadVenues();
    } catch (e) {
      emit(VenueError('Failed to create venue: ${e.toString()}'));
    }
  }
}
