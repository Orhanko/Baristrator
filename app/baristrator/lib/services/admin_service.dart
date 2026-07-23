import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/venue.dart';
import '../models/manager.dart';

class AdminService {
  final SupabaseClient _supabase = Supabase.instance.client;

  /// Create a new venue
  Future<Venue> createVenue({
    required String name,
    String? address,
    String? city,
    String? country,
  }) async {
    try {
      final response = await _supabase
          .from('venues')
          .insert({
            'name': name,
            'address': address,
            'city': city,
            'country': country,
            'active': true,
          })
          .select()
          .single();

      return Venue.fromJson(response);
    } catch (e) {
      throw Exception('Failed to create venue: $e');
    }
  }

  /// Update venue active state (enable/disable venue usage)
  Future<void> setVenueActive({
    required String venueId,
    required bool active,
  }) async {
    try {
      await _supabase.from('venues').update({'active': active}).eq('id', venueId);
    } catch (e) {
      throw Exception('Failed to update venue status: $e');
    }
  }

  /// Get all venues (system admin only)
  Future<List<Venue>> getVenues() async {
    try {
      final response = await _supabase
          .from('venues')
          .select()
          .order('created_at', ascending: false);

      return (response as List).map((json) => Venue.fromJson(json)).toList();
    } catch (e) {
      throw Exception('Failed to fetch venues: $e');
    }
  }

  /// Check if current user is system admin
  Future<bool> isSystemAdmin() async {
    try {
      print('AdminService: Checking if system admin...');
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) {
        print('AdminService: No current user');
        return false;
      }

      print('AdminService: Querying system_admins for user: $userId');
      final response = await _supabase
          .from('system_admins')
          .select('id')
          .eq('user_id', userId)
          .maybeSingle();

      final isAdmin = response != null;
      print('AdminService: Is admin: $isAdmin');
      return isAdmin;
    } catch (e) {
      print('AdminService: Error checking system admin: $e');
      return false;
    }
  }

  /// Create a new manager for a venue (system admin only)
  Future<Map<String, dynamic>> createManagerForVenue({
    required String email,
    required String password,
    required String fullName,
    required String venueId,
    String? phone,
  }) async {
    try {
      final session = _supabase.auth.currentSession;
      if (session == null) {
        throw Exception('Not logged in. Please sign in again.');
      }

      // Ensure we have a fresh access token before calling Edge Functions.
      await _supabase.auth.refreshSession();

      final response = await _supabase.functions.invoke(
        'create-venue-manager',
        body: {
          'email': email,
          'password': password,
          'full_name': fullName,
          'venue_id': venueId,
          'phone': phone,
        },
      );

      if (response.status != 200) {
        final error = response.data['error'] ?? 'Unknown error';
        throw Exception(error);
      }

      return response.data as Map<String, dynamic>;
    } catch (e) {
      throw Exception('Failed to create manager: $e');
    }
  }

  /// Assign existing user as manager to venue
  Future<void> assignManagerToVenue({
    required String userId,
    required String venueId,
  }) async {
    try {
      await _supabase.from('memberships').insert({
        'user_id': userId,
        'venue_id': venueId,
        'role': 'manager',
        'active': true,
        'invited_by': _supabase.auth.currentUser?.id,
      });
    } catch (e) {
      throw Exception('Failed to assign manager: $e');
    }
  }

  /// Get managers for a specific venue
  Future<List<Manager>> getVenueManagers(String venueId) async {
    try {
      final response = await _supabase
          .from('memberships')
          .select(
              'id, user_id, venue_id, role, active, created_at, phone, full_name, email')
          .eq('venue_id', venueId)
          .eq('role', 'manager')
          .order('created_at', ascending: false);

      final List<Manager> managers = [];

      for (var membership in response as List) {
        try {
          managers.add(Manager.fromJson(membership));
        } catch (e) {
          // Skip this manager if there's an issue parsing
          continue;
        }
      }

      return managers;
    } catch (e) {
      throw Exception('Failed to fetch venue managers: $e');
    }
  }

  /// Get employee memberships for a venue (id, user_id). Used when deleting
  /// the last manager to also log out and delete all employees.
  Future<List<Map<String, String>>> getVenueEmployeeMemberships(
      String venueId) async {
    try {
      final response = await _supabase
          .from('memberships')
          .select('id, user_id')
          .eq('venue_id', venueId)
          .eq('role', 'employee');

      return (response as List)
          .map((e) => {
                'id': e['id'] as String,
                'user_id': e['user_id'] as String,
              })
          .toList();
    } catch (e) {
      throw Exception('Failed to fetch venue employees: $e');
    }
  }

  /// Permanently delete a venue and all of its data and users (system admin only).
  /// This calls the delete-venue Edge Function which:
  /// - Sends logout signals to all users of the venue
  /// - Waits briefly so apps can show the "account deleted" dialog and log out
  /// - Deletes the venue and all tenant data (employees, shifts, inventory, logs...)
  /// - Deletes auth users that only belonged to this venue
  Future<void> deleteVenue(String venueId) async {
    try {
      final session = _supabase.auth.currentSession;
      if (session == null) {
        throw Exception('Niste prijavljeni. Molimo prijavite se ponovo.');
      }

      final response = await _supabase.functions.invoke(
        'delete-venue',
        body: {'venue_id': venueId},
      );

      if (response.status != 200) {
        final error = response.data['error'] ?? 'Unknown error';
        throw Exception(error);
      }
    } catch (e) {
      throw Exception('Failed to delete venue: $e');
    }
  }
}
