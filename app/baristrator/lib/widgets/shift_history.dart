import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../bloc/inventory/inventory_cubit.dart';
import '../bloc/inventory/inventory_state.dart';
import '../bloc/shift/shift_cubit.dart';
import '../models/inventory_item.dart';
import '../models/shift.dart';
import '../models/shift_cost_entry.dart';
import '../utils/parse_decimal_input.dart';
import '../utils/sale_correction_inventory_sync.dart';
import '../utils/shift_sale_row_match.dart';
import 'app_button.dart';
import 'app_modal_bottom_sheet.dart';
import 'manager_sale_correction_dialog.dart';
import 'shift_add_cost_sheet.dart';
import 'shift_detail_rows.dart';
import 'square_stretch.dart';

/// A single shift row in the "Nedavne smjene" list. Tapping opens a bottom sheet
/// with full closed-shift details (same UI as the manager shifts tab).
class ShiftHistoryCard extends StatelessWidget {
  const ShiftHistoryCard({
    super.key,
    required this.shift,
    required this.venueId,
    required this.userName,
  });

  final Shift shift;
  final String venueId;
  final String? userName;

  static const double _cardPadding = 14;
  static const double _iconSize = 40;
  static const double _iconGap = 12;
  static const double _badgeGap = 8;

  static const TextStyle _dateStyle = TextStyle(
    fontWeight: FontWeight.w600,
    fontSize: 14,
  );

  static const TextStyle _metaStyle = TextStyle(
    fontSize: 12,
  );

  static const TextStyle _badgeTextStyle = TextStyle(
    fontWeight: FontWeight.w600,
    fontSize: 12,
  );

  static double _statusBadgeWidth({
    required String statusLabel,
    required Color statusColor,
    required TextScaler textScaler,
    required TextDirection textDirection,
  }) {
    return measureShiftDetailTextWidth(
          text: statusLabel,
          style: _badgeTextStyle.copyWith(color: statusColor),
          textScaler: textScaler,
          textDirection: textDirection,
        ) +
        20; // horizontal padding inside badge
  }

  static bool _shouldStackStatusBadge({
    required double cardWidth,
    required TextScaler textScaler,
    required TextDirection textDirection,
    required String dateLabel,
    required String? openedByName,
    required String timeLabel,
    required String statusLabel,
    required Color statusColor,
  }) {
    final contentWidth = cardWidth - (_cardPadding * 2) - _iconSize - _iconGap;
    if (contentWidth <= 0) return true;

    final badgeWidth = _statusBadgeWidth(
      statusLabel: statusLabel,
      statusColor: statusColor,
      textScaler: textScaler,
      textDirection: textDirection,
    );
    final middleMaxWidth = contentWidth - badgeWidth - _badgeGap;
    if (middleMaxWidth <= 0) return true;

    final lines = <String>[
      dateLabel,
      if (openedByName != null && openedByName.isNotEmpty) openedByName,
      timeLabel,
    ];

    for (final line in lines) {
      final style = line == dateLabel
          ? _dateStyle
          : _metaStyle.copyWith(color: Colors.grey[600]);
      final lineWidth = measureShiftDetailTextWidth(
        text: line,
        style: style,
        textScaler: textScaler,
        textDirection: textDirection,
      );
      final rowWidth = line == dateLabel
          ? lineWidth
          : lineWidth + 12 + 4; // icon + gap for meta rows
      if (rowWidth > middleMaxWidth) return true;
    }

    return false;
  }

