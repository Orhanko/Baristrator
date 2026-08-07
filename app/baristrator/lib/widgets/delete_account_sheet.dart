import 'package:flutter/material.dart';

import '../services/account_service.dart';
import 'app_button.dart';
import 'app_modal_bottom_sheet.dart';
import 'app_text_field.dart';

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

    final venue =
        widget.preview.venues.isNotEmpty ? widget.preview.venues.first : null;
    if (venue == null) {
      return 'Vi ste jedini menadžer. Brisanjem naloga trajno se briše i '
          'ugostiteljski objekat sa svim podacima. '
          'Ova radnja se ne može poništiti.';
    }

    return 'Vi ste jedini menadžer objekta "${venue.name}". '
        'Brisanjem naloga trajno se brišu objekat, svi njegovi podaci i '
        '${venue.employeeCount} zaposlenika. '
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
