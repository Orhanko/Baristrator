import 'dart:async';

import 'package:flutter/material.dart';

import '../utils/parse_decimal_input.dart';
import 'app_text_field.dart';
import 'square_stretch.dart';

/// Minus/plus controls beside a quantity [AppTextField]; hold either button to repeat.
///
/// The buttons match the field height and stay square as the field grows with
/// the system font. The field takes the width that remains.
class QuantityStepperField extends StatelessWidget {
  const QuantityStepperField({
    super.key,
    required this.controller,
    required this.stepQty,
    required this.onDecrement,
    required this.onIncrement,
    this.enabled = true,
    this.validator,
    this.labelText = 'Količina',
  });

  final TextEditingController controller;
  final double stepQty;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;
  final bool enabled;
  final String? Function(String?)? validator;
  final String labelText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final controlColor = enabled
        ? theme.colorScheme.onSurface.withValues(alpha: 0.75)
        : theme.disabledColor;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: AppTextField(
              controller: controller,
              enabled: enabled,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: const [DecimalSeparatorInputFormatter()],
              decoration: InputDecoration(labelText: labelText),
              validator: validator,
            ),
          ),
          const SizedBox(width: 8),
          SquareStretch(
            child: RepeatIconButton(
              icon: Icons.remove,
              color: controlColor,
              enabled: enabled,
              onTap: onDecrement,
            ),
          ),
          const SizedBox(width: 8),
          SquareStretch(
            child: RepeatIconButton(
              icon: Icons.add,
              color: controlColor,
              enabled: enabled,
              onTap: onIncrement,
            ),
          ),
        ],
      ),
    );
  }
}

/// Icon button that fires [onTap] once per tap and repeats while held.
class RepeatIconButton extends StatefulWidget {
  const RepeatIconButton({
    super.key,
    required this.icon,
    required this.color,
    required this.onTap,
    this.enabled = true,
  });

  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final bool enabled;

  @override
  State<RepeatIconButton> createState() => _RepeatIconButtonState();
}

class _RepeatIconButtonState extends State<RepeatIconButton> {
  Timer? _timer;

  void _startRepeating() {
    widget.onTap();
    _timer = Timer(const Duration(milliseconds: 400), () {
      _timer = Timer.periodic(const Duration(milliseconds: 120), (_) {
        if (widget.enabled) {
          widget.onTap();
        } else {
          _stopRepeating();
        }
      });
    });
  }

  void _stopRepeating() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    _stopRepeating();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final effectiveColor = widget.enabled ? widget.color : Colors.grey[400]!;
    return GestureDetector(
      onLongPressStart: widget.enabled ? (_) => _startRepeating() : null,
      onLongPressEnd: widget.enabled ? (_) => _stopRepeating() : null,
      onLongPressCancel: _stopRepeating,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: widget.enabled ? widget.onTap : null,
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: effectiveColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: effectiveColor,
                width: 1,
              ),
            ),
            child: SizedBox.expand(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: FittedBox(
                  fit: BoxFit.contain,
                  child: Icon(
                    widget.icon,
                    color: effectiveColor,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Formats [value] for display in quantity fields based on [stepQty].
String formatQuantityValue(double value, double stepQty) {
  return value.toStringAsFixed(stepQty % 1 == 0 ? 0 : 2);
}