  Widget _buildStatusBadge(String statusLabel, Color statusColor) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: statusColor.withOpacity(0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Text(
          statusLabel,
          maxLines: 1,
          softWrap: false,
          style: _badgeTextStyle.copyWith(
            color: statusColor,
            height: 1.0,
            leadingDistribution: TextLeadingDistribution.even,
          ),
        ),
      ),
    );
  }

  Widget _buildDetailsColumn({
    required String dateLabel,
    required String? openedByName,
    required String timeLabel,
    required bool stackStatusBelow,
    required String statusLabel,
    required Color statusColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          dateLabel,
          style: _dateStyle,
        ),
        if (openedByName != null && openedByName.isNotEmpty) ...[
          const SizedBox(height: 2),
          Row(
            children: [
              Icon(Icons.person_outline, size: 12, color: Colors.grey[600]),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  openedByName,
                  style: _metaStyle.copyWith(color: Colors.grey[600]),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 2),
        Row(
          children: [
            Icon(Icons.schedule, size: 12, color: Colors.grey[600]),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                timeLabel,
                style: _metaStyle.copyWith(color: Colors.grey[600]),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),
          ],
        ),
        if (stackStatusBelow) ...[
          const SizedBox(height: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildStatusBadge(statusLabel, statusColor),
            ],
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('dd.MM.yyyy');
    final timeFormat = DateFormat('HH:mm');
    final diff = shift.difference ?? 0;
    final absDiff = diff.abs();
    final resultStatus = shift.resultStatus;

    Color statusColor;
    String statusLabel;
    switch (resultStatus) {
      case 'ok':
        statusColor = Colors.green;
        statusLabel = 'OK';
        break;
      case 'surplus':
        statusColor = Colors.orange;
        statusLabel = 'Višak ${absDiff.toStringAsFixed(2)} KM';
        break;
      case 'shortage':
        statusColor = Colors.red;
        statusLabel = 'Manjak ${absDiff.toStringAsFixed(2)} KM';
        break;
      default:
        statusColor = Colors.grey;
        statusLabel = 'Nepoznato';
    }

    final dateLabel = dateFormat.format(shift.startTime.toLocal());
    final timeLabel =
        '${timeFormat.format(shift.startTime.toLocal())} - ${shift.endTime != null ? timeFormat.format(shift.endTime!.toLocal()) : '?'}';
    final openedByName = shift.openedByName;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Theme.of(context).dividerColor.withValues(alpha: 0.2),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => showClosedShiftBottomSheet(
            context,
            shift: shift,
            venueId: venueId,
            userName: userName,
          ),
          child: Padding(
            padding: const EdgeInsets.all(_cardPadding),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final textScaler = MediaQuery.textScalerOf(context);
                final textDirection = Directionality.of(context);
                final stackStatusBelow = _shouldStackStatusBadge(
                  cardWidth: constraints.maxWidth,
                  textScaler: textScaler,
                  textDirection: textDirection,
                  dateLabel: dateLabel,
                  openedByName: openedByName,
                  timeLabel: timeLabel,
                  statusLabel: statusLabel,
                  statusColor: statusColor,
                );

                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: _iconSize,
                      height: _iconSize,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: statusColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        Icons.receipt_long,
                        color: statusColor,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: _iconGap),
                    Expanded(
                      child: _buildDetailsColumn(
                        dateLabel: dateLabel,
                        openedByName: openedByName,
                        timeLabel: timeLabel,
                        stackStatusBelow: stackStatusBelow,
                        statusLabel: statusLabel,
                        statusColor: statusColor,
                      ),
                    ),
                    if (!stackStatusBelow)
                      _buildStatusBadge(statusLabel, statusColor),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Swipe-to-delete wrapper for [ShiftHistoryCard] in Nedavne smjene lists.
class DismissibleShiftHistoryCard extends StatelessWidget {
  const DismissibleShiftHistoryCard({
    super.key,
    required this.shift,
    required this.venueId,
    required this.userName,
    this.onDeleted,
  });

  final Shift shift;
  final String venueId;
  final String? userName;
  final VoidCallback? onDeleted;

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: Key(shift.id),
      direction: DismissDirection.endToStart,
      confirmDismiss: (direction) async {
        final confirmed = await showDialog<bool>(
              context: context,
              builder: (dialogContext) {
                return AlertDialog(
                  backgroundColor:
                      Theme.of(dialogContext).scaffoldBackgroundColor,
                  title: const Text('Obriši smjenu'),
                  content: const Text(
                    'Jeste li sigurni da želite obrisati ovu završenu smjenu?',
                  ),
                  actions: [
                    AppButton(
                      label: 'Odustani',
                      variant: AppButtonVariant.cancel,
                      onPressed: () => Navigator.of(dialogContext).pop(false),
                    ),
                    const SizedBox(height: 16),
                    AppButton(
                      label: 'Obriši',
                      variant: AppButtonVariant.destructive,
                      onPressed: () => Navigator.of(dialogContext).pop(true),
                    ),
                  ],
                );
              },
            ) ??
            false;
        if (!confirmed) return false;

        final cubit = context.read<ShiftCubit>();
        final messenger = ScaffoldMessenger.of(context);
        try {
          await cubit.deleteCompletedShift(shift.id, venueId);
          onDeleted?.call();
          messenger.showSnackBar(
            const SnackBar(
              content: Text('Smjena je uspješno obrisana'),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 2),
            ),
          );
          return true;
        } catch (e) {
          messenger.showSnackBar(
            SnackBar(
              content: Text(
                e.toString().replaceAll('Exception: ', ''),
              ),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 3),
            ),
          );
          return false;
        }
      },
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: Colors.red,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(
          Icons.delete,
          color: Colors.white,
          size: 32,
        ),
      ),
      child: ShiftHistoryCard(
        shift: shift,
        venueId: venueId,
        userName: userName,
      ),
    );
  }
}

