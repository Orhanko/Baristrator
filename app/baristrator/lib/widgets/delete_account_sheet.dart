import 'package:flutter/material.dart';

import '../services/account_service.dart';
import 'app_button.dart';
import 'app_modal_bottom_sheet.dart';
import 'app_text_field.dart';

/// Acknowledges a completed self-deletion, and blocks until the user dismisses
/// it.
///
/// A modal, not a snackbar: the caller tears the whole route stack down the
/// moment this returns, which destroys the [ScaffoldMessenger] a snackbar would
/// attach to — it would flash for a frame at best. Awaiting a dialog instead
/// guarantees the user actually saw the acknowledgement before the app drops
/// them on the login screen, which is the confirmation an irreversible action
/// (and an App Store reviewer) requires.
///
/// Call this BEFORE tearing down. Anchoring it to a route that is about to be
/// popped is what the snackbar got wrong.
Future<void> showAccountDeletedDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      return AlertDialog(
        // Without this the dialog falls through to Material 3's tinted surface,
        // which reads as pink against this theme. Every other dialog in the app
        // uses cardColor.
        backgroundColor: Theme.of(dialogContext).cardColor,
        title: const Text('Nalog obrisan'),
        content: const Text(
          'Vaš nalog i pripadajući podaci su trajno obrisani. '
          'Odjavljeni ste iz aplikacije.',
        ),
        actions: [
          AppButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            label: 'U redu',
            variant: AppButtonVariant.cancel,
            fullWidth: true,
          ),
        ],
      );
    },
  );
}

/// Confirmation sheet for permanently deleting the signed-in account.
///
/// A pure widget: it renders an already-loaded [preview] and reports success by
/// popping `true`. Signing out and routing to the login screen is the caller's
/// job, which keeps this testable without a Supabase session.
class DeleteAccountSheet extends StatefulWidget {
  const DeleteAccountSheet({
    super.key,
    required this.preview,
    required this.service,
  });

  final AccountDeletionPreview preview;
  final AccountService service;

  @override
  State<DeleteAccountSheet> createState() => _DeleteAccountSheetState();
}

class _DeleteAccountSheetState extends State<DeleteAccountSheet> {
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isDeleting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _confirmDelete() async {
    if (_isDeleting) return;

    final password = _passwordController.text;
    if (password.isEmpty) {
      setState(() => _errorMessage = 'Unesite lozinku.');
      return;
    }

    setState(() {
      _isDeleting = true;
      _errorMessage = null;
    });

    try {
      await widget.service.deleteOwnAccount(password);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isDeleting = false;
        _errorMessage =
            e.toString().replaceFirst(RegExp(r'^Exception:?\s*'), '');
      });
    }
  }

  String get _consequenceText {
    if (!widget.preview.cascadesVenue) {
      return 'Vaš nalog i vaši zapisi bit će trajno obrisani. '
          'Ova radnja se ne može poništiti.';
    }

    final venues = widget.preview.venues;
    if (venues.isEmpty) {
      return 'Vi ste jedini menadžer. Brisanjem naloga trajno se briše i '
          'ugostiteljski objekat sa svim podacima. '
          'Ova radnja se ne može poništiti.';
    }

    // `employeeCount` counts ACTIVE non-manager memberships only (see
    // account_deletion_classify). Former employees' records go with the venue
    // too, so the number is introduced as the active headcount and the former
    // staff named separately -- otherwise the sheet quotes a figure smaller
    // than what is actually destroyed. Same wording as POLITIKA-PRIVATNOSTI §9.
    final activeEmployees =
        venues.fold<int>(0, (sum, v) => sum + v.employeeCount);
    final employeeClause =
        'evidencije svih zaposlenika — aktivnih (trenutno ih je '
        '$activeEmployees) i bivših';

    if (venues.length == 1) {
      return 'Vi ste jedini menadžer objekta "${venues.first.name}". '
          'Brisanjem naloga trajno se brišu objekat, svi njegovi podaci i '
          '$employeeClause. '
          'Ova radnja se ne može poništiti.';
    }

    // More than one venue: name every one of them. Showing only the first
    // would hide venues that are just as irrecoverably destroyed.
    final names = venues.map((v) => '"${v.name}"').join(', ');
    return 'Vi ste jedini menadžer sljedećih objekata: $names. '
        'Brisanjem naloga trajno se brišu ti objekti, svi njihovi podaci i '
        '$employeeClause. '
        'Ova radnja se ne može poništiti.';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final blocker = widget.preview.blockerMessage;

    return PopScope(
      canPop: !_isDeleting,
      child: AppModalScrollBody(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(Icons.warning_amber_rounded,
                    color: theme.colorScheme.error, size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Obriši nalog',
                    style: theme.textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(_consequenceText, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 20),
            if (blocker != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  blocker,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: theme.colorScheme.onErrorContainer),
                ),
              ),
              const SizedBox(height: 20),
              AppButton(
                label: 'U redu',
                variant: AppButtonVariant.cancel,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ] else ...[
              Text(
                'Potvrdite svojom lozinkom:',
                style: theme.textTheme.bodyMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              AppTextField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                enabled: !_isDeleting,
                decoration: InputDecoration(
                  labelText: 'Lozinka',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    icon: Icon(_obscurePassword
                        ? Icons.visibility_off
                        : Icons.visibility),
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                  ),
                ),
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 8),
                Text(
                  _errorMessage!,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.error),
                ),
              ],
              const SizedBox(height: 20),
              AppButton(
                label: 'Obriši nalog',
                variant: AppButtonVariant.destructive,
                isLoading: _isDeleting,
                onPressed: _isDeleting ? null : _confirmDelete,
              ),
              const SizedBox(height: 8),
              AppButton(
                label: 'Odustani',
                variant: AppButtonVariant.cancel,
                onPressed:
                    _isDeleting ? null : () => Navigator.of(context).pop(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
