import 'package:flutter/material.dart';

import '../utils/inventory_unit.dart';
import '../utils/parse_decimal_input.dart';
import 'app_button.dart';
import 'app_modal_bottom_sheet.dart';
import 'app_text_field.dart';
import 'correction_sheet_colors.dart';
import 'quantity_stepper_field.dart';

class InventoryStockCorrectionResult {
  final String qtyText;
  final String reasonText;

  const InventoryStockCorrectionResult({
    required this.qtyText,
    required this.reasonText,
  });
}

/// Sheet for manager stock correction during an active shift (not a sale).
class InventoryStockCorrectionDialog extends StatefulWidget {
  final String itemName;
  final String unit;
  final double currentQuantity;
  final double stepQty;
  final bool enforceServingStep;

  const InventoryStockCorrectionDialog({
    super.key,
    required this.itemName,
    required this.unit,
    required this.currentQuantity,
    required this.stepQty,
    this.enforceServingStep = false,
  });

  @override
  State<InventoryStockCorrectionDialog> createState() =>
      _InventoryStockCorrectionDialogState();
}

class _InventoryStockCorrectionDialogState
    extends State<InventoryStockCorrectionDialog> {
  late final TextEditingController _qtyController;
  late final TextEditingController _reasonController;
  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    final initial =
        widget.enforceServingStep && widget.stepQty > 0 ? widget.stepQty : 1.0;
    _qtyController = TextEditingController(
      text: initial.toStringAsFixed(initial % 1 == 0 ? 0 : 2),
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

  String? _validateQuantity(String? value) {
    if (value == null || value.isEmpty) {
      return 'Unesite količinu';
    }
    final qty = tryParseDecimalInput(value);
    if (qty == null || qty <= 0) {
      return 'Količina mora biti veća od 0';
    }
    if (qty > widget.currentQuantity) {
      return 'Količina ne može preći ${widget.currentQuantity}';
    }
    if (widget.enforceServingStep) {
      if (qty < widget.stepQty) {
        return 'Minimalno uklanjanje je ${_formatQty(widget.stepQty)} ${inventoryUnitDisplayLabel(widget.unit)}';
      }
      final ratio = qty / widget.stepQty;
      final isMultiple = (ratio - ratio.round()).abs() < 0.0001;
      if (!isMultiple) {
        return 'Količina mora biti višekratnik od ${_formatQty(widget.stepQty)} ${inventoryUnitDisplayLabel(widget.unit)}';
      }
    }
    return null;
  }

  void _onSubmit() {
    _dismissKeyboard();
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      InventoryStockCorrectionResult(
        qtyText: _qtyController.text,
        reasonText: _reasonController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = CorrectionSheetColors.of(context);
    final unitLabel = inventoryUnitDisplayLabel(widget.unit);

    return GestureDetector(
      onTap: _dismissKeyboard,
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.edit_outlined, color: colors.accent, size: 24),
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
                          Text(
                            'Ispravka zaliha',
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
                      'Koristite ovo kada ste pogrešno dodali zalihe (nabavku) tijekom smjene. '
                      'Količina se smanjuje na šanku, ali se ne zabilježava kao prodaja.',
                ),
                const SizedBox(height: 20),
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _qtyController,
                  builder: (_, textValue, __) {
                    final enteredQty =
                        tryParseDecimalInput(textValue.text) ?? 0;
                    final hasChange = enteredQty > 0;
                    final remainingQty = (widget.currentQuantity - enteredQty)
                        .clamp(0.0, double.infinity);

                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: hasChange
                            ? colors.highlightBackground
                            : theme.cardColor,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: hasChange
                              ? colors.highlightBorder
                              : theme.dividerColor.withValues(alpha: 0.6),
                          width: hasChange ? 1.5 : 1,
                        ),
                      ),
                      child: Column(
                        children: [
                          Text(
                            'Trenutno na šanku',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.textTheme.bodyMedium?.color
                                  ?.withValues(alpha: 0.75),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            hasChange
                                ? '${_formatQty(remainingQty)} $unitLabel nakon ispravke'
                                : '${_formatQty(widget.currentQuantity)} $unitLabel',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: hasChange
                                  ? colors.highlightForeground
                                  : theme.textTheme.titleLarge?.color,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 24),
                QuantityStepperField(
                  controller: _qtyController,
                  stepQty: widget.stepQty,
                  onDecrement: () {
                    final current =
                        tryParseDecimalInput(_qtyController.text) ?? 0;
                    if (current > 0) {
                      _qtyController.text = formatQuantityValue(
                        (current - widget.stepQty).clamp(0.0, double.infinity),
                        widget.stepQty,
                      );
                    }
                  },
                  onIncrement: () {
                    final current =
                        tryParseDecimalInput(_qtyController.text) ?? 0;
                    final newValue = (current + widget.stepQty)
                        .clamp(0.0, widget.currentQuantity);
                    _qtyController.text =
                        formatQuantityValue(newValue, widget.stepQty);
                  },
                  validator: _validateQuantity,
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
      ),
    );
  }
}

Future<InventoryStockCorrectionResult?> showInventoryStockCorrectionDialog(
  BuildContext context, {
  required String itemName,
  required String unit,
  required double currentQuantity,
  required double stepQty,
  bool enforceServingStep = false,
}) {
  return showAppModalBottomSheet<InventoryStockCorrectionResult>(
    context: context,
    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
    isScrollControlled: true,
    builder: (ctx) => InventoryStockCorrectionDialog(
      itemName: itemName,
      unit: unit,
      currentQuantity: currentQuantity,
      stepQty: stepQty,
      enforceServingStep: enforceServingStep,
    ),
  );
}