Future<void> showClosedShiftBottomSheet(
  BuildContext context, {
  required Shift shift,
  required String venueId,
  required String? userName,
}) async {
  final shiftCubit = context.read<ShiftCubit>();
  final inventoryCubit = context.read<InventoryCubit>();
  await showAppModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
    useRouteSafeArea: false,
    extraBottomPadding: 0,
    builder: (modalContext) {
      // The bottom sheet is a separate route; make sure it can access the same cubits.
      return MultiBlocProvider(
        providers: [
          BlocProvider<ShiftCubit>.value(value: shiftCubit),
          BlocProvider<InventoryCubit>.value(value: inventoryCubit),
        ],
        child: Container(
          height: MediaQuery.of(modalContext).size.height * 0.9,
          decoration: BoxDecoration(
            color: Theme.of(modalContext).scaffoldBackgroundColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: SafeArea(
            bottom: false,
            child: Column(
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(top: 12),
                    decoration: BoxDecoration(
                      color: Colors.grey[400],
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: ClosedShiftLoader(
                    venueId: venueId,
                    userName: userName,
                    shiftId: shift.id,
                    initialShift: shift,
                    modalContext: modalContext,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// One sellable line the manager can attach to a closed shift (matches RPC / correction dialog).
class ClosedShiftSaleAddCandidate {
  const ClosedShiftSaleAddCandidate({
    required this.inventoryItemId,
    required this.itemName,
    required this.price,
    required this.unit,
  });

  final String inventoryItemId;
  final String itemName;
  final double price;
  final String unit;
}

/// Flattened sellables for "Dodaj artikl" — bar sellables and menu (recipe) items.
List<ClosedShiftSaleAddCandidate> buildClosedShiftSaleAddCandidates(
  List<InventoryItem> items,
) {
  final out = <ClosedShiftSaleAddCandidate>[];
  for (final item in items) {
    if (!item.active || item.location != Location.bar) {
      continue;
    }
    final isBarSellable = item.inventoryType == InventoryType.sellable;
    final isMenuItem = item.inventoryType == InventoryType.recipe;
    if (!isBarSellable && !isMenuItem) {
      continue;
    }
    if (item.isLiquidSellable) {
      for (final o in item.servingOptions.where(
        (x) => x.active && x.servingSize > 0 && x.price > 0,
      )) {
        out.add(
          ClosedShiftSaleAddCandidate(
            inventoryItemId: item.id,
            itemName: '${item.name} (${o.label})',
            price: o.price,
            unit: o.label,
          ),
        );
      }
    } else if (item.price != null && item.price! > 0) {
      out.add(
        ClosedShiftSaleAddCandidate(
          inventoryItemId: item.id,
          itemName: item.name,
          price: item.price!,
          unit: item.unit,
        ),
      );
    }
  }
  out.sort(
    (a, b) => a.itemName.toLowerCase().compareTo(b.itemName.toLowerCase()),
  );
  return out;
}

Future<void> _runBlockingLoader(
  BuildContext context,
  Future<void> Function() job,
) async {
  if (!context.mounted) return;
  final navigator = Navigator.of(context, rootNavigator: true);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    useRootNavigator: true,
    builder: (loaderCtx) {
      return PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            children: [
              const SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Text(
                  'Molimo pričekajte…',
                  style: Theme.of(loaderCtx).textTheme.bodyLarge,
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
  try {
    await job();
  } finally {
    if (context.mounted) {
      navigator.pop();
    }
  }
}

Future<void> runClosedShiftAddSaleFlow(
  BuildContext context, {
  required String venueId,
  required String shiftId,
  required String? userName,
  required ClosedShiftSaleAddCandidate candidate,
  VoidCallback? onApplied,
}) async {
  var currentNetSold = 0.0;
  await _runBlockingLoader(context, () async {
    final rows = await context.read<ShiftCubit>().getShiftSalesDetail(shiftId);
    for (final r in rows) {
      if (shiftSaleRowMatches(
        r,
        inventoryItemId: candidate.inventoryItemId,
        itemName: candidate.itemName,
        price: candidate.price,
        unit: candidate.unit,
      )) {
        currentNetSold = (r['sold'] as num).toDouble();
        break;
      }
    }
  });
  if (!context.mounted) return;
  await _showManagerSaleCorrectionDialog(
    context,
    venueId: venueId,
    userName: userName,
    shiftId: shiftId,
    inventoryItemId: candidate.inventoryItemId,
    itemName: candidate.itemName,
    price: candidate.price,
    unit: candidate.unit,
    currentNetSold: currentNetSold,
    onApplied: onApplied,
  );
}

Future<void> onClosedShiftAddSaleArticlePressed(
  BuildContext context, {
  required String venueId,
  required Shift shift,
  required String? userName,
  VoidCallback? onSaleCorrectionApplied,
}) async {
  final invCubit = context.read<InventoryCubit>();
  var state = invCubit.state;
  if (state is! InventoryLoaded) {
    await invCubit.refreshInventory(venueId);
    state = invCubit.state;
  }
  if (!context.mounted) return;
  if (state is! InventoryLoaded) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Inventar nije učitan. Osvježite pa pokušajte ponovo.',
          ),
        ),
      );
    }
    return;
  }
  final candidates = buildClosedShiftSaleAddCandidates(state.items);
  if (candidates.isEmpty) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nema dostupnih artikala za prodaju s cijenom.'),
        ),
      );
    }
    return;
  }
  final picked = await showAppModalBottomSheet<ClosedShiftSaleAddCandidate>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    useRouteSafeArea: false,
    extraBottomPadding: 0,
    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
    builder: (sheetCtx) {
      final theme = Theme.of(sheetCtx);
      return LayoutBuilder(
        builder: (context, constraints) {
          return SizedBox(
            height: constraints.maxHeight,
            child: Material(
              color: theme.scaffoldBackgroundColor,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(20)),
              clipBehavior: Clip.antiAlias,
              child: _PickClosedShiftSaleItemSheet(candidates: candidates),
            ),
          );
        },
      );
    },
  );
  if (picked == null || !context.mounted) return;
  await runClosedShiftAddSaleFlow(
    context,
    venueId: venueId,
    shiftId: shift.id,
    userName: userName,
    candidate: picked,
    onApplied: onSaleCorrectionApplied,
  );
}

Future<void> onClosedShiftAddCostPressed(
  BuildContext context, {
  required String venueId,
  required Shift shift,
  VoidCallback? onSaleCorrectionApplied,
}) async {
  final cubit = context.read<ShiftCubit>();
  final result = await showShiftAddCostSheet(context);
  if (result == null || !context.mounted) return;

  try {
    await cubit.addForgottenShiftCost(
      shiftId: shift.id,
      venueId: venueId,
      type: result.type,
      amount: result.amount,
      description: result.description,
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Trošak je dodan i obračun je ažuriran.')),
    );
    onSaleCorrectionApplied?.call();
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Nije moguće dodati trošak: $e')),
    );
  }
}

Future<void> onClosedShiftEditCostPressed(
  BuildContext context, {
  required String venueId,
  required Shift shift,
  required ShiftCostEntry entry,
  VoidCallback? onSaleCorrectionApplied,
}) async {
  final cubit = context.read<ShiftCubit>();
  final result = await showShiftEditCostSheet(context, entry: entry);
  if (result == null || !context.mounted) return;

  try {
    await cubit.updateCompletedShiftCostEntry(
      shiftId: shift.id,
      venueId: venueId,
      entryId: entry.id,
      amount: result.amount,
      description: result.description,
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Trošak je ažuriran i obračun je preračunat.'),
      ),
    );
    onSaleCorrectionApplied?.call();
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Nije moguće urediti trošak: $e')),
    );
  }
}

Future<void> onClosedShiftDeleteCostPressed(
  BuildContext context, {
  required String venueId,
  required Shift shift,
  required ShiftCostEntry entry,
  VoidCallback? onSaleCorrectionApplied,
}) async {
  final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            backgroundColor: Theme.of(dialogContext).scaffoldBackgroundColor,
            title: const Text('Obriši trošak'),
            content: Text(
              'Jeste li sigurni da želite obrisati trošak od '
              '${entry.amount.toStringAsFixed(2)} KM?',
            ),
            actions: [
              AppButton(
                label: 'Odustani',
                variant: AppButtonVariant.cancel,
                onPressed: () => Navigator.of(dialogContext).pop(false),
              ),
              const SizedBox(height: 16),
              AppButton(
                label: 'Obriši',
                variant: AppButtonVariant.destructive,
                onPressed: () => Navigator.of(dialogContext).pop(true),
              ),
            ],
          );
        },
      ) ??
      false;
  if (!confirmed || !context.mounted) return;

  final cubit = context.read<ShiftCubit>();
  try {
    await cubit.deleteCompletedShiftCostEntry(
      shiftId: shift.id,
      venueId: venueId,
      entryId: entry.id,
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Trošak je obrisan i obračun je preračunat.'),
      ),
    );
    onSaleCorrectionApplied?.call();
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Nije moguće obrisati trošak: $e')),
    );
  }
}

