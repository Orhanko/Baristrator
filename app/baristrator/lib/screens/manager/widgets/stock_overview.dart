import 'package:flutter/material.dart';

import '../../../models/inventory_item.dart';
import '../../../models/stock_warning_threshold.dart';
import '../../../utils/format_quantity.dart';

/// Bar vs storage tints used on overview badges; legend uses the same values.
class StockOverviewLocationColors {
  StockOverviewLocationColors._();

  static Color get barFill => Colors.green.withValues(alpha: 0.1);
  static Color get barForeground => Colors.green.shade700;
  static Color get storageFill => Colors.blue.withValues(alpha: 0.1);
  static Color get storageForeground => Colors.blue;
}

/// Explains which color is šank vs skladište on [StockOverviewTile] badges.
class StockOverviewLocationLegend extends StatelessWidget {
  const StockOverviewLocationLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labelStyle = theme.textTheme.bodySmall?.copyWith(
      fontWeight: FontWeight.w500,
    );
    return Wrap(
      spacing: 16,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _legendEntry(
          fill: StockOverviewLocationColors.barFill,
          border: StockOverviewLocationColors.barForeground,
          label: 'Šank',
          labelStyle: labelStyle,
        ),
        _legendEntry(
          fill: StockOverviewLocationColors.storageFill,
          border: StockOverviewLocationColors.storageForeground,
          label: 'Skladište',
          labelStyle: labelStyle,
        ),
      ],
    );
  }

  Widget _legendEntry({
    required Color fill,
    required Color border,
    required String label,
    required TextStyle? labelStyle,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: border, width: 1.2),
          ),
        ),
        const SizedBox(width: 8),
        Text(label, style: labelStyle),
      ],
    );
  }
}

enum StockOverviewSort { nameAsc, totalAsc, totalDesc }

typedef StockOverviewGroupedData = ({
  double bar,
  double storage,
  String unit,
  InventoryType type,
  ItemCategory? category,
});

/// Groups items by (name, unit, inventoryType) and sums bar vs storage quantities.
/// Recipe items are excluded since they are menu items prepared on demand.
Map<String, StockOverviewGroupedData> groupItemsByArticle(
  List<InventoryItem> items,
) {
  final map = <String, StockOverviewGroupedData>{};
  for (final item in items) {
    if (item.inventoryType == InventoryType.recipe) continue;
    final key = '${item.name}|${item.unit}|${item.inventoryType.name}';
    final existing = map[key];
    final barQty = item.location == Location.bar ? item.quantity : 0.0;
    final storageQty = item.location == Location.storage ? item.quantity : 0.0;
    if (existing == null) {
      map[key] = (
        bar: barQty,
        storage: storageQty,
        unit: item.unit,
        type: item.inventoryType,
        category: item.category,
      );
    } else {
      map[key] = (
        bar: existing.bar + barQty,
        storage: existing.storage + storageQty,
        unit: existing.unit,
        type: existing.type,
        category: existing.category ?? item.category,
      );
    }
  }
  return map;
}

int _overviewNameCompare(MapEntry<String, StockOverviewGroupedData> a,
    MapEntry<String, StockOverviewGroupedData> b) {
  return a.key.split('|').first.compareTo(b.key.split('|').first);
}

