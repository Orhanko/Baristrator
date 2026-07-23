import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_field_layout.dart';

/// Modern, cross-platform text field with rounded corners, soft fill,
/// and subtle borders. Avoids the default Android outlined look.
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    this.controller,
    this.decoration,
    this.validator,
    this.obscureText = false,
    this.keyboardType,
    this.enabled = true,
    this.onChanged,
    this.onTap,
    this.readOnly = false,
    this.maxLines = 1,
    this.minLines,
    this.maxLength,
    this.style,
    this.textInputAction,
    this.autofocus = false,
    this.inputFormatters,
  });

  final TextEditingController? controller;
  final InputDecoration? decoration;
  final String? Function(String?)? validator;
  final bool obscureText;
  final TextInputType? keyboardType;
  final bool enabled;
  final void Function(String)? onChanged;
  final void Function()? onTap;
  final bool readOnly;
  final int? maxLines;
  final int? minLines;
  final int? maxLength;
  final TextStyle? style;
  final TextInputAction? textInputAction;
  final bool autofocus;
  final List<TextInputFormatter>? inputFormatters;

  static const double _radius = AppFieldLayout.radius;
  static const EdgeInsets _contentPadding = AppFieldLayout.padding;

  static OutlineInputBorder _border(Color color, [double width = 1]) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(_radius),
      borderSide: BorderSide(color: color, width: width),
    );
  }

  InputDecoration _buildDecoration(BuildContext context) {
    final theme = Theme.of(context);
    final base = decoration ?? const InputDecoration();

    final Widget? rawPrefix = base.prefixIcon;
    final Widget? prefixedIcon = rawPrefix == null
        ? null
        : Padding(
            padding: const EdgeInsetsDirectional.only(
              start: AppFieldLayout.leadingInset,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                rawPrefix,
                const SizedBox(width: AppFieldLayout.iconToTextGapInPrefix),
              ],
            ),
          );

    return base.copyWith(
      filled: true,
      fillColor:
          base.fillColor ?? (enabled ? theme.cardColor : theme.cardColor),
      contentPadding: base.contentPadding ?? _contentPadding,
      prefixIcon: prefixedIcon ?? base.prefixIcon,
      prefixIconColor: base.prefixIconColor ?? theme.colorScheme.primary,
      prefixIconConstraints: base.prefixIconConstraints ??
          const BoxConstraints(
            minWidth: AppFieldLayout.prefixRowMinWidth,
            minHeight: 48,
          ),
      border: base.border ?? _border(theme.dividerColor.withValues(alpha: 0.2)),
      enabledBorder: base.enabledBorder ??
          _border(theme.dividerColor.withValues(alpha: 0.2)),
      focusedBorder:
          base.focusedBorder ?? _border(theme.colorScheme.primary, 2),
      errorBorder:
          base.errorBorder ?? _border(theme.colorScheme.error.withOpacity(0.8)),
      focusedErrorBorder: base.focusedErrorBorder ??
          _border(theme.colorScheme.error.withOpacity(0.9), 2),
      disabledBorder: base.disabledBorder ??
          _border(theme.colorScheme.outline.withOpacity(0.2)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(_radius),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).shadowColor,
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: IconTheme.merge(
        data: const IconThemeData(size: AppFieldLayout.iconSize),
        child: TextFormField(
          key: key,
          controller: controller,
          decoration: _buildDecoration(context),
          validator: validator,
          obscureText: obscureText,
          keyboardType: keyboardType,
          enabled: enabled,
          onChanged: onChanged,
          onTap: onTap,
          readOnly: readOnly,
          maxLines: obscureText ? 1 : maxLines,
          minLines: minLines,
          maxLength: maxLength,
          style: style ?? const TextStyle(fontSize: 16),
          textInputAction: textInputAction,
          autofocus: autofocus,
          inputFormatters: inputFormatters,
        ),
      ),
    );
  }
}