class _PickClosedShiftSaleItemSheet extends StatefulWidget {
  const _PickClosedShiftSaleItemSheet({required this.candidates});

  final List<ClosedShiftSaleAddCandidate> candidates;

  @override
  State<_PickClosedShiftSaleItemSheet> createState() =>
      _PickClosedShiftSaleItemSheetState();
}

class _PickClosedShiftSaleItemSheetState
    extends State<_PickClosedShiftSaleItemSheet> {
  final TextEditingController _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  List<ClosedShiftSaleAddCandidate> get _filtered {
    final q = _query.text.trim().toLowerCase();
    if (q.isEmpty) return widget.candidates;
    return widget.candidates
        .where((c) => c.itemName.toLowerCase().contains(q))
        .toList();
  }

  /// Matches [HomeTab] `_buildSearchField` styling.
  Widget _buildAddSaleSearchField(BuildContext context) {
    final theme = Theme.of(context);
    const fieldHeight = 48.0;
    final searchQuery = _query.text.toLowerCase();
    final textStyle = theme.textTheme.bodyMedium?.copyWith(
      fontSize: 15,
      height: 1.0,
      leadingDistribution: TextLeadingDistribution.even,
    );
    return Container(
      height: fieldHeight,
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: theme.dividerColor.withValues(alpha: 0.2),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 6,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: TextField(
        controller: _query,
        textAlignVertical: TextAlignVertical.center,
        style: textStyle,
        decoration: InputDecoration(
          hintText: 'Pretraži...',
          hintStyle: textStyle?.copyWith(
            color: theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.7),
          ),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
          isDense: true,
          prefixIcon: Icon(
            Icons.search,
            color: theme.iconTheme.color?.withValues(alpha: 0.7),
            size: 20,
          ),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 44,
            minHeight: fieldHeight,
          ),
          suffixIcon: searchQuery.isNotEmpty
              ? IconButton(
                  icon: Icon(
                    Icons.clear,
                    color: theme.iconTheme.color?.withValues(alpha: 0.7),
                    size: 20,
                  ),
                  onPressed: () {
                    _query.clear();
                    setState(() {});
                  },
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 44,
                    minHeight: fieldHeight,
                  ),
                )
              : null,
          suffixIconConstraints: const BoxConstraints(
            minWidth: 44,
            minHeight: fieldHeight,
          ),
        ),
        onChanged: (_) => setState(() {}),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppBar(
          automaticallyImplyLeading: false,
          title: const Text('Odaberite artikl'),
          actions: [
            IconButton(
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close),
              tooltip: 'Zatvori',
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: _buildAddSaleSearchField(context),
        ),
        Expanded(
          child: _filtered.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Nema artikala koji odgovaraju pretrazi.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey[600]),
                    ),
                  ),
                )
              : ListView.builder(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  itemCount: _filtered.length,
                  itemBuilder: (context, i) {
                    final c = _filtered[i];
                    final theme = Theme.of(context);
                    final isPour =
                        c.itemName.contains('(') && c.itemName.contains(')');
                    final icon = isPour
                        ? Icons.local_bar_outlined
                        : Icons.shopping_cart_outlined;
                    final iconColor =
                        isPour ? Colors.amber.shade800 : Colors.green.shade700;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => Navigator.of(context).pop(c),
                          borderRadius: BorderRadius.circular(12),
                          child: Ink(
                            decoration: BoxDecoration(
                              color: theme.cardColor,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color:
                                    theme.dividerColor.withValues(alpha: 0.25),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.04),
                                  blurRadius: 4,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: iconColor.withValues(
                                        alpha: 0.12,
                                      ),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Icon(
                                      icon,
                                      color: iconColor,
                                      size: 22,
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          c.itemName,
                                          style: theme.textTheme.bodyLarge
                                              ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                            height: 1.25,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${c.price.toStringAsFixed(2)} KM · ${c.unit}',
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                            color: theme
                                                .textTheme.bodyMedium?.color
                                                ?.withValues(alpha: 0.65),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    color: theme.iconTheme.color
                                        ?.withValues(alpha: 0.35),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

typedef _ClosedShiftData = ({
  Shift shift,
  List<Map<String, dynamic>> items,
  List<ShiftCostEntry> costs,
});

/// Reloadable closed-shift body so manager sale corrections refresh totals.
class ClosedShiftLoader extends StatefulWidget {
  const ClosedShiftLoader({
    super.key,
    required this.venueId,
    required this.userName,
    required this.shiftId,
    required this.initialShift,
    required this.modalContext,
  });

  final String venueId;
  final String? userName;
  final String shiftId;

  /// Row from history list; used if [getShiftById] fails (e.g. purge race, API).
  final Shift initialShift;
  final BuildContext modalContext;

  @override
  State<ClosedShiftLoader> createState() => _ClosedShiftLoaderState();
}

class _ClosedShiftLoaderState extends State<ClosedShiftLoader> {
  bool _loading = true;
  Object? _error;
  _ClosedShiftData? _data;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final cubit = context.read<ShiftCubit>();
      Shift shift;
      try {
        shift = await cubit.getShiftById(widget.shiftId);
      } catch (_) {
        shift = _data?.shift ?? widget.initialShift;
      }
      final items = await cubit.getShiftSalesDetail(widget.shiftId);
      final costs = await cubit.getCostEntries(widget.shiftId);
      if (!mounted) return;
      setState(() {
        _data = (shift: shift, items: items, costs: costs);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  void _reload() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _fetch();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.error_outline, size: 48, color: Colors.red[300]),
              const SizedBox(height: 16),
              Text(
                'Nije moguće učitati podatke smjene',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.grey[700],
                  fontSize: 16,
                ),
              ),
              if (kDebugMode && _error != null) ...[
                const SizedBox(height: 12),
                SelectableText(
                  _error.toString(),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey[600],
                  ),
                ),
              ],
              const SizedBox(height: 24),
              TextButton(
                onPressed: () => Navigator.pop(widget.modalContext),
                child: const Text('Zatvori'),
              ),
            ],
          ),
        ),
      );
    }

    final data = _data!;
    return ClosedShiftDetailContent(
      venueId: widget.venueId,
      userName: widget.userName,
      shift: data.shift,
      itemDetails: data.items,
      costEntries: data.costs,
      enableManagerSaleCorrection: true,
      onSaleCorrectionApplied: _reload,
      bottomButton: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: AppButton(
          label: 'Zatvori',
          icon: Icons.close,
          variant: AppButtonVariant.cancel,
          fullWidth: false,
          onPressed: () => Navigator.pop(widget.modalContext),
        ),
      ),
    );
  }
}

