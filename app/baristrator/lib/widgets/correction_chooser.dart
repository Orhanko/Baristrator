import 'package:flutter/material.dart';
import 'app_modal_bottom_sheet.dart';

/// One selectable correction shown in the "Ispravi stanje" chooser.
class CorrectionOption {
  final IconData icon;
  final Color color;
  final String title;
  final String description;
  final VoidCallback onSelected;

  /// Draws a separator line above this row, setting it apart from the ones
  /// before it. Used to split everyday actions from the correction entry.
  /// Ignored on the first row.
  final bool dividerAbove;

  /// Paints [color] as an icon tile and a left bar. The title stays in the
  /// theme text color, so a long correction label is not a block of tinted text.
  final bool categoryMarker;

  const CorrectionOption({
    required this.icon,
    required this.color,
    required this.title,
    required this.description,
    required this.onSelected,
    this.dividerAbove = false,
    this.categoryMarker = false,
  });
}

/// Provider-free content of the correction chooser. Public so it can be
/// pumped directly in widget tests without any cubit/provider ancestor.
class CorrectionChooserSheet extends StatelessWidget {
  final String itemName;
  final List<CorrectionOption> options;

  /// Header title. Defaults to the "Ispravi stanje" correction copy so the
  /// correction flow is unchanged; the item-action sheet passes its own.
  final String? title;

  /// Prompt shown under the title. Defaults to the correction prompt.
  final String? subtitle;

  /// Header icon. Defaults to the correction edit glyph.
  final IconData headerIcon;

  const CorrectionChooserSheet({
    super.key,
    required this.itemName,
    required this.options,
    this.title,
    this.subtitle,
    this.headerIcon = Icons.edit_outlined,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Shrink-wrap so a short list stays content-sized. The sheet caps height,
    // and large system text can exceed that cap — the list then scrolls
    // instead of overflowing and hiding the lower actions.
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.all(24),
        children: [
          Row(
            children: [
              Icon(headerIcon, color: theme.colorScheme.primary, size: 24),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title ?? 'Ispravi stanje — $itemName',
                  style: theme.textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            subtitle ?? 'Šta želite ispraviti?',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.75),
            ),
          ),
          const SizedBox(height: 16),
          for (var i = 0; i < options.length; i++) ...[
            if (i > 0)
              if (options[i].dividerAbove)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Divider(
                    height: 1,
                    thickness: 1,
                    color: theme.dividerColor.withValues(alpha: 0.6),
                  ),
                )
              else
                const SizedBox(height: 12),
            _CorrectionOptionCard(option: options[i]),
          ],
        ],
      ),
    );
  }
}

class _CorrectionOptionCard extends StatelessWidget {
  final CorrectionOption option;

  const _CorrectionOptionCard({required this.option});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: option.onSelected,
        borderRadius: BorderRadius.circular(12),
        child: option.categoryMarker
            ? _CategoryMarkerCard(option: option, theme: theme)
            : _TintedCard(option: option),
      ),
    );
  }
}

class _TintedCard extends StatelessWidget {
  final CorrectionOption option;

  const _TintedCard({required this.option});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      decoration: BoxDecoration(
        color: option.color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: option.color.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(option.icon, color: option.color, size: 24),
          const SizedBox(width: 16),
          Expanded(
              child: _OptionCopy(option: option, titleColor: option.color)),
          Icon(Icons.chevron_right, color: option.color),
        ],
      ),
    );
  }
}

class _CategoryMarkerCard extends StatelessWidget {
  final CorrectionOption option;
  final ThemeData theme;

  const _CategoryMarkerCard({required this.option, required this.theme});

  @override
  Widget build(BuildContext context) {
    final chevronColor = theme.iconTheme.color?.withValues(alpha: 0.45) ??
        theme.colorScheme.onSurface.withValues(alpha: 0.45);

    final background = theme.brightness == Brightness.dark
        ? const Color(0xFF3A3A3A)
        : const Color(0xFFEEEEEE);

    return Container(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.dividerColor.withValues(alpha: 0.6)),
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 4, color: option.color),
            Expanded(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: option.color.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(option.icon, color: option.color, size: 20),
                    ),
                    const SizedBox(width: 16),
                    Expanded(child: _OptionCopy(option: option)),
                    Icon(Icons.chevron_right, color: chevronColor),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OptionCopy extends StatelessWidget {
  final CorrectionOption option;
  final Color? titleColor;

  const _OptionCopy({required this.option, this.titleColor});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          option.title,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
            color: titleColor,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          option.description,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.textTheme.bodySmall?.color?.withValues(alpha: 0.8),
          ),
        ),
      ],
    );
  }
}

/// Opens the correction chooser as an app bottom sheet. Each option first
/// dismisses the chooser, then runs its action (which opens its own dialog).
Future<void> showCorrectionChooser(
  BuildContext context, {
  required String itemName,
  required List<CorrectionOption> options,
  String? title,
  String? subtitle,
  IconData headerIcon = Icons.edit_outlined,
}) {
  return showAppModalBottomSheet<void>(
    context: context,
    builder: (sheetContext) => CorrectionChooserSheet(
      itemName: itemName,
      title: title,
      subtitle: subtitle,
      headerIcon: headerIcon,
      options: options
          .map(
            (o) => CorrectionOption(
              icon: o.icon,
              color: o.color,
              title: o.title,
              description: o.description,
              dividerAbove: o.dividerAbove,
              categoryMarker: o.categoryMarker,
              onSelected: () {
                Navigator.of(sheetContext).pop();
                o.onSelected();
              },
            ),
          )
          .toList(),
    ),
  );
}
