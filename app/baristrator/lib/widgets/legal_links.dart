import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// The two documents published on baristrator.ba. Google Play's User Data
/// policy requires a privacy policy link inside the app as well as in the
/// store listing, so these have to stay reachable from a screen the user can
/// return to — not only from the one-time first-login flow.
const privacyPolicyUrl = 'https://baristrator.ba/politika-privatnosti/';
const termsOfUseUrl = 'https://baristrator.ba/uslovi-koristenja/';

/// Injected by widget tests so they can assert the requested URL without
/// standing up the url_launcher platform channel.
typedef UrlOpener = Future<bool> Function(Uri url);

Future<bool> launchExternal(Uri url) =>
    launchUrl(url, mode: LaunchMode.externalApplication);

/// Links to the terms and the privacy policy, side by side.
class LegalLinks extends StatelessWidget {
  const LegalLinks({
    super.key,
    this.opener = launchExternal,
    this.alignment = WrapAlignment.center,
  });

  final UrlOpener opener;
  final WrapAlignment alignment;

  Future<void> _open(BuildContext context, String url) async {
    final messenger = ScaffoldMessenger.of(context);
    if (await opener(Uri.parse(url))) return;

    // A device with no browser still has to be told where the documents are,
    // otherwise the tap just looks broken.
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Nije moguće otvoriti stranicu. '
            'Dokumenti su dostupni na baristrator.ba'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: alignment,
      children: [
        TextButton(
          onPressed: () => _open(context, termsOfUseUrl),
          child: const Text(
            'Uslovi korištenja',
            style: TextStyle(decoration: TextDecoration.underline),
          ),
        ),
        TextButton(
          onPressed: () => _open(context, privacyPolicyUrl),
          child: const Text(
            'Politika privatnosti',
            style: TextStyle(decoration: TextDecoration.underline),
          ),
        ),
      ],
    );
  }
}

/// First-login gate: the user accepts the terms and confirms they have seen
/// the privacy policy. The two are worded differently on purpose — the terms
/// are a contract the user agrees to, while the privacy policy is information
/// we owe them and is not something they consent to.
class LegalAcknowledgement extends StatelessWidget {
  const LegalAcknowledgement({
    super.key,
    required this.value,
    required this.onChanged,
    this.opener = launchExternal,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final UrlOpener opener;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CheckboxListTile(
          value: value,
          onChanged: (accepted) => onChanged(accepted ?? false),
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: Text(
            'Prihvatam Uslove korištenja i potvrđujem da sam pročitao/la '
            'Politiku privatnosti.',
            style: theme.textTheme.bodySmall,
          ),
        ),
        LegalLinks(opener: opener, alignment: WrapAlignment.start),
      ],
    );
  }
}
