import 'package:flutter/material.dart';

double measureShiftDetailTextWidth({
  required String text,
  required TextStyle style,
  required TextScaler textScaler,
  required TextDirection textDirection,
}) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: textDirection,
    textScaler: textScaler,
    maxLines: 1,
  )..layout();
  return painter.width;
}

bool shouldStackShiftDetailLabelValue({
  required double maxWidth,
  required TextScaler textScaler,
  required TextDirection textDirection,
  required String label,
  required String value,
  required TextStyle labelStyle,
  required TextStyle valueStyle,
  double leadingWidth = 0,
  double trailingWidth = 0,
  double columnGap = 12,
}) {
  final available = maxWidth - leadingWidth - trailingWidth;
  if (available <= 0) return true;

  final labelWidth = measureShiftDetailTextWidth(
    text: label,
    style: labelStyle,
    textScaler: textScaler,
    textDirection: textDirection,
  );
  final valueWidth = measureShiftDetailTextWidth(
    text: value,
    style: valueStyle,
    textScaler: textScaler,
    textDirection: textDirection,
  );
  return labelWidth + columnGap + valueWidth > available;
}

/// Largest scale at or below [system] that keeps [text] on one line inside
/// [maxWidth]. Further system-font growth stops at that size.
TextScaler textScalerThatFits({
  required String text,
  required TextStyle style,
  required double maxWidth,
  required TextScaler system,
  required TextDirection textDirection,
}) {
  final fontSize = style.fontSize ?? 14;
  if (fontSize <= 0 || !maxWidth.isFinite) return system;

  final systemScale = system.scale(fontSize) / fontSize;
  // One pixel of slack so subpixel rounding cannot paint past the row.
  final budget = maxWidth - 1;

  bool fits(double scale) {
    if (budget <= 0) return false;
    final width = measureShiftDetailTextWidth(
      text: text,
      style: style,
      textScaler: TextScaler.linear(scale),
      textDirection: textDirection,
    );
    return width <= budget;
  }

  if (fits(systemScale)) return system;

  var lo = 0.0;
  var hi = systemScale;
  for (var i = 0; i < 16; i++) {
    final mid = (lo + hi) / 2;
    if (fits(mid)) {
      lo = mid;
    } else {
      hi = mid;
    }
  }
  if (lo <= 0) return const TextScaler.linear(0.01);
  return TextScaler.linear(lo);
}

/// Green status line on an active shift. Stays on one line; the font stops
/// growing once the label would pass the row.
class ActiveShiftStatusTitle extends StatelessWidget {
  const ActiveShiftStatusTitle({super.key});

  static const String label = 'Smjena aktivna';

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: 18,
      fontWeight: FontWeight.bold,
      color: Colors.green[700],
    );

    return Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: Colors.green[500],
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final effective = DefaultTextStyle.of(context).style.merge(style);
              final scaler = textScalerThatFits(
                text: label,
                style: effective,
                maxWidth: constraints.maxWidth,
                system: MediaQuery.textScalerOf(context),
                textDirection: Directionality.of(context),
              );
              return Text(
                label,
                maxLines: 1,
                softWrap: false,
                textScaler: scaler,
                style: style,
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Label/value row with icon; stacks vertically when large text would overflow.
class ShiftInfoRow extends StatelessWidget {
  const ShiftInfoRow({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.onValueTap,
    this.valueColor,
    this.hidden = false,
  });

  final String label;
  final String value;
  final IconData icon;
  final VoidCallback? onValueTap;
  final Color? valueColor;
  final bool hidden;

  static const double _iconWidth = 18;
  static const double _iconGap = 10;

  @override
  Widget build(BuildContext context) {
    final labelStyle = TextStyle(
      fontSize: 14,
      color: Colors.grey[600],
    );
    final valueStyle = TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      color: hidden
          ? Colors.grey[600]
          : valueColor ?? Theme.of(context).textTheme.bodyMedium?.color,
      decoration: onValueTap != null ? TextDecoration.underline : null,
    );

    Widget buildValue() {
      final text = Text(value, style: valueStyle);
      if (onValueTap == null) return text;
      return InkWell(
        onTap: onValueTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: text,
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final textScaler = MediaQuery.textScalerOf(context);
        final textDirection = Directionality.of(context);
        final stackVertically = shouldStackShiftDetailLabelValue(
          maxWidth: constraints.maxWidth,
          textScaler: textScaler,
          textDirection: textDirection,
          label: label,
          value: value,
          labelStyle: labelStyle,
          valueStyle: valueStyle,
          leadingWidth: _iconWidth + _iconGap,
        );

        if (stackVertically) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: _iconWidth, color: Colors.grey[500]),
              const SizedBox(width: _iconGap),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: labelStyle),
                    buildValue(),
                  ],
                ),
              ),
            ],
          );
        }

        return Row(
          children: [
            Icon(icon, size: _iconWidth, color: Colors.grey[500]),
            const SizedBox(width: _iconGap),
            Text(label, style: labelStyle),
            const Spacer(),
            buildValue(),
          ],
        );
      },
    );
  }
}