/// Reusable closed-shift detail (result banner, times, calculation, sold items, costs).
class ClosedShiftDetailContent extends StatelessWidget {
  const ClosedShiftDetailContent({
    super.key,
    required this.venueId,
    required this.userName,
    required this.shift,
    required this.itemDetails,
    required this.costEntries,
    required this.bottomButton,
    this.scrollable = true,
    this.enableManagerSaleCorrection = false,
    this.onSaleCorrectionApplied,
  });

  final String venueId;
  final String? userName;
  final Shift shift;
  final List<Map<String, dynamic>> itemDetails;
  final List<ShiftCostEntry> costEntries;
  final Widget bottomButton;
  final bool scrollable;
  final bool enableManagerSaleCorrection;
  final VoidCallback? onSaleCorrectionApplied;

  @override
  Widget build(BuildContext context) {
    final dateTimeFormat = DateFormat('dd.MM.yyyy HH:mm');
    final diff = shift.difference ?? 0;
    final absDiff = diff.abs();
    final resultStatus = shift.resultStatus;

    Color resultColor;
    IconData resultIcon;
    String resultLabel;
    switch (resultStatus) {
      case 'ok':
        resultColor = Colors.green;
        resultIcon = Icons.check_circle;
        resultLabel = 'Smjena u redu';
        break;
      case 'surplus':
        resultColor = Colors.orange;
        resultIcon = Icons.warning_amber_rounded;
        resultLabel = 'Višak: ${absDiff.toStringAsFixed(2)} KM';
        break;
      case 'shortage':
        resultColor = Colors.red;
        resultIcon = Icons.error_outline;
        resultLabel = 'Manjak: ${absDiff.toStringAsFixed(2)} KM';
        break;
      default:
        resultColor = Colors.grey;
        resultIcon = Icons.help_outline;
        resultLabel = 'Nepoznato';
    }

    final soldItems = itemDetails.where((d) => (d['sold'] as num) > 0).toList();

    final content = [
      // Result banner
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: resultColor.withOpacity(0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: resultColor.withOpacity(0.4), width: 2),
        ),
        child: Column(
          children: [
            Icon(resultIcon, color: resultColor, size: 48),
            const SizedBox(height: 12),
            Text(
              resultLabel,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: resultColor,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),

      // Time info
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: Theme.of(context).dividerColor.withOpacity(0.3),
          ),
        ),
        child: Column(
          children: [
            ShiftInfoRow(
              label: 'Započeto',
              value: dateTimeFormat.format(shift.startTime.toLocal()),
              icon: Icons.play_arrow,
            ),
            const SizedBox(height: 10),
            ShiftInfoRow(
              label: 'Završeno',
              value: shift.endTime != null
                  ? dateTimeFormat.format(shift.endTime!.toLocal())
                  : '-',
              icon: Icons.stop,
            ),
            const SizedBox(height: 10),
            ShiftInfoRow(
              label: 'Otvorio/la',
              value: shift.openedByName ?? 'Nepoznato',
              icon: Icons.person_outline,
            ),
            if ((shift.closeShiftAllowedUserName ?? '').trim().isNotEmpty) ...[
              const SizedBox(height: 10),
              ShiftInfoRow(
                label: 'Ispomoć',
                value: shift.closeShiftAllowedUserName!.trim(),
                icon: Icons.person_outline,
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 16),

      // Calculation breakdown
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: Theme.of(context).dividerColor.withOpacity(0.3),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Obračun',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.grey[500],
              ),
            ),
            const SizedBox(height: 16),
            ShiftCalcRow(
              label: 'Početni novac',
              value: '${shift.startingMoney.toStringAsFixed(2)} KM',
              valueColor: null,
              onValueTap: enableManagerSaleCorrection
                  ? () => _showEditShiftStartingMoneySheet(
                        context,
                        venueId: venueId,
                        shift: shift,
                        userName: userName,
                        onDone: onSaleCorrectionApplied,
                      )
                  : null,
            ),
            const SizedBox(height: 8),
            ShiftCalcRow(
              label: 'Bruto iznos (prodaja)',
              value: '+ ${(shift.expectedMoney ?? 0).toStringAsFixed(2)} KM',
              valueColor: Colors.green[700],
            ),
            const SizedBox(height: 8),
            ShiftCalcRow(
              label: 'Trošak (rashod)',
              value: '- ${(shift.cost ?? 0).toStringAsFixed(2)} KM',
              valueColor: Colors.red[700],
            ),
            Divider(
              color: Theme.of(context).dividerColor.withOpacity(0.5),
              height: 24,
            ),
            ShiftCalcRow(
              label: 'Izračunati iznos',
              value: '${shift.calculatedAmount.toStringAsFixed(2)} KM',
              valueColor: null,
              bold: true,
            ),
            const SizedBox(height: 8),
            ShiftCalcRow(
              label: 'Stvarna gotovina',
              value: '${(shift.totalMoney ?? 0).toStringAsFixed(2)} KM',
              valueColor: null,
              bold: true,
              onValueTap: enableManagerSaleCorrection
                  ? () => _showEditShiftTotalMoneySheet(
                        context,
                        venueId: venueId,
                        shift: shift,
                        userName: userName,
                        onDone: onSaleCorrectionApplied,
                      )
                  : null,
            ),
            Divider(
              color: Theme.of(context).dividerColor.withOpacity(0.5),
              height: 24,
            ),
            ShiftCalcRow(
              label: 'Razlika',
              value: '${absDiff.toStringAsFixed(2)} KM',
              valueColor: resultColor,
              bold: true,
            ),
          ],
        ),
      ),

      // Sold items detail
      if (soldItems.isNotEmpty || enableManagerSaleCorrection) ...[
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Theme.of(context).dividerColor.withOpacity(0.3),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ShiftSectionHeader(
                title: 'Prodati artikli',
                actionLabel:
                    enableManagerSaleCorrection ? 'Dodaj prodaju' : null,
                onAction: enableManagerSaleCorrection
                    ? () => onClosedShiftAddSaleArticlePressed(
                          context,
                          venueId: venueId,
                          shift: shift,
                          userName: userName,
                          onSaleCorrectionApplied: onSaleCorrectionApplied,
                        )
                    : null,
              ),
              if (soldItems.isEmpty && enableManagerSaleCorrection) ...[
                const SizedBox(height: 8),
                Text(
                  'Nema evidentiranih prodaja. Možete dodati zaboravljeni artikl.',
                  style: TextStyle(fontSize: 13, color: Colors.grey[600]),
                ),
              ],
              const SizedBox(height: 12),
              ...soldItems.map((item) {
                final sold = (item['sold'] as num).toDouble();
                final price = (item['price'] as num).toDouble();
                final revenue = (item['revenue'] as num).toDouble();
                final inventoryItemId =
                    item['inventory_item_id'] as String? ?? '';
                final qtyLabel =
                    '${sold.toStringAsFixed(sold % 1 == 0 ? 0 : 1)} × ${price.toStringAsFixed(2)}';
                final itemName = item['item_name'] as String;
                final details = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      itemName,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      qtyLabel,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[600],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${revenue.toStringAsFixed(2)} KM',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.green[700],
                      ),
                    ),
                  ],
                );
                final showEdit =
                    enableManagerSaleCorrection && inventoryItemId.isNotEmpty;
                final textScale = MediaQuery.textScalerOf(context).scale(1);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: showEdit
                      ? TrailingMatchSquare(
                          gap: 12,
                          minSide: 36,
                          minBodyWidth: 96,
                          maxSideFraction: 0.25,
                          preferredSide: 36 * textScale,
                          body: details,
                          square: _ShiftRoundedActionButton(
                            icon: Icons.edit_outlined,
                            tooltip: 'Ispravka prodaje (menadžer)',
                            fill: true,
                            onPressed: () async {
                              await _showManagerSaleCorrectionDialog(
                                context,
                                venueId: venueId,
                                userName: userName,
                                shiftId: shift.id,
                                inventoryItemId: inventoryItemId,
                                itemName: itemName,
                                price: price,
                                unit: item['unit'] as String? ?? 'pcs',
                                currentNetSold: sold,
                                onApplied: onSaleCorrectionApplied,
                              );
                            },
                          ),
                        )
                      : details,
                );
              }),
            ],
          ),
        ),
      ],

      if (costEntries.isNotEmpty || enableManagerSaleCorrection) ...[
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Theme.of(context).dividerColor.withOpacity(0.3),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ShiftSectionHeader(
                title: 'Evidentirani troškovi',
                actionLabel:
                    enableManagerSaleCorrection ? 'Dodaj trošak' : null,
                onAction: enableManagerSaleCorrection
                    ? () => onClosedShiftAddCostPressed(
                          context,
                          venueId: venueId,
                          shift: shift,
                          onSaleCorrectionApplied: onSaleCorrectionApplied,
                        )
                    : null,
              ),
              if (costEntries.isEmpty && enableManagerSaleCorrection) ...[
                const SizedBox(height: 8),
                Text(
                  'Nema evidentiranih troškova. Možete dodati zaboravljeni trošak.',
                  style: TextStyle(fontSize: 13, color: Colors.grey[600]),
                ),
              ],
              if (costEntries.isNotEmpty) ...[
                const SizedBox(height: 12),
                ...costEntries.map(
                  (entry) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _ShiftDetailCostEntryRow(
                      entry: entry,
                      dateTimeFormat: dateTimeFormat,
                      enableManagerActions: enableManagerSaleCorrection,
                      onEdit: enableManagerSaleCorrection
                          ? () => onClosedShiftEditCostPressed(
                                context,
                                venueId: venueId,
                                shift: shift,
                                entry: entry,
                                onSaleCorrectionApplied:
                                    onSaleCorrectionApplied,
                              )
                          : null,
                      onDelete: enableManagerSaleCorrection
                          ? () => onClosedShiftDeleteCostPressed(
                                context,
                                venueId: venueId,
                                shift: shift,
                                entry: entry,
                                onSaleCorrectionApplied:
                                    onSaleCorrectionApplied,
                              )
                          : null,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],

      const SizedBox(height: 32),
      bottomButton,
      const SizedBox(height: 24),
    ];

    if (scrollable) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: content,
      );
    }
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: content,
      ),
    );
  }
}

