import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;
import '../../services/admin_service.dart';
import '../../supabase_config.dart';
import '../../utils/user_facing_error.dart';
import 'auth_state.dart';

class AuthCubit extends Cubit<AuthState> {
  final SupabaseClient _supabase = Supabase.instance.client;
  final AdminService _adminService = AdminService();
  RealtimeChannel? _venueChannel;
  RealtimeChannel? _employeeLogoutChannel;
  /// Gotrue auth state stream (type name clashes with local [AuthState]).
  StreamSubscription? _authStateSubscription;

  AuthCubit() : super(AuthInitial()) {
    _authStateSubscription =
        _supabase.auth.onAuthStateChange.listen((authState) {
      if (authState.event == AuthChangeEvent.passwordRecovery &&
          authState.session != null &&
          !isClosed) {
        emit(AuthPasswordRecovery(user: authState.session!.user));
      }
    });
    _initializeAuth();
  }

  @override
  Future<void> close() async {
    await _authStateSubscription?.cancel();
    _authStateSubscription = null;
    return super.close();
  }

  Future<void> _initializeAuth() async {
    print('AuthCubit: Initializing auth...'); // Debug
    final session = _supabase.auth.currentSession;
    print('AuthCubit: Current session: ${session?.user.id}'); // Debug

    if (session == null) {
      print('AuthCubit: No session, emitting unauthenticated'); // Debug
      emit(AuthUnauthenticated());
      return;
    }

    // If the app was previously pointed at a different Supabase project (e.g. local)
    // the persisted session token may be invalid for the current project. Validate
    // it once on startup so we don't hit "Invalid JWT" later on Edge Functions.
    // After backgrounding, the access token may be expired — refresh before signing out.
    final sessionValid = await _ensureValidSession();
    if (!sessionValid) {
      print('AuthCubit: Stored session is invalid, signing out'); // Debug
      await _supabase.auth.signOut();
      emit(AuthUnauthenticated());
      return;
    }

    // Allow passwordRecovery listener to emit before routing to dashboard.
    await Future<void>.delayed(Duration.zero);
    if (!isClosed && state is AuthPasswordRecovery) {
      return;
    }
    if (!isClosed &&
        _sessionIndicatesPasswordRecovery(_supabase.auth.currentSession)) {
      final u = _supabase.auth.currentUser;
      if (u != null) emit(AuthPasswordRecovery(user: u));
      return;
    }

    await _checkUserRole();
  }

  /// Returns `null` on success, or a user-visible error string.
  Future<String?> sendPasswordResetEmail(String email) async {
    try {
      await _supabase.auth.resetPasswordForEmail(
        email.trim(),
        redirectTo: kIsWeb ? null : SupabaseConfig.authRedirectUrl,
      );
      return null;
    } catch (e) {
      return _authErrorMessage(e);
    }
  }

  Future<void> login(String email, String password) async {
    try {
      print('AuthCubit: Starting login...'); // Debug
      emit(AuthLoading());

      print('AuthCubit: Calling Supabase auth...'); // Debug
      final response = await _supabase.auth.signInWithPassword(
        email: email,
        password: password,
      );

      print('AuthCubit: Response received, user: ${response.user?.id}'); // Debug

      if (response.user != null) {
        await _checkUserRole();
      } else {
        emit(const AuthError('Prijava nije uspjela. Pokušajte ponovo.'));
      }
    } catch (e) {
      print('AuthCubit: Login error: $e'); // Debug
      emit(AuthError(_loginErrorMessage(e)));
    }
  }

