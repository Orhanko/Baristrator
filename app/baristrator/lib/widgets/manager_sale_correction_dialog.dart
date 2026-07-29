import 'package:flutter/material.dart';

import '../utils/inventory_unit.dart';
import '../utils/parse_decimal_input.dart';
import 'app_button.dart';
import 'app_modal_bottom_sheet.dart';
import 'app_text_field.dart';
import 'correction_sheet_colors.dart';

/// Result of [showManagerSaleCorrectionDialog].
class SaleCorrectionDialogResult {
  final String qtyText;
  final String reasonText;

  const SaleCorrectionDialogResult({
    required this.qtyText,
    required this.reasonText,
  });
}

/// Sheet content for manager sale correction (opened via [showManagerSaleCorrectionDialog]).
class ManagerSaleCorrectionDialog extends StatefulWidget {
  final String itemName;
  final double price;
  final String unit;
  final double currentNetSold;
  final String barStockUnit;
  final double? inventoryServingSize;

  /// Whether the shift being corrected is the one currently running. The
  /// same sheet corrects a closed shift from the shift history, where copy
  /// about "the active shift" would be plainly wrong.
  final bool isActiveShift;

  const ManagerSaleCorrectionDialog({
    super.key,
    required this.itemName,
    required this.price,
    required this.unit,
    required this.currentNetSold,
    required this.barStockUnit,
    required this.isActiveShift,
    this.inventoryServingSize,
  });

  @override
  State<ManagerSaleCorrectionDialog> createState() =>
      _ManagerSaleCorrectionDialogState();
}