/// Calculation row; stacks label above value when large text would overflow.
class ShiftCalcRow extends StatelessWidget {
  const ShiftCalcRow({
    super.key,
    required this.label,
    required this.value,
    required this.valueColor,
    this.bold = false,
    this.onValueTap,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final bool bold;
  final VoidCallback? onValueTap;

  TextStyle _labelStyle() {
    return TextStyle(
      fontSize: 14,
      color: bold ? Colors.grey[400] : Colors.grey[600],
      fontWeight: bold ? FontWeight.w600 : FontWeight.normal,
    );
  }

  TextStyle _valueStyle(BuildContext context) {
    return TextStyle(
      fontSize: 14,
      fontWeight: bold ? FontWeight.bold : FontWeight.w500,
      color: valueColor ?? Theme.of(context).textTheme.bodyMedium?.color,
      decoration: onValueTap != null ? TextDecoration.underline : null,
    );
  }

  Widget _buildValue(BuildContext context) {
    return InkWell(
      onTap: onValueTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Text(
          value,
          style: _valueStyle(context),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final labelStyle = _labelStyle();
    final valueStyle = _valueStyle(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final textScaler = MediaQuery.textScalerOf(context);
        final textDirection = Directionality.of(context);
        final stackVertically = shouldStackShiftDetailLabelValue(
          maxWidth: constraints.maxWidth,
          textScaler: textScaler,
          textDirection: textDirection,
          label: label,
          value: value,
          labelStyle: labelStyle,
          valueStyle: valueStyle,
        );

        if (stackVertically) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: labelStyle),
              _buildValue(context),
            ],
          );
        }

        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: labelStyle),
            _buildValue(context),
          ],
        );
      },
    );
  }
}

/// Section header with icon and title; title wraps or stacks when needed.
class ShiftSectionTitleRow extends StatelessWidget {
  const ShiftSectionTitleRow({
    super.key,
    required this.icon,
    required this.title,
    required this.color,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final Color color;
  final Widget? trailing;

  static const double _iconWidth = 20;
  static const double _iconGap = 8;

  @override
  Widget build(BuildContext context) {
    final titleStyle = TextStyle(
      fontSize: 16,
      fontWeight: FontWeight.bold,
      color: color,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final textScaler = MediaQuery.textScalerOf(context);
        final textDirection = Directionality.of(context);
        final titleWidth = measureShiftDetailTextWidth(
          text: title,
          style: titleStyle,
          textScaler: textScaler,
          textDirection: textDirection,
        );
        final stackVertically = titleWidth >
            constraints.maxWidth - _iconWidth - _iconGap - (trailing == null ? 0 : 80);

        if (stackVertically) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: _iconWidth, color: color),
              const SizedBox(width: _iconGap),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: titleStyle),
                    if (trailing != null) ...[
                      const SizedBox(height: 4),
                      trailing!,
                    ],
                  ],
                ),
              ),
            ],
          );
        }

        return Row(
          children: [
            Icon(icon, size: _iconWidth, color: color),
            const SizedBox(width: _iconGap),
            Expanded(child: Text(title, style: titleStyle)),
            if (trailing != null) trailing!,
          ],
        );
      },
    );
  }
}

