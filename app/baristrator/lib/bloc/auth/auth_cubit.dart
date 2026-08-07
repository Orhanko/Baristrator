import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;
import '../../services/admin_service.dart';
import '../../supabase_config.dart';
import '../../utils/user_facing_error.dart';
import 'auth_state.dart';

class AuthCubit extends Cubit<AuthState> {
  final SupabaseClient _supabase;
  final AdminService _adminService;
  final Duration _retryDelay;
  RealtimeChannel? _venueChannel;
  RealtimeChannel? _employeeLogoutChannel;
  /// Gotrue auth state stream (type name clashes with local [AuthState]).
  StreamSubscription? _authStateSubscription;

  /// [supabase] and [adminService] default to the app-wide instances; tests
  /// inject fakes to drive startup without a live backend. [retryDelay] exists
  /// so tests need not wait on the real pause between attempts.
  AuthCubit({
    SupabaseClient? supabase,
    AdminService? adminService,
    Duration retryDelay = const Duration(milliseconds: 400),
  })  : _supabase = supabase ?? Supabase.instance.client,
        _adminService = adminService ?? AdminService(),
        _retryDelay = retryDelay,
        super(AuthInitial()) {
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
    // Recovery is driven solely by the gotrue event: its stream is a
    // BehaviorSubject, so a deep link handled before this cubit subscribed is
    // still replayed to us. Deriving recovery from the session itself is wrong
    // — updateUser leaves the recovery-minted access token (and its
    // `amr: recovery` claim) in place, and supabase_flutter persists it, so a
    // completed reset would otherwise re-open this flow on every cold start.
    await Future<void>.delayed(Duration.zero);
    if (!isClosed && state is AuthPasswordRecovery) {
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

  /// [allowRetry] is false on the recursive call below, so one failed check is
  /// retried at most once. It is a parameter rather than a field so it cannot
  /// go stale and silently disable the retry later in the app's life.
  Future<void> _checkUserRole({bool allowRetry = true}) async {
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
        final mustChangePassword = _mustChangePassword(user);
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
        final mustChangePassword = _mustChangePassword(user);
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
      // We could not get an answer. Never read that as "no role": the session
      // is still good, so retry once and then let the user decide.
      if (allowRetry) {
        if (_isExpiredSessionError(e)) {
          // A refresh is what actually fixes this one.
          await _ensureValidSession();
        } else {
          await Future<void>.delayed(_retryDelay);
        }
        await _checkUserRole(allowRetry: false);
        return;
      }
      _emitLookupUnavailable();
    }
  }

  /// True when [e] means the access token is no longer good. Mirrors the
  /// mapping already used in `user_facing_error.dart`.
  static bool _isExpiredSessionError(Object e) {
    final text = e.toString().toLowerCase();
    return text.contains('jwt expired') ||
        text.contains('invalid jwt') ||
        text.contains('pgrst301');
  }

  /// Deliberately does not sign out: [_ensureValidSession] returns false on a
  /// dead network as readily as on a revoked session, so signing out here
  /// would recreate the very bug this replaced.
  void _emitLookupUnavailable() {
    if (isClosed) return;
    emit(const AuthConnectionError(
      'Nije moguće provjeriti vaš pristup. Provjerite internet vezu i pokušajte ponovo.',
    ));
  }

  /// Re-runs the role check after an [AuthConnectionError]. The session was
  /// never cleared, so this needs no credentials.
  Future<void> retryRoleCheck() async {
    if (isClosed) return;
    emit(AuthLoading());
    await _checkUserRole();
  }

  /// Returns `null` only when there is genuinely no manager membership.
  /// Query failures throw, so [_checkUserRole] can tell them apart — reading a
  /// thrown error as "not a manager" is what logged users out on a blip.
  Future<Map<String, dynamic>?> _getManagerInfo(String userId) async {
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
  }

  /// Returns `null` only when there is genuinely no employee membership.
  /// Query failures throw, so [_checkUserRole] can tell them apart.
  Future<Map<String, dynamic>?> _getEmployeeInfo(String userId) async {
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

  /// True while the user still owes a forced password change.
  ///
  /// app_metadata is authoritative because clients cannot write it; user_metadata
  /// is still consulted so accounts created before the app_metadata flag existed
  /// keep working. Reading both means clearing the writable copy no longer
  /// bypasses the requirement.
  static bool _mustChangePassword(User user) =>
      user.appMetadata['must_change_password'] == true ||
      user.userMetadata?['must_change_password'] == true;

  /// Called after user completes forced password change. Updates password, clears
  /// must_change_password flag, then signs back in to emit AuthAuthenticated.
  Future<void> completePasswordChange(String newPassword) async {
    final previousState = state is AuthMustChangePassword ? state as AuthMustChangePassword : null;
    // Read the address before the change: the session that carries it does not
    // survive the call below.
    final email = previousState?.user.email ?? _supabase.auth.currentUser?.email;

    try {
      emit(AuthLoading());
      // The password change and the flag clear happen together inside the Edge
      // Function. Doing it client-side cannot work any more: the authoritative
      // flag lives in app_metadata, which clients are not allowed to write.
      final response = await _supabase.functions.invoke(
        'complete-password-change',
        body: {'new_password': newPassword},
      );
      if (response.status != 200) {
        final data = response.data;
        throw Exception(
          data is Map && data['error'] is String
              ? data['error'] as String
              : 'Promjena lozinke nije uspjela',
        );
      }
    } catch (e) {
      // Nothing changed server-side: the old password still works, so put the
      // user back on the same screen to try again.
      print('AuthCubit: Error completing password change: $e');
      _emitPasswordChangeFailure(previousState, _authErrorMessage(e));
      return;
    }

    // Past this point the password HAS changed. Writing app_metadata forces the
    // Edge Function through the admin API, and an admin password update deletes
    // every session the user has — this one included. Refreshing here is what
    // used to fail with refresh_token_not_found: the token had already been
    // deleted by the very call that succeeded. Signing in again is the only way
    // back to a live session, and it returns the freshly cleared app_metadata,
    // so _checkUserRole routes onwards instead of looping back to this screen.
    try {
      if (email == null) {
        throw Exception('Nalog nema email adresu');
      }
      await _supabase.auth.signInWithPassword(
        email: email,
        password: newPassword,
      );
      await _checkUserRole();
    } catch (e) {
      print('AuthCubit: Password changed but sign-in failed: $e');
      try {
        await _supabase.auth.signOut();
      } catch (_) {
        // The server already dropped the session; clearing it locally is all
        // that is left, and signOut does that before it talks to the network.
      }
      if (!isClosed) {
        emit(const AuthError(
          'Lozinka je promijenjena. Prijavite se novom lozinkom.',
        ));
      }
    }
  }

  void _emitPasswordChangeFailure(
    AuthMustChangePassword? previousState,
    String message,
  ) {
    if (isClosed) return;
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

  /// Tears down after the user deleted their own account.
  ///
  /// Deliberately not [logout]: the auth user no longer exists server-side, so
  /// a normal `signOut()` round-trip can fail and would leave the user stranded
  /// on a dead session behind a "Logout failed" error. A local sign-out is
  /// enough — there is no server session left to revoke.
  Future<void> completeSelfDeletion() async {
    await _venueChannel?.unsubscribe();
    _venueChannel = null;
    await _employeeLogoutChannel?.unsubscribe();
    _employeeLogoutChannel = null;
    try {
      await _supabase.auth.signOut(scope: SignOutScope.local);
    } catch (_) {
      // Already gone server-side; clearing local state is what matters.
    }
    emit(AuthUnauthenticated());
  }

  /// Clears any AuthError state to AuthUnauthenticated. Use after showing an
  /// error message on the login screen so the message is not shown again on rebuild.
  void clearError() {
    if (state is AuthError) {
      emit(AuthUnauthenticated());
    }
  }
}
