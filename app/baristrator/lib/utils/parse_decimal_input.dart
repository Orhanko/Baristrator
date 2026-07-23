import 'package:flutter/services.dart';

/// Replaces ',' with '.' as the user types (locale keyboards often emit ',').
class DecimalSeparatorInputFormatter extends TextInputFormatter {
  const DecimalSeparatorInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final sanitized = newValue.text.replaceAll(',', '.');
    if (sanitized == newValue.text) {
      return newValue;
    }
    final diff = sanitized.length - newValue.text.length;
    var offset = newValue.selection.baseOffset;
    if (offset >= 0) {
      offset = (offset + diff).clamp(0, sanitized.length);
    }
    return TextEditingValue(
      text: sanitized,
      selection: TextSelection.collapsed(offset: offset),
      composing: TextRange.empty,
    );
  }
}

/// Parses decimal amounts from text fields where users may type ',' or '.'
/// as the decimal separator (iOS numeric keyboards follow locale).
double? tryParseDecimalInput(String? raw) {
  if (raw == null) return null;
  var s = raw.trim();
  if (s.isEmpty) return null;

  final hasComma = s.contains(',');
  final hasDot = s.contains('.');
  if (hasComma && !hasDot) {
    s = s.replaceAll(',', '.');
  } else if (hasComma && hasDot) {
    final lastComma = s.lastIndexOf(',');
    final lastDot = s.lastIndexOf('.');
    if (lastComma > lastDot) {
      // European style: 1.234,56
      s = s.replaceAll('.', '').replaceAll(',', '.');
    } else {
      // US style: 1,234.56
      s = s.replaceAll(',', '');
    }
  }

  return double.tryParse(s);
}

/// Like [tryParseDecimalInput] but throws [FormatException] when invalid.
double parseDecimalInput(String raw) {
  final v = tryParseDecimalInput(raw);
  if (v == null) {
    throw FormatException('Invalid decimal', raw);
  }
  return v;
}