/// Cost / menu style row with leading icon box, text block, and trailing amount.
class ShiftAmountEntryRow extends StatelessWidget {
  const ShiftAmountEntryRow({
    super.key,
    required this.leading,
    required this.title,
    this.subtitle,
    required this.amount,
    required this.amountStyle,
    this.trailingAction,
    this.leadingWidth = 34,
    this.gap = 10,
    this.actionWidth = 26,
  });

  final Widget leading;
  final String title;
  final String? subtitle;
  final String amount;
  final TextStyle amountStyle;
  final Widget? trailingAction;
  final double leadingWidth;
  final double gap;
  final double actionWidth;

  @override
  Widget build(BuildContext context) {
    final titleStyle = const TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w600,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final textScaler = MediaQuery.textScalerOf(context);
        final textDirection = Directionality.of(context);
        final stackVertically = shouldStackShiftDetailLabelValue(
          maxWidth: constraints.maxWidth,
          textScaler: textScaler,
          textDirection: textDirection,
          label: title,
          value: amount,
          labelStyle: titleStyle,
          valueStyle: amountStyle,
          leadingWidth: leadingWidth + gap,
          trailingWidth: (trailingAction == null ? 0 : actionWidth) + 4,
        );

        final textBlock = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: titleStyle),
            if (subtitle != null && subtitle!.isNotEmpty)
              Text(
                subtitle!,
                style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                overflow: TextOverflow.ellipsis,
              ),
            if (stackVertically) ...[
              const SizedBox(height: 4),
              Text(amount, style: amountStyle),
            ],
          ],
        );

        if (stackVertically) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              leading,
              SizedBox(width: gap),
              Expanded(child: textBlock),
              if (trailingAction != null) trailingAction!,
            ],
          );
        }

        return Row(
          children: [
            leading,
            SizedBox(width: gap),
            Expanded(child: textBlock),
            Text(amount, style: amountStyle),
            if (trailingAction != null) ...[
              const SizedBox(width: 4),
              trailingAction!,
            ],
          ],
        );
      },
    );
  }
}

/// Modal sheet title with leading icon and close button.
class ShiftModalTitleRow extends StatelessWidget {
  const ShiftModalTitleRow({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.onClose,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 28, color: iconColor),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              title,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.close),
          onPressed: onClose,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
        ),
      ],
    );
  }
}

/// Modal action buttons that stack vertically when labels would overflow.
class ShiftModalButtonRow extends StatelessWidget {
  const ShiftModalButtonRow({
    super.key,
    required this.secondary,
    required this.primary,
    required this.secondaryLabel,
    required this.primaryLabel,
    this.gap = 12,
  });

  final Widget secondary;
  final Widget primary;
  final String secondaryLabel;
  final String primaryLabel;
  final double gap;

  static const TextStyle _buttonLabelStyle = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
  );

  static const double _buttonHorizontalPadding = 48;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final textScaler = MediaQuery.textScalerOf(context);
        final textDirection = Directionality.of(context);

        final secondaryWidth = measureShiftDetailTextWidth(
              text: secondaryLabel,
              style: _buttonLabelStyle,
              textScaler: textScaler,
              textDirection: textDirection,
            ) +
            _buttonHorizontalPadding;
        final primaryWidth = measureShiftDetailTextWidth(
              text: primaryLabel,
              style: _buttonLabelStyle,
              textScaler: textScaler,
              textDirection: textDirection,
            ) +
            _buttonHorizontalPadding;

        final stackVertically =
            secondaryWidth + gap + primaryWidth > constraints.maxWidth;

        if (stackVertically) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              secondary,
              SizedBox(height: gap),
              primary,
            ],
          );
        }

        return Row(
          children: [
            Expanded(child: secondary),
            SizedBox(width: gap),
            Expanded(child: primary),
          ],
        );
      },
    );
  }
}