class _ManagerSaleCorrectionDialogState
    extends State<ManagerSaleCorrectionDialog> {
  late final TextEditingController _qtyController;
  late final TextEditingController _reasonController;
  @override
  void initState() {
    super.initState();
    final cur = widget.currentNetSold;
    _qtyController = TextEditingController(
      text: cur.toStringAsFixed(cur % 1 == 0 ? 0 : 1),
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

  /// True when a sale of this item is counted in servings (e.g. 0.05 L
  /// measures poured out of a litre bottle) rather than whole units.
  bool get _isServing =>
      widget.inventoryServingSize != null && widget.inventoryServingSize! > 0;

  /// "2 × 0.05 L" for servings, "3 kom" for whole units. Without the ×, a
  /// count next to a serving label reads as one number ("2 0.05 L").
  String _qtyLabel(double q) => _isServing
      ? '${_formatQty(q)} × ${widget.unit}'
      : '${_formatQty(q)} ${inventoryUnitDisplayLabel(widget.unit)}';

  String _moneyLabel(double q) => '${(q * widget.price).toStringAsFixed(2)} KM';

  /// Spells out what the typed count amounts to, so a manager entering "5"
  /// for a 0.05 L item can see it means a quarter litre and not five.
  String _entryEcho(double q) => _isServing
      ? '= ${_formatQty(q * widget.inventoryServingSize!)} '
          '${widget.barStockUnit} · ${_moneyLabel(q)}'
      : '= ${_moneyLabel(q)}';

  double? _inventoryDeltaForPreview(double correctedSold) {
    final saleDelta = correctedSold - widget.currentNetSold;
    if (saleDelta.abs() < 1e-12) return 0;
    final servingSize = widget.inventoryServingSize;
    if (servingSize != null && servingSize > 0) {
      return -saleDelta * servingSize;
    }
    if (widget.unit == widget.barStockUnit) {
      return -saleDelta;
    }
    return null;
  }

  Widget _animatedQtyCard({
    required ThemeData theme,
    required String label,
    required double quantity,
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
              _qtyLabel(quantity),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 2),
          AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeInOut,
            style: theme.textTheme.bodySmall!.copyWith(
              fontWeight: FontWeight.w600,
              color: highlighted
                  ? highlightValue.withValues(alpha: 0.85)
                  : theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.75),
            ),
            child: Text(
              _moneyLabel(quantity),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }

  String? _impactMessage(double saleDelta, double? invDelta) {
    if (saleDelta.abs() < 1e-9) return null;
    final absSale = saleDelta.abs();
    final salePart = saleDelta < 0
        ? 'Prodaja u smjeni se smanjuje za ${_formatQty(absSale)} ${inventoryUnitDisplayLabel(widget.unit)}.'
        : 'Prodaja u smjeni se povećava za ${_formatQty(absSale)} ${inventoryUnitDisplayLabel(widget.unit)}.';
    if (invDelta == null || invDelta.abs() < 1e-9) {
      return '$salePart Bez automatske promjene zaliha (jedinice se ne podudaraju).';
    }
    final absInv = invDelta.abs();
    final stockPart = invDelta > 0
        ? 'Na stanje šanka se vraća ${_formatQty(absInv)} ${widget.barStockUnit}.'
        : 'Sa stanja šanka se uklanja ${_formatQty(absInv)} ${widget.barStockUnit}.';
    final shiftNote = saleDelta < 0
        ? ' Obračun smjene neće pokazivati višak prodaje.'
        : ' Obračun smjene će pokazivati ispravnu prodaju.';
    return '$salePart $stockPart$shiftNote';
  }

  void _onSubmit() {
    _dismissKeyboard();
    Navigator.pop(
      context,
      SaleCorrectionDialogResult(
        qtyText: _qtyController.text.trim(),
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
                  Icon(Icons.edit_note, color: colors.accent, size: 28),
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
                          'Ispravljanje smjene',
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
                        widget.isActiveShift
                            ? 'Zaposlenik je u aktivnoj smjeni možda unio pogrešan broj prodanih komada. '
                                'Ispravite ukupnu prodaju na stvarnu vrijednost, u suprotnom će obračun smjene biti pogrešan i stanje šanka se neće poklapati sa stvarnim stanjem.'
                            : 'Zaposlenik je u ovoj smjeni možda unio pogrešan broj prodanih komada. '
                                'Ispravite ukupnu prodaju na stvarnu vrijednost — obračun te smjene i stanje šanka se ispravljaju za istu razliku.',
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
                  final parsed = tryParseDecimalInput(textValue.text);
                  final hasChange = parsed != null &&
                      (parsed - widget.currentNetSold).abs() > 1e-9;
                  final correctedQty = (parsed != null && hasChange)
                      ? parsed
                      : widget.currentNetSold;
                  final saleDelta =
                      parsed != null ? parsed - widget.currentNetSold : 0.0;
                  final invDelta =
                      parsed != null ? _inventoryDeltaForPreview(parsed) : null;
                  final impact =
                      hasChange ? _impactMessage(saleDelta, invDelta) : null;

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Usporedba',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Cijena: ${widget.price.toStringAsFixed(2)} KM / '
                        '${inventoryUnitDisplayLabel(widget.unit)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.textTheme.bodyMedium?.color
                              ?.withValues(alpha: 0.75),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: _animatedQtyCard(
                              theme: theme,
                              label: 'Zabilježeno u smjeni',
                              quantity: widget.currentNetSold,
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
                              label: 'Ispravna prodaja',
                              quantity: correctedQty,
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
              const SizedBox(height: 20),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: _qtyController,
                builder: (_, textValue, __) {
                  final parsed = tryParseDecimalInput(textValue.text);
                  return AppTextField(
                    controller: _qtyController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: const [DecimalSeparatorInputFormatter()],
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: 'Ukupno stvarno prodano u smjeni',
                      // The count is in servings, not litres — say so next to
                      // the field so nobody types 0.1 meaning two 0.05 L shots.
                      suffixText: _isServing ? '× ${widget.unit}' : null,
                      helperText: parsed == null ? null : _entryEcho(parsed),
                      prefixIcon: const Icon(Icons.numbers),
                    ),
                  );
                },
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
                      onPressed: _onSubmit,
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

Future<SaleCorrectionDialogResult?> showManagerSaleCorrectionDialog(
  BuildContext context, {
  required String itemName,
  required double price,
  required String unit,
  required double currentNetSold,
  required String barStockUnit,
  required bool isActiveShift,
  double? inventoryServingSize,
}) {
  return showAppModalBottomSheet<SaleCorrectionDialogResult>(
    context: context,
    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
    isScrollControlled: true,
    builder: (ctx) => ManagerSaleCorrectionDialog(
      itemName: itemName,
      price: price,
      unit: unit,
      currentNetSold: currentNetSold,
      barStockUnit: barStockUnit,
      isActiveShift: isActiveShift,
      inventoryServingSize: inventoryServingSize,
    ),
  );
}