Future<void> _showManagerSaleCorrectionDialog(
  BuildContext context, {
  required String venueId,
  required String? userName,
  required String shiftId,
  required String inventoryItemId,
  required String itemName,
  required double price,
  required String unit,
  required double currentNetSold,
  VoidCallback? onApplied,
}) async {
  var barStockUnit = 'pcs';
  double? inventoryServingSize;
  final invState = context.read<InventoryCubit>().state;
  if (invState is InventoryLoaded) {
    for (final i in invState.items) {
      if (i.id == inventoryItemId) {
        barStockUnit = i.unit;
        if (i.isLiquidSellable) {
          for (final o in i.servingOptions.where((o) => o.active)) {
            if (o.label == unit) {
              inventoryServingSize = o.servingSize;
              break;
            }
          }
        }
        break;
      }
    }
  }

  final result = await showManagerSaleCorrectionDialog(
    context,
    itemName: itemName,
    price: price,
    unit: unit,
    currentNetSold: currentNetSold,
    barStockUnit: barStockUnit,
    // Every caller here corrects a shift that has already been closed.
    isActiveShift: false,
    inventoryServingSize: inventoryServingSize,
  );
  if (result == null) return;

  if (!context.mounted) return;
  final parsed = double.tryParse(result.qtyText);
  if (parsed == null || parsed < 0) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Unesite valjanu količinu (≥ 0).')),
    );
    return;
  }
  final delta = parsed - currentNetSold;
  if (delta == 0) return;

  final pre = precheckInventorySyncForSaleCorrection(
    invCubit: context.read<InventoryCubit>(),
    inventoryItemId: inventoryItemId,
    saleQuantityDelta: delta,
    saleUnit: unit,
  );
  if (pre.blocksSaleAdjustment && pre.error != null) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(pre.error!)),
    );
    return;
  }
  final invDeltaForSync = pre.invDelta;

  try {
    await context.read<ShiftCubit>().applyShiftSaleAdjustment(
          venueId: venueId,
          shiftId: shiftId,
          inventoryItemId: inventoryItemId,
          itemName: itemName,
          deltaQuantity: delta,
          price: price,
          unit: unit,
          reason: result.reasonText.isEmpty ? null : result.reasonText,
        );
    if (!context.mounted) return;

    if (pre.error == null && invDeltaForSync.abs() >= 1e-12) {
      DateTime? shiftStart;
      DateTime? shiftEnd;
      try {
        final shift = await context.read<ShiftCubit>().getShiftById(shiftId);
        shiftStart = shift.startTime;
        shiftEnd = shift.endTime;
      } catch (_) {}

      final stockErr = await applyInventorySyncAfterSaleCorrection(
        invCubit: context.read<InventoryCubit>(),
        venueId: venueId,
        inventoryItemId: inventoryItemId,
        inventoryDelta: invDeltaForSync,
        employeeName: userName,
        shiftId: shiftId,
        shiftStartTime: shiftStart,
        shiftEndTime: shiftEnd,
      );
      if (!context.mounted) return;
      if (stockErr != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Prodaja je ispravljena, ali zalihe nisu ažurirane: $stockErr',
            ),
            duration: const Duration(seconds: 5),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Ispravka je spremljena i zalihe su prilagođene.'),
          ),
        );
      }
    } else {
      final suffix = pre.error != null ? ' ${pre.error}' : '';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ispravka je spremljena.$suffix')),
      );
    }

    // Defer: avoid parent/FutureBuilder rebuild in the same frame as route/dialog teardown.
    final cb = onApplied;
    if (cb != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => cb());
    }
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$e')),
    );
  }
}

