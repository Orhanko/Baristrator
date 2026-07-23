/// Maps technical exceptions to short Croatian user-facing text.
String userFacingError(
  Object e, {
  String fallback = 'Nešto nije u redu. Pokušajte ponovo.',
}) {
  final str = e.toString();

  final authMatch = RegExp(r'message:\s*([^,)]+)').firstMatch(str);
  if (authMatch != null) {
    final mapped = _mapKnownMessage(authMatch.group(1)!.trim());
    if (mapped != null) return mapped;
  }

  var cleaned = str
      .replaceFirst(RegExp(r'^Exception:?\s*'), '')
      .replaceFirst(RegExp(r'^Failed to [^:]+:\s*'), '');
  cleaned = cleaned.replaceFirst(RegExp(r'^Exception:?\s*'), '');

  final mapped = _mapKnownMessage(cleaned);
  if (mapped != null) return mapped;

  if (_looksLikeTechnicalError(cleaned)) {
    return fallback;
  }

  if (cleaned.isNotEmpty) return cleaned;
  return fallback;
}

String? _mapKnownMessage(String msg) {
  final lower = msg.toLowerCase();

  if (lower.contains('invalid login credentials')) {
    return 'Pogrešan email ili lozinka';
  }
  if (lower.contains('email not confirmed')) {
    return 'Email nije potvrđen. Provjerite pristiglu poštu.';
  }
  if (lower.contains('user already registered')) {
    return 'Korisnik s ovim emailom već postoji';
  }
  if (lower.contains('new password should be different from the old password')) {
    return 'Nova lozinka mora biti različita od stare';
  }
  if (lower.contains('jwt expired') || lower.contains('invalid jwt')) {
    return 'Sesija je istekla. Prijavite se ponovo.';
  }
  if (lower.contains('not enough stock') ||
      lower.contains('insufficient') && lower.contains('stock')) {
    return 'Nema dovoljno zaliha';
  }

  return null;
}

bool _looksLikeTechnicalError(String text) {
  if (text.length > 120) return true;
  const markers = [
    'PostgrestException',
    'AuthApiException',
    'ClientException',
    'SocketException',
    'HandshakeException',
    'statusCode:',
    'code:',
    'details:',
    'hint:',
  ];
  for (final marker in markers) {
    if (text.contains(marker)) return true;
  }
  return false;
}
