import 'package:supabase_flutter/supabase_flutter.dart';

/// One venue that would be destroyed along with the account.
class AccountDeletionVenue {
  const AccountDeletionVenue({
    required this.id,
    required this.name,
    required this.employeeCount,
  });

  final String id;
  final String name;
  final int employeeCount;

  factory AccountDeletionVenue.fromJson(Map<String, dynamic> json) {
    return AccountDeletionVenue(
      id: json['id'] as String,
      name: json['name'] as String? ?? 'Ugostiteljski objekat',
      employeeCount: (json['employee_count'] as num?)?.toInt() ?? 0,
    );
  }
}

/// What deleting the current account would do, and what currently prevents it.
class AccountDeletionPreview {
  const AccountDeletionPreview({
    required this.cascadesVenue,
    required this.venues,
    required this.blockerMessage,
  });

  /// True when the user is the last manager of at least one venue, so deleting
  /// their account also destroys the venue and its employees.
  final bool cascadesVenue;

  /// The venues that would be destroyed. Empty unless [cascadesVenue].
  final List<AccountDeletionVenue> venues;

  /// A ready-to-show Bosnian reason the account cannot be deleted right now,
  /// or null when nothing blocks it.
  final String? blockerMessage;

  bool get isBlocked => blockerMessage != null;
}

/// Maps a machine code from the delete-own-account Edge Function to Bosnian.
///
/// The server speaks in codes rather than sentences so the UI stays Bosnian
/// without the backend carrying translations. Unknown codes deliberately fall
/// back instead of surfacing raw English server text.
String accountDeletionErrorMessage(String? code, {String? detail}) {
  switch (code) {
    case 'invalid_password':
      return 'Lozinka nije tačna.';
    case 'active_shift_own':
      return 'Imate otvorenu smjenu. Zatvorite je prije brisanja naloga.';
    case 'active_shift_venue':
      final holder = detail?.trim();
      if (holder != null && holder.isNotEmpty && holder != 'Nepoznato') {
        return 'Smjena je trenutno otvorena ($holder). '
            'Mora biti zatvorena prije brisanja naloga.';
      }
      return 'Smjena je trenutno otvorena u vašem objektu. '
          'Mora biti zatvorena prije brisanja naloga.';
    case 'system_admin_forbidden':
      return 'Administratorski nalozi se ne mogu obrisati iz aplikacije.';
    case 'missing_password':
      return 'Unesite lozinku.';
    case 'unauthorized':
      return 'Sesija je istekla. Prijavite se ponovo.';
    default:
      return 'Nešto nije u redu. Pokušajte ponovo.';
  }
}

/// Coerces a dynamic value into a list of string-keyed maps, dropping any
/// element that isn't a map instead of throwing. Used to keep a malformed
/// list field (wrong type, or junk mixed with real entries) from crashing
/// the caller.
List<Map<String, dynamic>> _asMapList(dynamic value) {
  if (value is! List) return const [];
  return value
      .whereType<Map>()
      .map((e) => Map<String, dynamic>.from(e))
      .toList();
}

/// Parses the raw `account_deletion_preview` RPC payload into an
/// [AccountDeletionPreview]. Defensive on a null, wrongly-shaped, or partly
/// malformed response — a backend hiccup must never surface a raw Dart type
/// error (e.g. `type 'Null' is not a subtype of type 'Map'`) to the UI.
/// Exposed at the top level so this parsing can be exercised without a live
/// Supabase client.
AccountDeletionPreview parseAccountDeletionPreview(dynamic data) {
  final map =
      data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};

  final blockers = _asMapList(map['blockers']);
  final venues = _asMapList(map['venues']);

  return AccountDeletionPreview(
    cascadesVenue: map['mode'] == 'venue_cascade',
    venues: venues.map(AccountDeletionVenue.fromJson).toList(),
    blockerMessage: blockers.isEmpty
        ? null
        : accountDeletionErrorMessage(
            blockers.first['code'] as String?,
            detail: blockers.first['shift_holder'] as String?,
          ),
  );
}

/// Runs a Supabase network call and maps any failure — timeout,
/// `PostgrestException`, a dropped connection — to the generic Bosnian
/// fallback message, mirroring the try/catch wrapping `ManagerService` and
/// `AdminService` apply to their calls. Used for `deletionPreview()`'s
/// `rpc()` call, which throws `PostgrestException` on failure.
///
/// Deliberately NOT used for `deleteOwnAccount()`'s `functions.invoke()`
/// call: that call throws a `FunctionException` carrying the server's
/// specific error code on every non-2xx response, and this guard would
/// flatten it to the generic message before that code could be read. A
/// blanket catch-and-map guard must never sit between a call and a handler
/// that needs to inspect *what* was thrown. Exposed for testing.
Future<T> guardAccountNetworkCall<T>(Future<T> Function() call) async {
  try {
    return await call();
  } catch (e) {
    throw Exception(accountDeletionErrorMessage(null));
  }
}

class AccountService {
  AccountService({SupabaseClient? client})
      : _supabase = client ?? Supabase.instance.client;

  final SupabaseClient _supabase;

  /// Reads what deleting the current account would do. No password required.
  Future<AccountDeletionPreview> deletionPreview() async {
    final data = await guardAccountNetworkCall(
      () => _supabase.rpc('account_deletion_preview'),
    );
    return parseAccountDeletionPreview(data);
  }

  /// Permanently deletes the current account. On success the caller's session
  /// is dead — the caller must tear down and route to the login screen.
  ///
  /// `FunctionsClient.invoke` (functions_client 2.5.0, what this project
  /// resolves) returns a [FunctionResponse] only for a 2xx reply — any other
  /// status is thrown as a [FunctionException], never returned. So the
  /// server's error body is read off that exception, not off a response
  /// object. This call is deliberately *not* run through
  /// [guardAccountNetworkCall]: that guard would swallow the thrown
  /// [FunctionException] before the mapped Bosnian message below is built.
  Future<void> deleteOwnAccount(String password) async {
    try {
      await _supabase.functions.invoke(
        'delete-own-account',
        body: {'password': password},
      );
    } on FunctionException catch (e) {
      // `details` holds the decoded JSON body when the response was JSON,
      // and a plain string otherwise.
      final details = e.details;
      final map = details is Map
          ? Map<String, dynamic>.from(details)
          : const <String, dynamic>{};
      throw Exception(accountDeletionErrorMessage(
        map['code'] as String?,
        detail: map['detail'] as String?,
      ));
    } catch (_) {
      // Network failure, timeout, malformed response: generic Bosnian message.
      throw Exception(accountDeletionErrorMessage(null));
    }
  }
}
