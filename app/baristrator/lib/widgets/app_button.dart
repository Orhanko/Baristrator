import 'package:flutter/material.dart';

/// Variants for [AppButton]. Use these to get consistent semantics and colors
/// without repeating styles. Override [backgroundColor]/[foregroundColor] when needed.
enum AppButtonVariant {
  updateUsername,
  updatePassword,
  moveStockModal,

  /// Default primary action (warm brown, fits Baristrator theme).
  primary,

  /// Success / confirm actions (e.g. start shift, add, save).
  success,

  /// Destructive actions (e.g. logout, delete, remove).
  destructive,

  /// Secondary / cancel style (outlined, no fill).
  outlined,

  /// Cancel / back style (slight amber fill, same shape as other buttons).
  cancel,
}

/// A single custom button used across the app. Matches the style of sign out,
/// update username/password, and start shift buttons: rounded corners (12),
/// padding, optional icon, optional loading state.
///
/// Use [variant] for semantic colors, or pass [backgroundColor]/[foregroundColor]
/// to override. Default [variant] is [AppButtonVariant.primary] (warm brown).
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.isLoading = false,
    this.variant = AppButtonVariant.primary,
    this.fullWidth = true,
    this.compact = false,
    this.backgroundColor,
    this.foregroundColor,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;
  final AppButtonVariant variant;
  final bool fullWidth;

  /// When true, uses smaller padding and font for tight layouts (e.g. in-item row).
  final bool compact;
  final Color? backgroundColor;
  final Color? foregroundColor;

  static const double _radius = 12;
  static const EdgeInsets _padding = EdgeInsets.symmetric(vertical: 16);

  /// Same padding as "Opcije" button so in-item Odustani/Potvrdi match its size.
  static const EdgeInsets _compactPadding =
      EdgeInsets.symmetric(horizontal: 12, vertical: 8);

  Color _resolveBackgroundColor(BuildContext context) {
    
    if (backgroundColor != null) return backgroundColor!;
    switch (variant) {
      case AppButtonVariant.moveStockModal:
        return Colors.blue;
      case AppButtonVariant.updateUsername:
        return Colors.blue;
      case AppButtonVariant.updatePassword:
        return Colors.orange;
      case AppButtonVariant.primary:
        return const Color(0xffcd9566);
      case AppButtonVariant.success:
        return Colors.green[600]!;
      case AppButtonVariant.destructive:
        return Colors.red;
      case AppButtonVariant.outlined:
        return Colors.transparent;
      case AppButtonVariant.cancel:
        return Colors.grey;
    }
  }

  Color _resolveForegroundColor(BuildContext context) {
    if (foregroundColor != null) return foregroundColor!;
    switch (variant) {
      case AppButtonVariant.moveStockModal:
      case AppButtonVariant.primary:
      case AppButtonVariant.updateUsername:
      case AppButtonVariant.updatePassword:
      case AppButtonVariant.success:
      case AppButtonVariant.destructive:
        return Colors.white;
      case AppButtonVariant.outlined:
        return Theme.of(context).colorScheme.onSurface;
      case AppButtonVariant.cancel:
        return Colors.white;
    }
  }

  ButtonStyle _style(BuildContext context) {
    final bg = _resolveBackgroundColor(context);
    final fg = _resolveForegroundColor(context);
    final isOutlined = variant == AppButtonVariant.outlined;
    return ElevatedButton.styleFrom(
      backgroundColor: isOutlined ? Colors.transparent : bg,
      foregroundColor: fg,
      disabledBackgroundColor:
          isOutlined ? null : Theme.of(context).disabledColor.withOpacity(0.3),
      disabledForegroundColor: Theme.of(context).disabledColor.withOpacity(0.8),
      padding: compact ? _compactPadding : _padding,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(compact ? 8 : _radius),
        side: isOutlined
            ? BorderSide(color: Colors.grey.shade400, width: 1.5)
            : BorderSide.none,
      ),
      elevation: isOutlined ? 0 : 1,
      shadowColor: isOutlined ? null : Colors.black26,
      textStyle: TextStyle(
        fontSize: compact ? 15 : 16,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final style = _style(context);
    final Widget button;
    if (isLoading) {
      button = ElevatedButton(
        onPressed: null,
        style: style,
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            valueColor: AlwaysStoppedAnimation<Color>(
              _resolveForegroundColor(context),
            ),
          ),
        ),
      );
    } else if (icon != null) {
      final iconSize = compact ? 18.0 : 20.0;
      button = ElevatedButton.icon(
        onPressed: onPressed,
        style: style,
        icon: Icon(icon, size: iconSize),
        label: Text(
          label,
          textAlign: TextAlign.center,
          overflow: TextOverflow.ellipsis,
          maxLines: 2,
        ),
      );
    } else {
      button = ElevatedButton(
        onPressed: onPressed,
        style: style,
        child: Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      );
    }
    if (fullWidth) {
      return SizedBox(width: double.infinity, child: button);
    }
    return button;
  }
}
