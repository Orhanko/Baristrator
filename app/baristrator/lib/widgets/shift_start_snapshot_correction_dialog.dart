import 'package:flutter/material.dart';

import 'app_button.dart';
import 'app_modal_bottom_sheet.dart';
import 'app_text_field.dart';
import 'correction_sheet_colors.dart';

class ShiftStartSnapshotCorrectionResult {
  final String qtyText;
  final String reasonText;

  const ShiftStartSnapshotCorrectionResult({
    required this.qtyText,
    required this.reasonText,
  });
}

/// Sheet content for correcting shift start snapshot on bar (manager).
class ShiftStartSnapshotCorrectionDialog extends StatefulWidget {
  final String itemName;
  final String unit;
  final double currentStartQuantity;
  final double currentBarStockQuantity;

  const ShiftStartSnapshotCorrectionDialog({
    super.key,
    required this.itemName,
    required this.unit,
    required this.currentStartQuantity,
    required this.currentBarStockQuantity,
  });

  @override
  State<ShiftStartSnapshotCorrectionDialog> createState() =>
      _ShiftStartSnapshotCorrectionDialogState();
}

class _ShiftStartSnapshotCorrectionDialogState
    extends State<ShiftStartSnapshotCorrectionDialog> {
  late final TextEditingController _qtyController;
  late final TextEditingController _reasonController;

  @override
  void initState() {
    super.initState();
    final cur = widget.currentStartQuantity;
    _qtyController = TextEditingController(
      text: cur.toStringAsFixed(cur % 1 == 0 ? 0 : 2),
    );
    _reasonController = TextEditingController();
  }

  @override
  void dispose() {
    _qtyController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  void _dismissKeyboard() {
    FocusManager.instance.primaryFocus?.unfocus();
  }

  String _formatQty(double q) => q.toStringAsFixed(q % 1 == 0 ? 0 : 2);

  Widget _animatedQtyCard({
    required ThemeData theme,
    required String label,
    required double quantity,
    required String unit,
    required bool highlighted,
    required Color neutralBorder,
    required Color neutralBackground,
    required Color neutralValue,
    required Color highlightBorder,
    required Color highlightBackground,
    required Color highlightValue,
  }) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeInOut,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: highlighted ? highlightBackground : neutralBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: highlighted ? highlightBorder : neutralBorder,
          width: highlighted ? 1.5 : 1,
        ),
      ),
      child: Column(
        children: [
          AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeInOut,
            style: theme.textTheme.bodySmall!.copyWith(
              fontWeight: FontWeight.w600,
              color: highlighted
                  ? highlightValue.withValues(alpha: 0.85)
                  : theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.75),
            ),
            child: Text(label, textAlign: TextAlign.center),
          ),
          const SizedBox(height: 6),
          AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeInOut,
            style: theme.textTheme.titleMedium!.copyWith(
              fontWeight: FontWeight.bold,
              color: highlighted ? highlightValue : neutralValue,
            ),
            child: Text(
              '${_formatQty(quantity)} $unit',
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }

  String? _impactMessage(double startDelta) {
    if (startDelta.abs() < 1e-9) return null;
    final abs = startDelta.abs();
    final startPart = startDelta < 0
        ? 'Početno stanje se smanjuje za ${_formatQty(abs)} ${widget.unit}.'
        : 'Početno stanje se povećava za ${_formatQty(abs)} ${widget.unit}.';
    final newBarStock = (widget.currentBarStockQuantity + startDelta)
        .clamp(0.0, double.infinity);
    final stockPart = startDelta < 0
        ? 'Zalihe na šanku također padaju za ${_formatQty(abs)} ${widget.unit} '
            '(nakon ispravke: ${_formatQty(newBarStock)} ${widget.unit}).'
        : 'Zalihe na šanku rastu za ${_formatQty(abs)} ${widget.unit} '
            '(nakon ispravke: ${_formatQty(newBarStock)} ${widget.unit}).';
    return '$startPart $stockPart '
        'Obračun smjene i usporedba sa zaposlenikom bit će točniji.';
  }

  void _submit() {
    _dismissKeyboard();
    Navigator.pop(
      context,
      ShiftStartSnapshotCorrectionResult(
        qtyText: _qtyController.text.trim().replaceAll(',', '.'),
        reasonText: _reasonController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = CorrectionSheetColors.of(context);
    final neutralBorder = theme.dividerColor.withValues(alpha: 0.6);
    final neutralBackground = theme.cardColor;
    final neutralValue =
        theme.textTheme.titleLarge?.color ?? theme.colorScheme.onSurface;

    return GestureDetector(
      onTap: _dismissKeyboard,
      behavior: HitTestBehavior.opaque,
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.history_toggle_off,
                      color: colors.accent, size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.itemName,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Ispravka početnog stanja',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.textTheme.bodySmall?.color
                                ?.withValues(alpha: 0.75),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const CorrectionInfoBanner(
                message:
                    'Ispravlja početno stanje smjene. '
                    'Trenutne zalihe na šanku se pomjeraju za istu razliku.',
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colors.infoBackground,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colors.infoBorder),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline,
                      color: colors.accent,
                      size: 22,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Pri otvaranju smjene zaposlenik je možda na šanku upisao krivo početno stanje '
                        '(npr. 15 umjesto 12). Ispravite koliko je stvarno bilo na početku — inače će '
                        'obračun smjene i zalihe biti pogrešni, a zaposlenik može završiti u minusu.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          height: 1.4,
                          color: colors.infoForeground,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: _qtyController,
                builder: (_, textValue, __) {
                  final parsed =
                      double.tryParse(textValue.text.replaceAll(',', '.'));
                  final hasChange = parsed != null &&
                      (parsed - widget.currentStartQuantity).abs() > 1e-9;
                  final correctedQty = (parsed != null && hasChange)
                      ? parsed
                      : widget.currentStartQuantity;
                  final startDelta = parsed != null
                      ? parsed - widget.currentStartQuantity
                      : 0.0;
                  final impact = hasChange ? _impactMessage(startDelta) : null;

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Usporedba',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: _animatedQtyCard(
                              theme: theme,
                              label: 'Zabilježeno na početku',
                              quantity: widget.currentStartQuantity,
                              unit: widget.unit,
                              highlighted: false,
                              neutralBorder: neutralBorder,
                              neutralBackground: neutralBackground,
                              neutralValue: neutralValue,
                              highlightBorder: colors.highlightBorder,
                              highlightBackground: colors.highlightBackground,
                              highlightValue: colors.highlightForeground,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 280),
                              child: Icon(
                                Icons.arrow_forward,
                                key: ValueKey(hasChange),
                                color: hasChange
                                    ? colors.highlightForeground
                                    : theme.iconTheme.color,
                                size: 28,
                              ),
                            ),
                          ),
                          Expanded(
                            child: _animatedQtyCard(
                              theme: theme,
                              label: 'Ispravno početno stanje',
                              quantity: correctedQty,
                              unit: widget.unit,
                              highlighted: hasChange,
                              neutralBorder: neutralBorder,
                              neutralBackground: neutralBackground,
                              neutralValue: neutralValue,
                              highlightBorder: colors.highlightBorder,
                              highlightBackground: colors.highlightBackground,
                              highlightValue: colors.highlightForeground,
                            ),
                          ),
                        ],
                      ),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 280),
                        switchInCurve: Curves.easeOut,
                        switchOutCurve: Curves.easeIn,
                        transitionBuilder: (child, animation) {
                          return FadeTransition(
                            opacity: animation,
                            child: SizeTransition(
                              sizeFactor: animation,
                              axisAlignment: -1,
                              child: child,
                            ),
                          );
                        },
                        child: impact != null
                            ? Padding(
                                key: const ValueKey('impact'),
                                padding: const EdgeInsets.only(top: 12),
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: colors.highlightBackground,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: colors.highlightBorder,
                                    ),
                                  ),
                                  child: Text(
                                    impact,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      height: 1.4,
                                      fontWeight: FontWeight.w500,
                                      color: colors.highlightForeground,
                                    ),
                                  ),
                                ),
                              )
                            : const SizedBox(
                                key: ValueKey('no-impact'),
                                height: 0,
                              ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 8),
              Text(
                'Trenutno na šanku: ${_formatQty(widget.currentBarStockQuantity)} ${widget.unit}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.textTheme.bodyMedium?.color
                      ?.withValues(alpha: 0.75),
                ),
              ),
              const SizedBox(height: 20),
              AppTextField(
                controller: _qtyController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Stvarno stanje artikla na početku smjene?',
                  prefixIcon: Icon(Icons.inventory_2_outlined),
                ),
              ),
              const SizedBox(height: 16),
              AppTextField(
                controller: _reasonController,
                maxLines: 3,
                minLines: 1,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  labelText: 'Razlog ispravke (opcionalno)',
                  prefixIcon: Icon(Icons.notes_outlined),
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: 'Odustani',
                      variant: AppButtonVariant.cancel,
                      fullWidth: true,
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: AppButton(
                      label: 'Primijeni ispravku',
                      variant: AppButtonVariant.success,
                      fullWidth: true,
                      onPressed: _submit,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<ShiftStartSnapshotCorrectionResult?>
    showShiftStartSnapshotCorrectionDialog(
  BuildContext context, {
  required String itemName,
  required String unit,
  required double currentStartQuantity,
  required double currentBarStockQuantity,
}) {
  return showAppModalBottomSheet<ShiftStartSnapshotCorrectionResult>(
    context: context,
    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
    isScrollControlled: true,
    builder: (ctx) => ShiftStartSnapshotCorrectionDialog(
      itemName: itemName,
      unit: unit,
      currentStartQuantity: currentStartQuantity,
      currentBarStockQuantity: currentBarStockQuantity,
    ),
  );
}
