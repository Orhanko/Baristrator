import 'package:flutter/material.dart';

/// Shared building blocks for the system-admin (superadmin) flow: the venue
/// list, venue details and the managers list.
///
/// They exist so the three screens share one reading grammar — the same card
/// surface, the same status vocabulary, the same label/value rhythm — and so
/// muted text is derived from the color scheme instead of a fixed grey that
/// disappears on the dark theme.

/// Secondary text: readable on both themes, unlike a hardcoded `Colors.grey`.
Color adminMutedColor(ThemeData theme) => theme.colorScheme.onSurfaceVariant;

/// Icons and separators that must stay quieter than secondary text.
Color adminFaintColor(ThemeData theme) =>
    theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.7);

/// Attention color for "Neaktivan" — kept away from the destructive red so a
/// disabled venue never reads like a delete action.
Color adminWarningColor(ThemeData theme) => theme.brightness == Brightness.dark
    ? const Color(0xffe0a458)
    : const Color(0xff9a6100);

Color adminPositiveColor(ThemeData theme) => theme.brightness == Brightness.dark
    ? const Color(0xff86d296)
    : const Color(0xff2e7d32);

/// The one card surface used across the admin flow.
class AdminCard extends StatelessWidget {
  const AdminCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
  });

  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  static const BorderRadius radius = BorderRadius.all(Radius.circular(14));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final content = Padding(padding: padding, child: child);

    return Material(
      color: theme.cardColor,
      borderRadius: radius,
      elevation: 1,
      shadowColor:
          theme.brightness == Brightness.light ? Colors.black12 : Colors.black54,
      child: onTap == null
          ? content
          : InkWell(
              onTap: onTap,
              borderRadius: radius,
              child: content,
            ),
    );
  }
}

/// Section title with an optional count, e.g. "Menadžeri — 2 menadžera".
class AdminSectionHeader extends StatelessWidget {
  const AdminSectionHeader({
    super.key,
    required this.title,
    this.count,
    this.color,
  });

  final String title;
  final String? count;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Flexible(
          child: Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: color ?? theme.colorScheme.onSurface,
            ),
          ),
        ),
        if (count != null) ...[
          const SizedBox(width: 10),
          Text(
            count!,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: adminMutedColor(theme),
            ),
          ),
        ],
      ],
    );
  }
}

/// Rounded square holding a name's first letter.
class AdminAvatar extends StatelessWidget {
  const AdminAvatar({
    super.key,
    required this.source,
    this.size = 48,
    this.muted = false,
  });

  /// Text the initial is taken from (venue or person name).
  final String source;
  final double size;

  /// Dimmed treatment for inactive records.
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color =
        muted ? adminMutedColor(theme) : theme.colorScheme.primary;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: muted ? 0.12 : 0.16),
        borderRadius: BorderRadius.circular(size / 4),
      ),
      alignment: Alignment.center,
      child: Text(
        source.trim().isNotEmpty ? source.trim()[0].toUpperCase() : '?',
        style: theme.textTheme.titleLarge?.copyWith(
          color: color,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

/// Dot + label status pill. One vocabulary for venues and managers.
class AdminStatusPill extends StatelessWidget {
  const AdminStatusPill({
    super.key,
    required this.active,
    this.activeLabel = 'Aktivan',
    this.inactiveLabel = 'Neaktivan',
  });

  final bool active;
  final String activeLabel;
  final String inactiveLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color =
        active ? adminPositiveColor(theme) : adminWarningColor(theme);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(
          alpha: theme.brightness == Brightness.dark ? 0.16 : 0.12,
        ),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 7),
          Text(
            active ? activeLabel : inactiveLabel,
            style: theme.textTheme.labelMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Label on the left, value on the right — the detail-card row.
class AdminInfoRow extends StatelessWidget {
  const AdminInfoRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: adminFaintColor(theme)),
          const SizedBox(width: 10),
          Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: adminMutedColor(theme),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A navigable action: tonal icon, title, one line of consequence, chevron.
/// Used instead of a stack of filled buttons so weight signals risk.
class AdminActionTile extends StatelessWidget {
  const AdminActionTile({
    super.key,
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.tone = AdminActionTone.neutral,
    this.isLoading = false,
    this.showChevron = true,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final AdminActionTone tone;
  final bool isLoading;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final Color accent;
    switch (tone) {
      case AdminActionTone.neutral:
        accent = theme.colorScheme.primary;
        break;
      case AdminActionTone.warning:
        accent = adminWarningColor(theme);
        break;
      case AdminActionTone.danger:
        accent = theme.colorScheme.error;
        break;
    }
    final enabled = onTap != null && !isLoading;

    return AdminCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      onTap: enabled ? onTap : null,
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: isLoading
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(accent),
                    ),
                  )
                : Icon(icon, size: 20, color: accent),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: tone == AdminActionTone.danger
                        ? accent
                        : theme.colorScheme.onSurface,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    subtitle!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: adminMutedColor(theme),
                      height: 1.35,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (showChevron) ...[
            const SizedBox(width: 8),
            Icon(
              Icons.chevron_right_rounded,
              size: 22,
              color: adminFaintColor(theme),
            ),
          ],
        ],
      ),
    );
  }
}

enum AdminActionTone { neutral, warning, danger }

/// Centered illustration + title + explanation, shared by empty and error states.
class AdminMessageState extends StatelessWidget {
  const AdminMessageState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.iconColor,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Color? iconColor;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = iconColor ?? theme.colorScheme.primary;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 48, color: color),
            ),
            const SizedBox(height: 24),
            Text(
              title,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              message,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: adminMutedColor(theme),
                height: 1.4,
              ),
              textAlign: TextAlign.center,
            ),
            if (action != null) ...[
              const SizedBox(height: 24),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

/// "1 objekat" / "2 objekta" / "5 objekata" — Bosnian plural for the counts
/// shown next to section headers.
String bsPlural(int count, String one, String few, String many) {
  final mod100 = count % 100;
  if (mod100 >= 11 && mod100 <= 14) return '$count $many';
  switch (count % 10) {
    case 1:
      return '$count $one';
    case 2:
    case 3:
    case 4:
      return '$count $few';
    default:
      return '$count $many';
  }
}
