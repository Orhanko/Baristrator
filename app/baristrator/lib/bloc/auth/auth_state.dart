import 'package:equatable/equatable.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract class AuthState extends Equatable {
  const AuthState();

  @override
  List<Object?> get props => [];
}

class AuthInitial extends AuthState {}

class AuthLoading extends AuthState {}

class AuthAuthenticated extends AuthState {
  final User user;
  final bool isSystemAdmin;
  final bool isEmployee;
  final String? venueId;
  final String? venueName;
  final String? userName;

  const AuthAuthenticated({
    required this.user,
    required this.isSystemAdmin,
    this.isEmployee = false,
    this.venueId,
    this.venueName,
    this.userName,
  });

  @override
  List<Object?> get props => [user, isSystemAdmin, isEmployee, venueId, venueName, userName];
}

/// Emitted when user (manager/employee) must change password before using the app.
class AuthMustChangePassword extends AuthState {
  final User user;
  final bool isEmployee;
  final String venueId;
  final String venueName;
  final String? userName;
  /// Shown when password change failed (e.g. same as old password).
  final String? errorMessage;

  const AuthMustChangePassword({
    required this.user,
    required this.isEmployee,
    required this.venueId,
    required this.venueName,
    this.userName,
    this.errorMessage,
  });

  @override
  List<Object?> get props => [user, isEmployee, venueId, venueName, userName, errorMessage];
}

/// User opened the password-reset deep link; must set a new password via [AuthCubit.completePasswordRecovery].
class AuthPasswordRecovery extends AuthState {
  final User user;
  final String? errorMessage;

  /// Set while the new password is being saved. Kept on this state rather
  /// than emitting [AuthLoading], which would swap the recovery screen for a
  /// spinner and rebuild it — losing the typed passwords and the listener
  /// that reports the failure.
  final bool isSubmitting;

  const AuthPasswordRecovery({
    required this.user,
    this.errorMessage,
    this.isSubmitting = false,
  });

  @override
  List<Object?> get props => [user, errorMessage, isSubmitting];
}

class AuthUnauthenticated extends AuthState {}

class AuthError extends AuthState {
  final String message;

  const AuthError(this.message);

  @override
  List<Object?> get props => [message];
}

/// Emitted when the current user's account was deleted (e.g. by a manager).
/// UI should show the message in a dialog, then call logout.
class AuthAccountDeleted extends AuthState {
  final String message;

  const AuthAccountDeleted(this.message);

  @override
  List<Object?> get props => [message];
}

/// The app could not get an answer about the user's role. Deliberately
/// separate from [AuthError]: the session is kept, so the user retries instead
/// of signing in again.
class AuthConnectionError extends AuthState {
  final String message;

  const AuthConnectionError(this.message);

  @override
  List<Object?> get props => [message];
}