List<MapEntry<String, StockOverviewGroupedData>> overviewFilteredSortedEntries(
  Map<String, StockOverviewGroupedData> grouped, {
  required ItemCategory? categoryFilter,
  required StockOverviewSort sort,
  required String? searchQueryLower,
}) {
  final q = (searchQueryLower ?? '').trim();
  final list = grouped.entries.where((e) {
    if (categoryFilter != null && e.value.category != categoryFilter) {
      return false;
    }
    if (q.isNotEmpty) {
      final name = e.key.split('|').first.toLowerCase();
      if (!name.contains(q)) return false;
    }
    return true;
  }).toList();

  switch (sort) {
    case StockOverviewSort.nameAsc:
      list.sort(_overviewNameCompare);
      break;
    case StockOverviewSort.totalAsc:
      list.sort((a, b) {
        final ta = a.value.bar + a.value.storage;
        final tb = b.value.bar + b.value.storage;
        final c = ta.compareTo(tb);
        if (c != 0) return c;
        return _overviewNameCompare(a, b);
      });
      break;
    case StockOverviewSort.totalDesc:
      list.sort((a, b) {
        final ta = a.value.bar + a.value.storage;
        final tb = b.value.bar + b.value.storage;
        final c = tb.compareTo(ta);
        if (c != 0) return c;
        return _overviewNameCompare(a, b);
      });
      break;
  }

  return list;
}

class StockOverviewTile extends StatelessWidget {
  final String name;
  final double total;
  final String unit;
  final double barQuantity;
  final double storageQuantity;
  final StockWarningThreshold? threshold;

  const StockOverviewTile({
    super.key,
    required this.name,
    required this.total,
    required this.unit,
    required this.barQuantity,
    required this.storageQuantity,
    this.threshold,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final totalStr = formatQuantity(total);

    final bool isCritical = threshold != null && threshold!.isCritical(total);
    final bool isLowStock =
        threshold != null && !isCritical && threshold!.isLowStock(total);

    final Color stripeTop;
    final Color stripeBottom;
    final Color badgeColor;

    if (isCritical) {
      stripeTop = Colors.red.shade400;
      stripeBottom = Colors.red.shade200;
      badgeColor = Colors.red.withValues(alpha: 0.3);
    } else if (isLowStock) {
      stripeTop = Colors.orange.shade400;
      stripeBottom = Colors.orange.shade200;
      badgeColor = Colors.orange.withValues(alpha: 0.3);
    } else {
      stripeTop = Colors.brown.shade400;
      stripeBottom = Colors.brown.shade200;
      badgeColor = theme.colorScheme.primary.withValues(alpha: 0.3);
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: theme.dividerColor.withOpacity(0.3),
          width: 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: 4,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [stripeTop, stripeBottom],
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        name,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.2,
                        ),
                      ),
                      const SizedBox(height: 12),
                      CombinedLocationBadge(
                        barQuantity: barQuantity,
                        storageQuantity: storageQuantity,
                        unit: unit,
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(
                width: 76,
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: badgeColor),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Two-decimal totals and large text scales both outgrow
                      // the fixed 76px badge; shrink rather than ellipsize,
                      // since a clipped quantity reads as a smaller one.
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            totalStr,
                            style: theme.textTheme.headlineMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              height: 1.1,
                              letterSpacing: -0.5,
                            ),
                            maxLines: 1,
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        unit,
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class CombinedLocationBadge extends StatelessWidget {
  final double barQuantity;
  final double storageQuantity;
  final String unit;

  const CombinedLocationBadge({
    super.key,
    required this.barQuantity,
    required this.storageQuantity,
    required this.unit,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: Theme.of(context).dividerColor.withOpacity(0.3),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 0),
        child: IntrinsicHeight(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.fromLTRB(8, 8, 6, 8),
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(10),
                      bottomLeft: Radius.circular(10),
                    ),
                    color: StockOverviewLocationColors.barFill,
                  ),
                  child: Text(
                    '${formatQuantity(barQuantity)} $unit',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: StockOverviewLocationColors.barForeground,
                        ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
              Container(width: 2, color: Colors.brown.withValues(alpha: 0.25)),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.fromLTRB(6, 8, 8, 8),
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.only(
                      topRight: Radius.circular(10),
                      bottomRight: Radius.circular(10),
                    ),
                    color: StockOverviewLocationColors.storageFill,
                  ),
                  child: Text(
                    '${formatQuantity(storageQuantity)} $unit',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: StockOverviewLocationColors.storageForeground,
                        ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