Future<void> _showEditShiftStartingMoneySheet(
  BuildContext context, {
  required String venueId,
  required Shift shift,
  required String? userName,
  VoidCallback? onDone,
}) async {
  final controller = TextEditingController(
    text: shift.startingMoney.toStringAsFixed(2),
  );

  await showAppModalBottomSheet<void>(
    context: context,
    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
    isScrollControlled: true,
    builder: (modalContext) {
      var saving = false;

      return StatefulBuilder(
        builder: (modalContext, setModalState) {
          Future<void> submit() async {
            if (saving) return;
            final parsed = tryParseDecimalInput(controller.text);
            if (parsed == null || parsed < 0) {
              ScaffoldMessenger.of(modalContext).showSnackBar(
                const SnackBar(content: Text('Unesite ispravan iznos.')),
              );
              return;
            }

            setModalState(() => saving = true);
            try {
              await context
                  .read<ShiftCubit>()
                  .updateCompletedShiftStartingMoney(
                    venueId: venueId,
                    shiftId: shift.id,
                    startingMoney: parsed,
                    userName: userName,
                  );
              onDone?.call();
              if (modalContext.mounted) {
                Navigator.pop(modalContext);
              }
            } catch (e) {
              if (!modalContext.mounted) return;
              setModalState(() => saving = false);
              ScaffoldMessenger.of(modalContext).showSnackBar(
                SnackBar(content: Text(e.toString())),
              );
            }
          }

          return AppModalScrollBody(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.account_balance_wallet_outlined,
                      color: Colors.brown[600],
                      size: 24,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Početni novac',
                        style: Theme.of(modalContext)
                            .textTheme
                            .titleLarge
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed:
                          saving ? null : () => Navigator.pop(modalContext),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: controller,
                  autofocus: true,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: const [
                    DecimalSeparatorInputFormatter(),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Iznos (KM)',
                    prefixIcon: Icon(Icons.numbers),
                  ),
                  onSubmitted: (_) => submit(),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: saving ? null : submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.brown[600],
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      saving ? 'Spremanje...' : 'Spremi',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}

Future<void> _showEditShiftTotalMoneySheet(
  BuildContext context, {
  required String venueId,
  required Shift shift,
  required String? userName,
  VoidCallback? onDone,
}) async {
  final controller = TextEditingController(
    text: (shift.totalMoney ?? 0).toStringAsFixed(2),
  );

  await showAppModalBottomSheet<void>(
    context: context,
    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
    isScrollControlled: true,
    builder: (modalContext) {
      var saving = false;

      return StatefulBuilder(
        builder: (modalContext, setModalState) {
          Future<void> submit() async {
            if (saving) return;
            final parsed = tryParseDecimalInput(controller.text);
            if (parsed == null || parsed < 0) {
              ScaffoldMessenger.of(modalContext).showSnackBar(
                const SnackBar(content: Text('Unesite ispravan iznos.')),
              );
              return;
            }

            setModalState(() => saving = true);
            try {
              await context.read<ShiftCubit>().updateCompletedShiftTotalMoney(
                    venueId: venueId,
                    shiftId: shift.id,
                    totalMoney: parsed,
                    userName: userName,
                  );
              onDone?.call();
              if (modalContext.mounted) {
                Navigator.pop(modalContext);
              }
            } catch (e) {
              if (!modalContext.mounted) return;
              setModalState(() => saving = false);
              ScaffoldMessenger.of(modalContext).showSnackBar(
                SnackBar(content: Text(e.toString())),
              );
            }
          }

          return AppModalScrollBody(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.payments_outlined,
                      color: Colors.brown[600],
                      size: 24,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Stvarna gotovina',
                        style: Theme.of(modalContext)
                            .textTheme
                            .titleLarge
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed:
                          saving ? null : () => Navigator.pop(modalContext),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: controller,
                  autofocus: true,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: const [
                    DecimalSeparatorInputFormatter(),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Iznos (KM)',
                    prefixIcon: Icon(Icons.numbers),
                  ),
                  onSubmitted: (_) => submit(),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: saving ? null : submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.brown[600],
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      saving ? 'Spremanje...' : 'Spremi',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}

/// Section title with an optional add action.
///
/// The action stays on the title's row when both fit. When the action is too
/// wide, it moves to the next line and its label wraps instead of crushing
/// the title into a few characters per line.
class _ShiftSectionHeader extends StatelessWidget {
  const _ShiftSectionHeader({
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final titleWidget = Text(
      title,
      style: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.bold,
        color: Theme.of(context).textTheme.bodyMedium?.color,
      ),
    );
    if (actionLabel == null || onAction == null) return titleWidget;

    return OverflowBar(
      spacing: 8,
      overflowSpacing: 4,
      alignment: MainAxisAlignment.spaceBetween,
      overflowAlignment: OverflowBarAlignment.start,
      children: [
        titleWidget,
        _HeaderAddButton(label: actionLabel!, onPressed: onAction!),
      ],
    );
  }
}

class _HeaderAddButton extends StatelessWidget {
  const _HeaderAddButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      style: TextButton.styleFrom(
        visualDensity: VisualDensity.compact,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      onPressed: onPressed,
      child: _HeaderAddLabel(label: label),
    );
  }
}

class _HeaderAddLabel extends StatelessWidget {
  const _HeaderAddLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(
            text: label,
            style: DefaultTextStyle.of(context).style,
          ),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 1,
        )..layout();
        final oneLineWidth = 20 + 8 + painter.width;
        painter.dispose();
        final wraps = constraints.maxWidth.isFinite &&
            oneLineWidth > constraints.maxWidth;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.add, size: 20),
            const SizedBox(width: 8),
            if (wraps) Flexible(child: Text(label)) else Text(label),
          ],
        );
      },
    );
  }
}

/// Single cost line on the closed-shift summary.
class _ShiftDetailCostEntryRow extends StatelessWidget {
  const _ShiftDetailCostEntryRow({
    required this.entry,
    required this.dateTimeFormat,
    this.enableManagerActions = false,
    this.onEdit,
    this.onDelete,
  });

  final ShiftCostEntry entry;
  final DateFormat dateTimeFormat;
  final bool enableManagerActions;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final isWithdrawal = entry.isWithdrawal;
    final typeColor = isWithdrawal ? Colors.orange[700]! : Colors.red[700]!;
    final typeLabel =
        isWithdrawal ? 'Povlačenje iz kase' : 'Neplaćena konzumacija';

    return LayoutBuilder(
      builder: (context, constraints) {
        final textScale = MediaQuery.textScalerOf(context).scale(1);
        final side = _costActionButtonSide(constraints.maxWidth, textScale);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    typeLabel,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (entry.description != null &&
                      entry.description!.trim().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        entry.description!.trim(),
                        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      'Uneseno: ${dateTimeFormat.format(entry.createdAt.toLocal())}',
                      style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${entry.amount.toStringAsFixed(2)} KM',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: typeColor,
                  ),
                ),
                if (enableManagerActions &&
                    (onEdit != null || onDelete != null)) ...[
                  const SizedBox(height: 6),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (onEdit != null)
                        _costActionButton(
                          side: side,
                          icon: Icons.edit_outlined,
                          tooltip: 'Uredi trošak',
                          onPressed: onEdit!,
                        ),
                      if (onEdit != null && onDelete != null)
                        const SizedBox(width: 8),
                      if (onDelete != null)
                        _costActionButton(
                          side: side,
                          icon: Icons.delete_outline,
                          tooltip: 'Obriši trošak',
                          iconColor: Colors.red[700],
                          borderColor: Colors.red[700]!.withValues(alpha: 0.45),
                          onPressed: onDelete!,
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ],
        );
      },
    );
  }
}