  Future<void> _checkUserRole() async {
    try {
      final user = _supabase.auth.currentUser;
      if (user == null) {
        print('AuthCubit: No user found');
        emit(AuthUnauthenticated());
        return;
      }

      print('AuthCubit: Checking role for user: ${user.id}');

      // Check if user is system admin
      print('AuthCubit: Checking if system admin...');
      final isAdmin = await _adminService.isSystemAdmin();
      print('AuthCubit: isSystemAdmin result: $isAdmin');
      
      if (isAdmin) {
        print('AuthCubit: User is system admin, authenticating...');
        final userName = user.userMetadata?['full_name'] as String? ?? user.email ?? 'Admin';
        _subscribeToEmployeeLogout(user.id);
        emit(AuthAuthenticated(
          user: user,
          isSystemAdmin: true,
          userName: userName,
        ));
        return;
      }

      // Check if user is a manager
      print('AuthCubit: Checking if manager...');
      final managerInfo = await _getManagerInfo(user.id);
      print('AuthCubit: Manager info: $managerInfo');
      if (managerInfo != null) {
        final venueActive = managerInfo['venue_active'] as bool? ?? true;
        if (!venueActive) {
          print('AuthCubit: Manager venue is inactive, logging out...');
          await logout();
          emit(const AuthError(
              'Pristup nije dozvoljen, obratite se administratoru sistema'));
          return;
        }
        print('AuthCubit: User is manager, authenticating...');
        final userName = user.userMetadata?['full_name'] as String? ?? user.email ?? 'Manager';
        final mustChangePassword = user.userMetadata?['must_change_password'] == true;
        if (mustChangePassword) {
          _subscribeToVenueChanges(managerInfo['venue_id']!);
          _subscribeToEmployeeLogout(user.id);
          emit(AuthMustChangePassword(
            user: user,
            isEmployee: false,
            venueId: managerInfo['venue_id']!,
            venueName: managerInfo['venue_name']!,
            userName: userName,
          ));
        } else {
          _subscribeToVenueChanges(managerInfo['venue_id']!);
          _subscribeToEmployeeLogout(user.id);
          emit(AuthAuthenticated(
            user: user,
            isSystemAdmin: false,
            isEmployee: false,
            venueId: managerInfo['venue_id'],
            venueName: managerInfo['venue_name'],
            userName: userName,
          ));
        }
        return;
      }

      // Check if user is an employee
      print('AuthCubit: Checking if employee...');
      final employeeInfo = await _getEmployeeInfo(user.id);
      print('AuthCubit: Employee info: $employeeInfo');
      if (employeeInfo != null) {
        final venueActive = employeeInfo['venue_active'] as bool? ?? true;
        if (!venueActive) {
          print('AuthCubit: Employee venue is inactive, logging out...');
          await logout();
          emit(const AuthError(
              'Pristup nije dozvoljen, obratite se administratoru sistema'));
          return;
        }
        print('AuthCubit: User is employee, authenticating...');
        // For employees, get name from membership record
        final userName = employeeInfo['employee_name'] ??
            user.userMetadata?['full_name'] as String? ??
            user.email ??
            'Employee';
        final mustChangePassword = user.userMetadata?['must_change_password'] == true;
        if (mustChangePassword) {
          _subscribeToVenueChanges(employeeInfo['venue_id']!);
          _subscribeToEmployeeLogout(user.id);
          emit(AuthMustChangePassword(
            user: user,
            isEmployee: true,
            venueId: employeeInfo['venue_id']!,
            venueName: employeeInfo['venue_name']!,
            userName: userName,
          ));
        } else {
          _subscribeToVenueChanges(employeeInfo['venue_id']!);
          _subscribeToEmployeeLogout(user.id);
          emit(AuthAuthenticated(
            user: user,
            isSystemAdmin: false,
            isEmployee: true,
            venueId: employeeInfo['venue_id'],
            venueName: employeeInfo['venue_name'],
            userName: userName,
          ));
        }
        return;
      }

      // User is neither admin, manager, nor employee
      print('AuthCubit: User has no valid role, logging out...');
      await logout();
      emit(const AuthError('Access denied: No valid role found'));
    } catch (e) {
      print('AuthCubit: Error checking user role: $e');
      emit(AuthError('Error checking user role: ${e.toString()}'));
    }
  }

  Future<Map<String, dynamic>?> _getManagerInfo(String userId) async {
    try {
      // Get manager membership
      final membershipResponse = await _supabase
          .from('memberships')
          .select('venue_id')
          .eq('user_id', userId)
          .eq('role', 'manager')
          .eq('active', true)
          .maybeSingle();

      if (membershipResponse == null) {
        return null;
      }

      final venueId = membershipResponse['venue_id'] as String;

      // Get venue info
      final venueResponse = await _supabase
          .from('venues')
          .select('name, active')
          .eq('id', venueId)
          .single();

      return <String, dynamic>{
        'venue_id': venueId,
        'venue_name': venueResponse['name'] as String,
        'venue_active': venueResponse['active'] as bool,
      };
    } catch (e) {
      print('Error fetching manager info: $e');
      return null;
    }
  }

