import 'package:flutter/material.dart';

import 'app_field_layout.dart';

/// One option in an [AppPicker].
class AppPickerOption<T> {
  const AppPickerOption({
    required this.value,
    required this.label,
    this.icon,
    this.iconColor,
  });

  final T value;
  final String label;
  final IconData? icon;
  final Color? iconColor;
}

/// Picker trigger that looks like [AppTextField]. Tapping opens a dropdown
/// menu below the trigger (no modal) with slightly improved list UI.
class AppPicker<T> extends StatefulWidget {
  const AppPicker({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.label,
    this.prefixIcon,
    this.enabled = true,
    this.constraints,
  });

  final T? value;
  final List<AppPickerOption<T>> options;
  final ValueChanged<T?> onChanged;
  final String? label;
  final IconData? prefixIcon;
  final bool enabled;
  final BoxConstraints? constraints;

  @override
  State<AppPicker<T>> createState() => _AppPickerState<T>();
}

class _AppPickerState<T> extends State<AppPicker<T>> {
  final GlobalKey _triggerKey = GlobalKey();

  static const double _radius = AppFieldLayout.radius;
  static const EdgeInsets _padding = AppFieldLayout.padding;
  static const double _menuRadius = 12;
  static const double _itemHeight = 48;

  String get _displayText {
    for (final o in widget.options) {
      if (o.value == widget.value) return o.label;
    }
    return widget.options.isNotEmpty ? widget.options.first.label : '';
  }

  IconData? get _displayIcon {
    for (final o in widget.options) {
      if (o.value == widget.value) return o.icon;
    }
    return widget.options.isNotEmpty ? widget.options.first.icon : null;
  }

  Future<void> _openDropdown() async {
    if (!widget.enabled) return;
    final RenderBox? box =
        _triggerKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !mounted) return;
    final theme = Theme.of(context);
    final offset = box.localToGlobal(Offset.zero);
    final size = box.size;
    final screenSize = MediaQuery.sizeOf(context);
    final position = RelativeRect.fromRect(
      Rect.fromLTWH(offset.dx, offset.dy, size.width, size.height),
      Rect.fromLTWH(0, 0, screenSize.width, screenSize.height),
    );

    final selected = await showMenu<T?>(
      context: context,
      position: position,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(_menuRadius),
        side: BorderSide(
          color: theme.dividerColor.withValues(alpha: 0.2),
          width: 1,
        ),
      ),
      color: theme.cardColor,
      elevation: 8,
      shadowColor: Colors.black26,
      items: widget.options.map((option) {
        final isSelected = widget.value == option.value;
        return PopupMenuItem<T?>(
          value: option.value,
          height: _itemHeight,
          child: Row(
            children: [
              if (option.icon != null) ...[
                Icon(
                  option.icon,
                  size: 20,
                  color: isSelected
                      ? theme.colorScheme.primary
                      : theme.iconTheme.color?.withOpacity(0.7),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Text(
                  option.label,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    color: isSelected
                        ? theme.colorScheme.primary
                        : theme.textTheme.bodyMedium?.color,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (isSelected)
                Icon(
                  Icons.check_rounded,
                  size: 20,
                  color: theme.colorScheme.primary,
                ),
            ],
          ),
        );
      }).toList(),
    );

    if (selected != null && mounted) {
      widget.onChanged(selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final effectiveIcon = widget.prefixIcon ?? _displayIcon;

    return IgnorePointer(
      ignoring: !widget.enabled,
      child: Opacity(
        opacity: widget.enabled ? 1 : 0.6,
        child: Material(
          key: _triggerKey,
          color: Colors.transparent,
          child: InkWell(
            onTap: _openDropdown,
            borderRadius: BorderRadius.circular(_radius),
            child: Container(
              constraints: widget.constraints,
              padding: _padding,
              decoration: BoxDecoration(
                boxShadow: [
                  BoxShadow(
                    color: Theme.of(context).shadowColor,
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(_radius),
                border: Border.all(
                  color: theme.dividerColor.withValues(alpha: 0.2),
                  width: 1,
                ),
              ),
              child: Row(
                children: [
                  if (effectiveIcon != null) ...[
                    Icon(
                      effectiveIcon,
                      size: AppFieldLayout.iconSize,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: AppFieldLayout.iconToTextGap),
                  ],
                  Expanded(
                    child: Text(
                      _displayText,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: theme.textTheme.bodyMedium?.color,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: theme.iconTheme.color?.withOpacity(0.7),
                    size: 24,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