/// Edit and delete stay 36 at a normal font. They grow with the text scale,
/// but only half as fast as the sold-item edit button, and the pair stays
/// within 40% of the row so the expense text keeps its space.
double _costActionButtonSide(double rowWidth, double textScale) {
  const base = 36.0;
  const gap = 8.0;
  final preferred = base * (1 + (textScale - 1) * 0.5);
  if (!rowWidth.isFinite) return preferred < base ? base : preferred;

  final fitted = ((rowWidth * 0.4) - gap) / 2;
  if (fitted < base) return fitted < 0 ? 0 : fitted;
  if (preferred < base) return base;
  if (preferred > fitted) return fitted;
  return preferred;
}

Widget _costActionButton({
  required double side,
  required IconData icon,
  required String tooltip,
  required VoidCallback onPressed,
  Color? iconColor,
  Color? borderColor,
}) {
  return SizedBox(
    width: side,
    height: side,
    child: _ShiftRoundedActionButton(
      icon: icon,
      tooltip: tooltip,
      iconColor: iconColor,
      borderColor: borderColor,
      fill: true,
      onPressed: onPressed,
    ),
  );
}

/// Rounded square icon button used on closed-shift sold items and cost rows.
class _ShiftRoundedActionButton extends StatelessWidget {
  const _ShiftRoundedActionButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.iconColor,
    this.borderColor,
    this.fill = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final Color? iconColor;
  final Color? borderColor;

  /// Expands to the parent square and scales the icon with it.
  final bool fill;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = iconColor ??
        (theme.brightness == Brightness.dark
            ? Colors.brown[200]!
            : Colors.brown[600]!);
    final border = borderColor ?? theme.dividerColor.withValues(alpha: 0.35);
    final decoration = BoxDecoration(
      color: theme.cardColor,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: border),
    );

    final Widget iconChild = fill
        ? LayoutBuilder(
            builder: (context, constraints) {
              final side = constraints.biggest.shortestSide;
              return Padding(
                padding: EdgeInsets.all(side * 0.25),
                child: FittedBox(
                  fit: BoxFit.contain,
                  child: Icon(icon, size: 18, color: accent),
                ),
              );
            },
          )
        : Icon(icon, size: 18, color: accent);

    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(10),
          child: Ink(
            width: fill ? null : 36,
            height: fill ? null : 36,
            decoration: decoration,
            child: iconChild,
          ),
        ),
      ),
    );
  }
}
