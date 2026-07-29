import 'package:flutter/material.dart';

/// Blue palette for sale / start-snapshot correction sheets (light + dark).
class CorrectionSheetColors {
  const CorrectionSheetColors({
    required this.accent,
    required this.infoBackground,
    required this.infoBorder,
    required this.infoForeground,
    required this.highlightBorder,
    required this.highlightBackground,
    required this.highlightForeground,
  });

  final Color accent;
  final Color infoBackground;
  final Color infoBorder;
  final Color infoForeground;
  final Color highlightBorder;
  final Color highlightBackground;
  final Color highlightForeground;

  factory CorrectionSheetColors.of(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (isDark) {
      return const CorrectionSheetColors(
        accent: Color(0xFF90CAF9),
        infoBackground: Color(0xFF1A3D5C),
        infoBorder: Color(0xFF5BA3E8),
        infoForeground: Color(0xFFE3F2FD),
        highlightBorder: Color(0xFF64B5F6),
        highlightBackground: Color(0xFF234A6E),
        highlightForeground: Color(0xFFBBDEFB),
      );
    }

    return CorrectionSheetColors(
      accent: Colors.blue.shade700,
      infoBackground: Colors.blue.withValues(alpha: 0.12),
      infoBorder: Colors.blue.withValues(alpha: 0.45),
      infoForeground: Colors.blue.shade900,
      highlightBorder: Colors.blue.shade400,
      highlightBackground: Colors.blue.withValues(alpha: 0.14),
      highlightForeground: Colors.blue.shade800,
    );
  }
}

/// Per-row colours for the three corrections in the "Ispravi stanje" chooser.
///
/// The hues sit roughly 125° apart so no two rows read as the same colour —
/// the previous amber/orange pair was 2° apart — and each tint clears WCAG AA
/// (4.5:1) against its own theme's sheet background, which the old
/// `Colors.purple` did not on dark (2.6:1).
class CorrectionOptionPalette {
  const CorrectionOptionPalette({
    required this.stock,
    required this.sale,
    required this.startSnapshot,
  });

  /// Stock wrongly added to the bar.
  final Color stock;

  /// Sale recorded incorrectly during the shift.
  final Color sale;

  /// Opening quantity of the shift was wrong.
  final Color startSnapshot;

  factory CorrectionOptionPalette.of(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (isDark) {
      return const CorrectionOptionPalette(
        stock: Color(0xFFFFB74D),
        sale: Color(0xFF4DD0E1),
        startSnapshot: Color(0xFFCE93D8),
      );
    }

    return const CorrectionOptionPalette(
      stock: Color(0xFFBF360C),
      sale: Color(0xFF006064),
      startSnapshot: Color(0xFF7B1FA2),
    );
  }
}

/// Info banner using [CorrectionSheetColors] (readable in light and dark mode).
class CorrectionInfoBanner extends StatelessWidget {
  const CorrectionInfoBanner({
    super.key,
    required this.message,
  });

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = CorrectionSheetColors.of(context);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.infoBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.infoBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, color: colors.accent, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: colors.infoForeground,
                fontSize: 13,
                height: 1.4,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
