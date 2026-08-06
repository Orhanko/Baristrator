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

class AccountService {
  AccountService({SupabaseClient? client})
      : _supabase = client ?? Supabase.instance.client;

  final SupabaseClient _supabase;

  /// Reads what deleting the current account would do. No password required.
  Future<AccountDeletionPreview> deletionPreview() async {
    final data = await _supabase.rpc('account_deletion_preview');
    final map = Map<String, dynamic>.from(data as Map);

    final blockers = (map['blockers'] as List? ?? const [])
        .map((b) => Map<String, dynamic>.from(b as Map))
        .toList();

    return AccountDeletionPreview(
      cascadesVenue: map['mode'] == 'venue_cascade',
      venues: (map['venues'] as List? ?? const [])
          .map((v) => AccountDeletionVenue.fromJson(
              Map<String, dynamic>.from(v as Map)))
          .toList(),
      blockerMessage: blockers.isEmpty
          ? null
          : accountDeletionErrorMessage(
              blockers.first['code'] as String?,
              detail: blockers.first['shift_holder'] as String?,
            ),
    );
  }

  /// Permanently deletes the current account. On success the caller's session
  /// is dead — the caller must tear down and route to the login screen.
  Future<void> deleteOwnAccount(String password) async {
    final response = await _supabase.functions.invoke(
      'delete-own-account',
      body: {'password': password},
    );

    if (response.status != 200) {
      final data = response.data;
      final map = data is Map ? Map<String, dynamic>.from(data) : const {};
      throw Exception(accountDeletionErrorMessage(
        map['code'] as String?,
        detail: map['detail'] as String?,
      ));
    }
  }
}
