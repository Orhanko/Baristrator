import 'package:flutter/material.dart';

import '../models/shift_cost_entry.dart';
import '../utils/parse_decimal_input.dart';
import 'app_button.dart';
import 'app_modal_bottom_sheet.dart';
import 'app_text_field.dart';

/// Result from [showShiftAddCostSheet] / [showShiftEditCostSheet] when the user saves.
class ShiftAddCostResult {
  const ShiftAddCostResult({
    required this.type,
    required this.amount,
    this.description,
  });

  final String type;
  final double amount;
  final String? description;
}

/// Bottom sheet to add a shift cost (withdrawal or consumption).
/// Returns [ShiftAddCostResult] on save, or `null` if dismissed.
Future<ShiftAddCostResult?> showShiftAddCostSheet(BuildContext context) {
  return showAppModalBottomSheet<ShiftAddCostResult>(
    context: context,
    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
    isScrollControlled: true,
    builder: (modalContext) => const _ShiftAddCostSheet(),
  );
}

/// Bottom sheet to edit amount/description on an existing cost entry (type locked).
Future<ShiftAddCostResult?> showShiftEditCostSheet(
  BuildContext context, {
  required ShiftCostEntry entry,
}) {
  return showAppModalBottomSheet<ShiftAddCostResult>(
    context: context,
    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
    isScrollControlled: true,
    builder: (modalContext) => _ShiftAddCostSheet(
      initialType: entry.type,
      initialAmount: entry.amount,
      initialDescription: entry.description,
      editMode: true,
    ),
  );
}

class _ShiftAddCostSheet extends StatefulWidget {
  const _ShiftAddCostSheet({
    this.initialType = 'withdrawal',
    this.initialAmount,
    this.initialDescription,
    this.editMode = false,
  });

  final String initialType;
  final double? initialAmount;
  final String? initialDescription;
  final bool editMode;

  @override
  State<_ShiftAddCostSheet> createState() => _ShiftAddCostSheetState();
}

class _ShiftAddCostSheetState extends State<_ShiftAddCostSheet> {
  late String _selectedType;
  late final TextEditingController _amountController;
  late final TextEditingController _descController;
  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _selectedType = widget.initialType;
    _amountController = TextEditingController(
      text: widget.initialAmount?.toStringAsFixed(2) ?? '',
    );
    _descController = TextEditingController(
      text: widget.initialDescription ?? '',
    );
  }

  @override
  void dispose() {
    _amountController.dispose();
    _descController.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final amount = parseDecimalInput(_amountController.text);
    final desc = _descController.text.trim();
    Navigator.pop(
      context,
      ShiftAddCostResult(
        type: _selectedType,
        amount: amount,
        description: desc.isEmpty ? null : desc,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWithdrawal = _selectedType == 'withdrawal';
    final typeColor = isWithdrawal ? Colors.orange[700]! : Colors.red[700]!;
    final typeLabel =
        isWithdrawal ? 'Povlačenje iz kase' : 'Neplaćena konzumacija';

    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    widget.editMode
                        ? Icons.edit_outlined
                        : Icons.money_off_rounded,
                    color:
                        widget.editMode ? Colors.brown[600] : Colors.red[700],
                    size: 26,
                  ),
                  const SizedBox(width: 12),
                  Text(
                    widget.editMode ? 'Uredi trošak' : 'Dodaj trošak',
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              if (widget.editMode) ...[
                Text(
                  'Vrsta troška',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey[600],
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: typeColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: typeColor, width: 2),
                  ),
                  child: Text(
                    typeLabel,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: typeColor,
                    ),
                  ),
                ),
              ] else ...[
                Text(
                  'Vrsta troška',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey[600],
                  ),
                ),
                const SizedBox(height: 8),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _ShiftCostTypeCard(
                          selected: _selectedType == 'withdrawal',
                          icon: Icons.payments_outlined,
                          label: 'Povlačenje iz kase',
                          subtitle: 'Menadžer uzeo gotovinu',
                          color: Colors.orange[700]!,
                          onTap: () =>
                              setState(() => _selectedType = 'withdrawal'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _ShiftCostTypeCard(
                          selected: _selectedType == 'consumption',
                          icon: Icons.no_drinks_outlined,
                          label: 'Neplaćena konzumacija',
                          subtitle: 'Piće/artikl bez naplate',
                          color: Colors.red[700]!,
                          onTap: () =>
                              setState(() => _selectedType = 'consumption'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              AppTextField(
                controller: _amountController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Iznos (KM)',
                  hintText: 'Unesite vrijednost troška',
                  prefixIcon: Icon(Icons.account_balance_wallet_outlined),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Unesite iznos';
                  }
                  final amount = tryParseDecimalInput(value);
                  if (amount == null || amount <= 0) {
                    return 'Unesite ispravan iznos (veći od 0)';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: _descController,
                decoration: const InputDecoration(
                  labelText: 'Opis (opciono)',
                  hintText: 'Npr. Espresso × 2, Povlačenje za namirnice…',
                  prefixIcon: Icon(Icons.notes_outlined),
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
                      label: 'Spremi',
                      variant: AppButtonVariant.destructive,
                      fullWidth: true,
                      onPressed: _save,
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

class _ShiftCostTypeCard extends StatelessWidget {
  const _ShiftCostTypeCard({
    required this.selected,
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  final bool selected;
  final IconData icon;
  final String label;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected
              ? color.withValues(alpha: 0.1)
              : Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? color : Theme.of(context).dividerColor,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 22, color: selected ? color : Colors.grey[500]),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: selected ? color : Colors.grey[700],
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: TextStyle(fontSize: 11, color: Colors.grey[500]),
            ),
          ],
        ),
      ),
    );
  }
}