  Future<Map<String, dynamic>?> _getEmployeeInfo(String userId) async {
    try {
      // Get employee membership
      final membershipResponse = await _supabase
          .from('memberships')
          .select('venue_id, employee_name')
          .eq('user_id', userId)
          .eq('role', 'employee')
          .eq('active', true)
          .maybeSingle();

      if (membershipResponse == null) {
        return null;
      }

      final venueId = membershipResponse['venue_id'] as String;
      final employeeName = membershipResponse['employee_name'] as String?;

      // Get venue info
      final venueResponse = await _supabase
          .from('venues')
          .select('name, active')
          .eq('id', venueId)
          .single();

      return <String, dynamic>{
        'venue_id': venueId,
        'venue_name': venueResponse['name'] as String,
        'venue_active': venueResponse['active'] as bool,
        if (employeeName != null) 'employee_name': employeeName,
      };
    } catch (e) {
      print('Error fetching employee info: $e');
      return null;
    }
  }

  void _subscribeToVenueChanges(String venueId) {
    // Clean up any previous subscription
    _venueChannel?.unsubscribe();
    _venueChannel = null;

    print('AuthCubit: Subscribing to venue changes for venue $venueId');

    _venueChannel = _supabase
        .channel('venue-$venueId')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'venues',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'id',
            value: venueId,
          ),
          callback: (payload) async {
            try {
              final newRow = payload.newRecord;
              final active = newRow['active'] as bool? ?? true;
              print(
                  'AuthCubit: Received venue update for $venueId, active=$active');
              if (!active) {
                emit(const AuthError(
                    'Pristup nije dozvoljen, obratite se administratoru sistema'));
              }
            } catch (e) {
              print('AuthCubit: Error handling venue realtime update: $e');
            }
          },
        )
        .subscribe();
  }

  /// Subscribe to employee_logout_signals INSERT (same idea as venue disable).
  /// Manager calls logout-employee → INSERT → client receives and shows dialog + logout.
  void _subscribeToEmployeeLogout(String userId) {
    _employeeLogoutChannel?.unsubscribe();
    _employeeLogoutChannel = null;

    _employeeLogoutChannel = _supabase
        .channel('employee-logout-$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'employee_logout_signals',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (_) {
            if (!isClosed) {
              emit(const AuthAccountDeleted('Vaš korisnički račun je obrisan.'));
            }
          },
        )
        .subscribe();
  }

  /// Called after user completes forced password change. Updates password, clears
  /// must_change_password flag, then re-checks role to emit AuthAuthenticated.
  Future<void> completePasswordChange(String newPassword) async {
    final previousState = state is AuthMustChangePassword ? state as AuthMustChangePassword : null;
    try {
      emit(AuthLoading());
      await _supabase.auth.updateUser(
        UserAttributes(
          password: newPassword,
          data: {'must_change_password': false},
        ),
      );
      await _checkUserRole();
    } catch (e) {
      print('AuthCubit: Error completing password change: $e');
      final message = _authErrorMessage(e);
      if (previousState != null) {
        emit(AuthMustChangePassword(
          user: previousState.user,
          isEmployee: previousState.isEmployee,
          venueId: previousState.venueId,
          venueName: previousState.venueName,
          userName: previousState.userName,
          errorMessage: message,
        ));
      } else {
        emit(AuthError(message));
      }
    }
  }

  Future<void> completePasswordRecovery(String newPassword) async {
    final previousState =
        state is AuthPasswordRecovery ? state as AuthPasswordRecovery : null;
    try {
      if (previousState != null) {
        emit(AuthPasswordRecovery(
          user: previousState.user,
          isSubmitting: true,
        ));
      } else {
        emit(AuthLoading());
      }
      await _supabase.auth.updateUser(
        UserAttributes(password: newPassword),
      );
      await _checkUserRole();
    } catch (e) {
      print('AuthCubit: Error completing password recovery: $e');
      final message = _authErrorMessage(e);
      if (previousState != null) {
        emit(AuthPasswordRecovery(
          user: previousState.user,
          errorMessage: message,
        ));
      } else {
        emit(AuthError(message));
      }
    }
  }

  static Map<String, dynamic>? _decodeJwtPayload(String jwt) {
    try {
      final parts = jwt.split('.');
      if (parts.length < 2) return null;
      var normalized = parts[1];
      final mod = normalized.length % 4;
      if (mod == 1) return null;
      if (mod == 2) {
        normalized += '==';
      } else if (mod == 3) {
        normalized += '=';
      }
      normalized = normalized.replaceAll('-', '+').replaceAll('_', '/');
      final jsonStr = utf8.decode(base64.decode(normalized));
      return jsonDecode(jsonStr) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  /// Recovery sessions include `amr` with `method: recovery` before the user sets a new password.
  static bool _sessionIndicatesPasswordRecovery(Session? session) {
    if (session == null) return false;
    final payload = _decodeJwtPayload(session.accessToken);
    final amr = payload?['amr'];
    if (amr is! List<dynamic>) return false;
    for (final e in amr) {
      if (e is Map && e['method'] == 'recovery') return true;
    }
    return false;
  }

  static String _loginErrorMessage(Object e) {
    return userFacingError(
      e,
      fallback: 'Prijava nije uspjela. Pokušajte ponovo.',
    );
  }

  static String _authErrorMessage(Object e) {
    return userFacingError(
      e,
      fallback: 'Greška pri promjeni lozinke. Pokušajte ponovo.',
    );
  }

  /// Refreshes the Supabase session when the app returns from background.
  Future<void> refreshSessionOnResume() async {
    if (_supabase.auth.currentSession == null) return;

    final sessionValid = await _ensureValidSession();
    if (!sessionValid) {
      if (!isClosed && _isLoggedInState(state)) {
        print('AuthCubit: Session invalid after resume, signing out'); // Debug
        await _supabase.auth.signOut();
        emit(AuthUnauthenticated());
      }
      return;
    }

    reconnectAuthRealtime();
  }

  /// Validates the current session, refreshing the access token when expired.
  Future<bool> _ensureValidSession() async {
    try {
      final res = await _supabase.auth.getUser();
      if (res.user != null) return true;
    } catch (e) {
      print('AuthCubit: getUser failed, trying refresh: $e'); // Debug
    }

    try {
      final res = await _supabase.auth.refreshSession();
      if (res.session != null) return true;
    } catch (e) {
      print('AuthCubit: refreshSession failed: $e'); // Debug
    }

    return false;
  }

  static bool _isLoggedInState(AuthState s) =>
      s is AuthAuthenticated ||
      s is AuthMustChangePassword ||
      s is AuthPasswordRecovery;

  /// Recreate venue / employee-logout Realtime channels after returning from background.
  void reconnectAuthRealtime() {
    final user = _supabase.auth.currentUser;
    if (user == null) return;

    final s = state;
    if (s is AuthAuthenticated) {
      if (s.isSystemAdmin) {
        _subscribeToEmployeeLogout(user.id);
        return;
      }
      final venueId = s.venueId;
      if (venueId != null) {
        _subscribeToVenueChanges(venueId);
      }
      _subscribeToEmployeeLogout(user.id);
      return;
    }
    if (s is AuthMustChangePassword) {
      _subscribeToVenueChanges(s.venueId);
      _subscribeToEmployeeLogout(user.id);
    }
  }

  Future<void> logout() async {
    try {
      await _venueChannel?.unsubscribe();
      _venueChannel = null;
      await _employeeLogoutChannel?.unsubscribe();
      _employeeLogoutChannel = null;
      await _supabase.auth.signOut();
      emit(AuthUnauthenticated());
    } catch (e) {
      emit(AuthError('Logout failed: ${e.toString()}'));
    }
  }

  /// Clears any AuthError state to AuthUnauthenticated. Use after showing an
  /// error message on the login screen so the message is not shown again on rebuild.
  void clearError() {
    if (state is AuthError) {
      emit(AuthUnauthenticated());
    }
  }
}
