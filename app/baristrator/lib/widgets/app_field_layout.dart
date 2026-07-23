import 'package:flutter/material.dart';

/// Shared metrics for [AppTextField] and [AppPicker] so leading icons and
/// text line up. Material 3 [InputDecorator] uses 4px between prefix and
/// input (`prefixToInputGap`); we pad inside the prefix so 8 + 4 == [iconToTextGap].
abstract final class AppFieldLayout {
  AppFieldLayout._();

  static const double radius = 12;

  static const EdgeInsets padding =
      EdgeInsets.symmetric(horizontal: 16, vertical: 14);

  static const double iconSize = 22;

  /// Inset from the inner field edge to the leading icon (matches container
  /// padding on [AppPicker]).
  static const double leadingInset = 16;

  /// Horizontal space between icon trailing edge and label/value text
  /// ([AppPicker] [SizedBox] after icon).
  static const double iconToTextGap = 12;

  /// Extra width inside [AppTextField] prefix row so icon-to-text matches
  /// [iconToTextGap] with Material’s 4px suffix gap.
  static const double iconToTextGapInPrefix = iconToTextGap - 4;

  /// Minimum width for the prefix icon row: inset + nominal icon + inner gap.
  static const double prefixRowMinWidth =
      leadingInset + iconSize + iconToTextGapInPrefix;
}
