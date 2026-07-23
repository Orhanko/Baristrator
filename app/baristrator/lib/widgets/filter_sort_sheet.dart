import 'package:flutter/material.dart';

import 'app_button.dart';
import 'app_modal_bottom_sheet.dart';

/// One selectable option in a filter/sort bottom sheet.
class FilterSortOption<T> {
  const FilterSortOption({
    required this.value,
    required this.label,
  });

  final T value;
  final String label;
}

/// Custom radio indicator (ring + primary dot when selected).
class FilterSortRadioIndicator extends StatelessWidget {
  const FilterSortRadioIndicator({
    super.key,
    required this.selected,
  });

  final bool selected;

  static const double _size = 22;
  static const double _dotSize = 12;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final ringColor = theme.dividerColor.withValues(alpha: 0.55);

    return SizedBox(
      width: _size,
      height: _size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? primary : ringColor,
            width: 1.5,
          ),
        ),
        child: selected
            ? Center(
                child: Container(
                  width: _dotSize,
                  height: _dotSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: primary,
                  ),
                ),
              )
            : null,
      ),
    );
  }
}

/// Full-width row: label left, radio right.
class FilterSortRadioTile<T> extends StatelessWidget {
  const FilterSortRadioTile({
    super.key,
    required this.value,
    required this.groupValue,
    required this.label,
    required this.onChanged,
  });

  /// Tap target and ink-splash padding for each option row.
  static const EdgeInsets inkWellPadding =
      EdgeInsets.symmetric(vertical: 16, horizontal: 16);

  final T value;
  final T groupValue;
  final String label;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selected = value == groupValue;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => onChanged(value),
        child: Padding(
          padding: inkWellPadding,
          child: SizedBox(
            width: double.infinity,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w500,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ),
                FilterSortRadioIndicator(selected: selected),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Section with optional title and radio option list.
class FilterSortSheetSection<T> extends StatelessWidget {
  const FilterSortSheetSection({
    super.key,
    this.title,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final String? title;
  final List<FilterSortOption<T>> options;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title != null) ...[
          Text(
            title!,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 4),
        ],
        ...options.map(
          (option) => FilterSortRadioTile<T>(
            value: option.value,
            groupValue: selected,
            label: option.label,
            onChanged: onSelected,
          ),
        ),
      ],
    );
  }
}

/// Bottom sheet layout: header, scrollable sections, apply button.
class FilterSortSheetScaffold extends StatelessWidget {
  const FilterSortSheetScaffold({
    super.key,
    required this.sheetContext,
    this.title,
    required this.children,
    required this.onApply,
    this.showReset = false,
    this.onReset,
  });

  final BuildContext sheetContext;
  final String? title;
  final List<Widget> children;
  final VoidCallback onApply;
  final bool showReset;
  final VoidCallback? onReset;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    return Padding(
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 20,
        bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 28,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title ?? '',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
              if (showReset && onReset != null)
                TextButton(
                  onPressed: onReset,
                  child: Text(
                    'Poništi',
                    style: TextStyle(color: primary),
                  ),
                ),
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(sheetContext),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.55,
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < children.length; i++) ...[
                    if (i > 0) const SizedBox(height: 16),
                    children[i],
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          AppButton(
            label: 'Primijeni',
            variant: AppButtonVariant.primary,
            onPressed: onApply,
          ),
        ],
      ),
    );
  }
}

/// Opens a filter/sort bottom sheet with [FilterSortSheetScaffold] inside.
Future<void> showFilterSortSheet({
  required BuildContext context,
  required Widget Function(
    BuildContext sheetContext,
    void Function(VoidCallback fn) setSheetState,
  ) builder,
}) {
  final theme = Theme.of(context);

  return showAppModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: theme.cardColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) {
      return StatefulBuilder(
        builder: (_, setSheetState) => builder(sheetContext, setSheetState),
      );
    },
  );
}
