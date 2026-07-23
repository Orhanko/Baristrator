import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../../bloc/auth/auth_cubit.dart';
import '../../../bloc/auth/auth_state.dart';
import '../../../bloc/inventory/inventory_cubit.dart';
import '../../../bloc/inventory/inventory_state.dart';
import '../../../bloc/shift/shift_cubit.dart';
import '../../../bloc/shift/shift_state.dart';
import '../../../models/inventory_item.dart';
import '../../../models/serving_option.dart';
import '../../../widgets/app_bar_filter_pill.dart';
import '../../../widgets/app_bar_square_action.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/quantity_stepper_field.dart';
import '../../../widgets/filter_sort_sheet.dart';
import '../../../utils/inventory_unit.dart';
import '../../../utils/parse_decimal_input.dart';
import '../../../utils/sale_correction_inventory_sync.dart';
import '../../../utils/shift_sale_row_match.dart';
import '../../../utils/user_facing_error.dart';
import '../../../widgets/app_modal_bottom_sheet.dart';
import '../../../widgets/correction_chooser.dart';
import '../../../widgets/inventory_stock_correction_dialog.dart';
import '../../../widgets/manager_sale_correction_dialog.dart';
import '../../../widgets/profile_avatar_button.dart';
import '../../../widgets/shift_detail_rows.dart';
import '../../../widgets/shift_start_snapshot_correction_dialog.dart';

/// Returns the icon that represents [category] in item cards and filter chips.
/// Category filters on home for which drag-reorder is allowed (subset of chips).
const _homeReorderCategoryFilters = <ItemCategory>{
  ItemCategory.topliNapitci,
  ItemCategory.gaziranoPrice,
  ItemCategory.negaziranoPrice,
  ItemCategory.zestokoPrice,
  ItemCategory.alkoholnoPrice,
};

IconData _itemCategoryIcon(ItemCategory cat) {
  switch (cat) {
    case ItemCategory.topliNapitci:
      return Icons.local_cafe;
    case ItemCategory.gaziranoPrice:
      return Icons.local_drink;
    case ItemCategory.negaziranoPrice:
      return Icons.water_drop;
    case ItemCategory.zestokoPrice:
      return Icons.liquor;
    case ItemCategory.alkoholnoPrice:
      return Icons.sports_bar;
    case ItemCategory.ostalo:
      return Icons.inventory_2_outlined;
  }
}

class HomeTab extends StatefulWidget {
  final String venueId;
  final String venueName;
  final String? userName;

  const HomeTab({
    super.key,
    required this.venueId,
    required this.venueName,
    this.userName,
  });

  @override
  State<HomeTab> createState() => _HomeTabState();
}

enum _ItemSortOrder { defaultOrder, nameAsc, nameDesc }

class _HomeTabState extends State<HomeTab> {
  Location _selectedLocation = Location.bar;
  InventoryType _selectedInventoryType = InventoryType.sellable;
  ItemCategory? _selectedCategory;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  DateTime? _lastRefreshedAt;
  _ItemSortOrder _sortOrder = _ItemSortOrder.defaultOrder;
  bool _isApplyingChanges = false;

  /// Item ids currently confirming quick +/- quantity changes (in-card Potvrdi).
  final Set<String> _quickConfirmLoadingIds = {};

  /// Per-item selected serving option for liquid sellable items.
  final Map<String, ServingOption> _selectedServing = {};
  final ScrollController _homeScrollController = ScrollController();

  /// While reordering, we listen globally and scroll up in a large top band so
  /// the user need not drag to the status bar (Flutter's built-in edge scroll
  /// only triggers at the scrollable's literal top edge).
  bool _reorderScrollBoostActive = false;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      setState(() {
        _searchQuery = _searchController.text.toLowerCase();
      });
    });
  }

  @override
  void dispose() {
    _detachReorderScrollBoost();
    _homeScrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  static const double _kReorderTopHotMinFromTopPx = 240;

  void _attachReorderScrollBoost() {
    if (_reorderScrollBoostActive) return;
    _reorderScrollBoostActive = true;
    GestureBinding.instance.pointerRouter
        .addGlobalRoute(_reorderGlobalPointerRoute);
  }

  void _detachReorderScrollBoost() {
    if (!_reorderScrollBoostActive) return;
    _reorderScrollBoostActive = false;
    GestureBinding.instance.pointerRouter
        .removeGlobalRoute(_reorderGlobalPointerRoute);
  }

  void _reorderGlobalPointerRoute(PointerEvent event) {
    if (!mounted) return;
    if (event is PointerUpEvent || event is PointerCancelEvent) {
      // [onReorderEnd] is not called when a drag is cancelled — always clear here.
      if (_reorderScrollBoostActive) {
        _detachReorderScrollBoost();
      }
      return;
    }
    if (!_reorderScrollBoostActive) return;
    if (event is! PointerMoveEvent && event is! PointerDownEvent) {
      return;
    }
    final y = event.position.dy;
    final mq = MediaQuery.of(context);
    // Start boosting well below the status bar: at least ~240px below safe top,
    // or ~40% of screen height — whichever is larger (phones + tablets).
    final topHot = math.max(
      mq.padding.top + _kReorderTopHotMinFromTopPx,
      mq.size.height * 0.40,
    );
    if (y >= topHot) return;

    if (!_homeScrollController.hasClients) return;
    final p = _homeScrollController.position;
    if (p.pixels <= p.minScrollExtent) return;

    final depth = topHot - y;
    final step = (6.0 + depth * 0.18).clamp(6.0, 56.0);
    final next = (p.pixels - step).clamp(p.minScrollExtent, p.maxScrollExtent);
    if (next < p.pixels) {
      _homeScrollController.jumpTo(next);
    }
  }

  // Track pending quantity changes (itemId -> newQuantity)
  final Map<String, double> _pendingChanges = {};
  final GlobalKey _locationPillKey = GlobalKey();
  final GlobalKey _inventoryTypePillKey = GlobalKey();

  // ignore: unused_element — used when quantity tap sheet is re-enabled
  void _addPendingChange(String itemId, double newQuantity,
      {required double itemQuantity}) {
    if (!mounted) return;
    setState(() {
      if ((newQuantity - itemQuantity).abs() < 1e-9) {
        _pendingChanges.remove(itemId);
      } else {
        _pendingChanges[itemId] = newQuantity;
      }
    });
  }

  void _removePendingChange(String itemId) {
    if (!mounted) return;
    setState(() {
      _pendingChanges.remove(itemId);
    });
  }

  double _quantityAtLocation(
    InventoryCubit cubit,
    String itemName,
    Location location,
  ) {
    final state = cubit.state;
    if (state is! InventoryLoaded) return 0;
    final match = state.items.where(
      (i) => i.name == itemName && i.location == location && i.active,
    );
    return match.isEmpty ? 0 : match.first.quantity;
  }

  // Quantity tap sheet disabled — restore with item card quantity display.
  //
  // void _showInventoryQuantitySheet(
  //   BuildContext context,
  //   InventoryItem item,
  //   Color accentColor,
  // ) {
  //   final displayQty = _pendingChanges[item.id] ?? item.quantity;
  //   final scaffoldBg = Theme.of(context).scaffoldBackgroundColor;
  //
  //   showModalBottomSheet(
  //     context: context,
  //     backgroundColor: scaffoldBg,
  //     isScrollControlled: true,
  //     builder: (modalContext) {
  //       return _InventoryQuantitySheetContent(
  //         item: item,
  //         accentColor: accentColor,
  //         scaffoldBackgroundColor: scaffoldBg,
  //         initialQty: displayQty,
  //         onConfirmed: (parsed) {
  //           WidgetsBinding.instance.addPostFrameCallback((_) {
  //             if (!mounted) return;
  //             _addPendingChange(
  //               item.id,
  //               parsed,
  //               itemQuantity: item.quantity,
  //             );
  //           });
  //         },
  //       );
  //     },
  //   );
  // }

  String _formatLastRefreshed(DateTime at) {
    final now = DateTime.now();
    final diff = now.difference(at);
    if (diff.inSeconds < 60) return 'Osvježeno: upravo sada';
    if (diff.inMinutes < 60) return 'Osvježeno: prije ${diff.inMinutes} min';
    if (diff.inHours < 24) return 'Osvježeno: prije ${diff.inHours} h';
    return 'Osvježeno: ${DateFormat('d.M. HH:mm').format(at)}';
  }

  Widget _buildAppBarLocationPill(BuildContext context) {
    final labels = {Location.bar: 'Šank', Location.storage: 'Skladište'};
    final label = labels[_selectedLocation] ?? 'Šank';
    final theme = Theme.of(context);
    return AppBarFilterPill(
      key: _locationPillKey,
      label: label,
      leadingIcon: Icons.place,
      leadingIconColor: Colors.red,
      chevronColor: theme.iconTheme.color?.withOpacity(0.7),
      horizontalPadding: 10,
      onTap: () async {
        final selected = await showMenuBelowPill<Location>(
          context: context,
          anchorKey: _locationPillKey,
          items: const [
            PopupMenuItem(value: Location.bar, child: Text('Šank')),
            PopupMenuItem(value: Location.storage, child: Text('Skladište')),
          ],
        );
        if (selected != null && mounted) {
          setState(() => _selectedLocation = selected);
        }
      },
    );
  }

  Widget _buildAppBarInventoryTypePill(BuildContext context) {
    final labels = {
      InventoryType.sellable: 'Artikli za prodaju',
      InventoryType.consumable: 'Operativne zalihe',
    };
    final label = labels[_selectedInventoryType] ?? 'Artikli za prodaju';
    final theme = Theme.of(context);
    return AppBarFilterPill(
      key: _inventoryTypePillKey,
      label: label,
      leadingIcon: Icons.shopping_cart_outlined,
      leadingIconColor: Colors.blue,
      chevronColor: theme.iconTheme.color?.withOpacity(0.7),
      horizontalPadding: 10,
      onTap: () async {
        final selected = await showMenuBelowPill<InventoryType>(
          context: context,
          anchorKey: _inventoryTypePillKey,
          items: const [
            PopupMenuItem(
              value: InventoryType.sellable,
              child: Text('Artikli za prodaju'),
            ),
            PopupMenuItem(
              value: InventoryType.consumable,
              child: Text('Operativne zalihe'),
            ),
          ],
        );
        if (selected != null && mounted) {
          setState(() {
            _selectedInventoryType = selected;
            _selectedCategory = null;
          });
        }
      },
    );
  }

  Widget _buildItemsListSliver(
    BuildContext context,
    List<InventoryItem> allItems,
    InventoryType type,
    Color color,
    IconData icon,
    bool canEditItems,
  ) {
    // Filter items by location and type
    var items = allItems
        .where((item) =>
            item.location == _selectedLocation &&
            item.inventoryType == _selectedInventoryType)
        .toList();

    // Apply search filter
    if (_searchQuery.isNotEmpty) {
      items = items
          .where((item) => item.name.toLowerCase().contains(_searchQuery))
          .toList();
    }

    // Apply category filter (only relevant for sellable items)
    if (_selectedCategory != null) {
      items =
          items.where((item) => item.category == _selectedCategory).toList();
    }

    // Apply sort
    switch (_sortOrder) {
      case _ItemSortOrder.nameAsc:
        items.sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        break;
      case _ItemSortOrder.nameDesc:
        items.sort(
            (a, b) => b.name.toLowerCase().compareTo(a.name.toLowerCase()));
        break;
      case _ItemSortOrder.defaultOrder:
        items.sort((a, b) {
          final byOrder = a.displayOrder.compareTo(b.displayOrder);
          if (byOrder != 0) return byOrder;
          return a.createdAt.compareTo(b.createdAt);
        });
        break;
    }

    if (items.isEmpty) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                _searchQuery.isNotEmpty ? Icons.search_off : icon,
                size: 64,
                color: Colors.grey[400],
              ),
              const SizedBox(height: 16),
              Text(
                _searchQuery.isNotEmpty
                    ? 'Nijedan artikl ne odgovara pretrazi'
                    : _selectedCategory != null
                        ? 'Nema artikala u kategoriji "${_selectedCategory!.label}"'
                        : type == InventoryType.sellable
                            ? 'Nema artikala za prodaju'
                            : 'Nema operativnih zaliha',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(color: Colors.grey[600]),
              ),
              const SizedBox(height: 8),
              Text(
                _searchQuery.isNotEmpty
                    ? 'Pokušajte s drugim pojmom'
                    : _selectedCategory != null
                        ? 'Dodajte artikle ove kategorije u Postavkama'
                        : _selectedLocation == Location.bar
                            ? 'Dodajte artikle u Postavkama da biste započeli'
                            : 'Nema artikala u skladištu',
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: Colors.grey[500]),
              ),
            ],
          ),
        ),
      );
    }

    final categoryAllowsReorder = _selectedCategory == null ||
        _homeReorderCategoryFilters.contains(_selectedCategory);
    final allowReorder = canEditItems &&
        _sortOrder == _ItemSortOrder.defaultOrder &&
        _searchQuery.isEmpty &&
        categoryAllowsReorder;

    final listPadding = EdgeInsets.fromLTRB(
      12,
      0,
      12,
      _pendingChanges.isNotEmpty ? 80 : 16,
    );

    if (allowReorder) {
      return SliverPadding(
        padding: listPadding,
        sliver: SliverReorderableList(
          itemCount: items.length,
          autoScrollerVelocityScalar: 120,
          onReorderStart: (_) => _attachReorderScrollBoost(),
          onReorderEnd: (_) => _detachReorderScrollBoost(),
          onReorder: (oldIndex, newIndex) {
            var n = newIndex;
            if (n > oldIndex) n--;
            final copy = List<InventoryItem>.from(items);
            final moved = copy.removeAt(oldIndex);
            copy.insert(n, moved);
            context.read<InventoryCubit>().reorderInventoryItems(
                  venueId: widget.venueId,
                  location: _selectedLocation,
                  inventoryType: _selectedInventoryType,
                  orderedIds: copy.map((e) => e.id).toList(),
                  categoryScope: _selectedCategory,
                );
          },
          itemBuilder: (context, index) {
            final item = items[index];
            final theme = Theme.of(context);
            final gripColor = theme.iconTheme.color?.withOpacity(0.42) ??
                theme.colorScheme.onSurface.withOpacity(0.38);
            return Padding(
              key: ValueKey(item.id),
              padding: const EdgeInsets.only(bottom: 12),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  _buildItemCard(
                    context,
                    item,
                    type,
                    color,
                    canEditItems,
                    headerTrailingReserve: 40,
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: ReorderableDragStartListener(
                      index: index,
                      child: Container(
                        width: 44,
                        height: 44,
                        alignment: Alignment.center,
                        color: Colors.transparent,
                        child: _ReorderNineDotGrip(color: gripColor),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      );
    }

    return SliverPadding(
      padding: listPadding,
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _buildItemCard(
                  context, items[index], type, color, canEditItems),
            );
          },
          childCount: items.length,
        ),
      ),
    );
  }

  Future<void> _confirmAllChanges(BuildContext context) async {
    if (_pendingChanges.isEmpty || _isApplyingChanges) return;

    final cubit = context.read<InventoryCubit>();
    final state = cubit.state;

    if (state is! InventoryLoaded) return;

    // Show confirmation dialog
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        title: const Text('Potvrdi promjene'),
        content: Text(
          'Primijeni promjene na ${_pendingChanges.length} artikal${_pendingChanges.length > 1 ? 'a' : ''}?',
        ),
        actions: [
          AppButton(
            label: 'Odustani',
            variant: AppButtonVariant.cancel,
            fullWidth: true,
            onPressed: () => Navigator.pop(dialogContext, false),
          ),
          const SizedBox(height: 12),
          AppButton(
            label: 'Potvrdi',
            variant: AppButtonVariant.success,
            fullWidth: true,
            onPressed: () => Navigator.pop(dialogContext, true),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    final changes = Map<String, double>.from(_pendingChanges);
    final itemsById = {for (final i in state.items) i.id: i};
    final shiftCubit = context.read<ShiftCubit>();

    // Precompute removals so we can record them only if the API call succeeded.
    final removals = <String, double>{};
    for (final entry in changes.entries) {
      final item = itemsById[entry.key];
      if (item == null) continue;
      final diff = entry.value - item.quantity;
      if (diff < 0) removals[item.id] = -diff;
    }

    if (!mounted) return;
    setState(() => _isApplyingChanges = true);
    try {
      final result = await cubit.applyPendingQuantityChanges(
        venueId: widget.venueId,
        pendingChanges: changes,
        employeeName: widget.userName,
      );

      for (final entry in removals.entries) {
        if (!result.succeededItemIds.contains(entry.key)) continue;
        final item = itemsById[entry.key];
        if (item == null) continue;
        _recordSaleWithCubit(shiftCubit, item, entry.value);
      }

      if (!mounted) return;
      setState(() {
        for (final id in result.succeededItemIds) {
          _pendingChanges.remove(id);
        }
      });

      if (!mounted) return;
      final failuresCount = result.failures.length;
      final succeededCount = result.succeededItemIds.length;
      if (failuresCount == 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Sve promjene su uspješno primijenjene'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Primijenjeno: $succeededCount, neuspješno: $failuresCount. Neuspješne promjene su ostale za ponovni pokušaj.',
            ),
            backgroundColor: Colors.orange,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isApplyingChanges = false);
    }
  }

  void _cancelAllChanges() {
    if (_isApplyingChanges) return;
    setState(() {
      _pendingChanges.clear();
    });
  }

  bool _barRemovalCountsAsSale(InventoryItem item, ShiftState shiftState) {
    if (shiftState is! ShiftActive) return false;
    if (item.inventoryType != InventoryType.sellable) return false;
    if (item.location != Location.bar) return false;
    if (item.isLiquidSellable) {
      final serving = _selectedServing[item.id];
      return serving != null && serving.servingSize > 0;
    }
    return item.price != null && item.price! > 0;
  }

  bool _saleCorrectionVisibleForItem(
    InventoryItem item,
    InventoryType listType,
    AuthState authState,
    ShiftState shiftState,
  ) {
    if (listType != InventoryType.sellable) return false;
    if (authState is! AuthAuthenticated || authState.isEmployee) return false;
    if (shiftState is! ShiftActive) return false;
    if (item.inventoryType != InventoryType.sellable) return false;
    // Sale corrections only make sense for bar items (storage removals are not sales).
    if (item.location != Location.bar) return false;
    if (item.isLiquidSellable) {
      final s = _selectedServing[item.id];
      return s != null && s.servingSize > 0 && s.price > 0;
    }
    return item.price != null && item.price! > 0;
  }

  /// Start snapshot exists only for bar sellables at shift open.
  bool _startSnapshotCorrectionVisibleForItem(
    InventoryItem item,
    InventoryType listType,
    AuthState authState,
    ShiftState shiftState,
  ) {
    if (!_saleCorrectionVisibleForItem(item, listType, authState, shiftState)) {
      return false;
    }
    return item.location == Location.bar;
  }

  bool _stockCorrectionVisibleForItem(
    InventoryItem item,
    InventoryType listType,
    AuthState authState,
    ShiftState shiftState,
  ) {
    if (listType != InventoryType.sellable) return false;
    if (authState is! AuthAuthenticated || authState.isEmployee) return false;
    return _barRemovalCountsAsSale(item, shiftState);
  }

  Future<void> _runWithBlockingLoader(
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

  Future<void> _onManagerSellableSaleCorrection(
    BuildContext context,
    InventoryItem item,
  ) async {
    final shiftCubit = context.read<ShiftCubit>();
    final shiftState = shiftCubit.state;
    if (shiftState is! ShiftActive) return;

    late final String itemName;
    late final double price;
    late final String unit;

    if (item.isLiquidSellable) {
      final serving = _selectedServing[item.id];
      if (serving == null || serving.servingSize <= 0) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Odaberite točenje prije ispravke.')),
          );
        }
        return;
      }
      itemName = '${item.name} (${serving.label})';
      price = serving.price;
      unit = serving.label;
    } else {
      if (item.price == null || item.price! <= 0) return;
      itemName = item.name;
      price = item.price!;
      unit = item.unit;
    }

    final shiftId = shiftState.shift.id;
    double currentNetSold = 0;
    try {
      await _runWithBlockingLoader(context, () async {
        final rows = await shiftCubit.getShiftSalesDetail(shiftId);
        for (final r in rows) {
          if (shiftSaleRowMatches(
            r,
            inventoryItemId: item.id,
            itemName: itemName,
            price: price,
            unit: unit,
          )) {
            currentNetSold = (r['sold'] as num).toDouble();
            break;
          }
        }
      });
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(userFacingError(e))),
      );
      return;
    }

    if (!context.mounted) return;
    final inventoryServingSize =
        item.isLiquidSellable ? (_selectedServing[item.id]?.servingSize) : null;
    final result = await showManagerSaleCorrectionDialog(
      context,
      itemName: itemName,
      price: price,
      unit: unit,
      currentNetSold: currentNetSold,
      barStockUnit: item.unit,
      inventoryServingSize: inventoryServingSize,
    );
    if (result == null || !context.mounted) return;

    final parsed = tryParseDecimalInput(result.qtyText);
    if (parsed == null || parsed < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unesite valjanu količinu (≥ 0).')),
      );
      return;
    }
    final delta = parsed - currentNetSold;
    if (delta == 0) return;

    await _runWithBlockingLoader(context, () async {
      final pre = precheckInventorySyncForSaleCorrection(
        invCubit: context.read<InventoryCubit>(),
        inventoryItemId: item.id,
        saleQuantityDelta: delta,
        saleUnit: unit,
      );
      if (pre.blocksSaleAdjustment && pre.error != null) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(pre.error!)),
        );
        return;
      }
      final invDeltaForSync = pre.invDelta;

      try {
        await shiftCubit.applyShiftSaleAdjustment(
          venueId: widget.venueId,
          shiftId: shiftId,
          inventoryItemId: item.id,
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
            final shift = await shiftCubit.getShiftById(shiftId);
            shiftStart = shift.startTime;
            shiftEnd = shift.endTime;
          } catch (_) {}

          final stockErr = await applyInventorySyncAfterSaleCorrection(
            invCubit: context.read<InventoryCubit>(),
            venueId: widget.venueId,
            inventoryItemId: item.id,
            inventoryDelta: invDeltaForSync,
            employeeName: widget.userName,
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
            return;
          }
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Ispravka je spremljena i zalihe su prilagođene.'),
            ),
          );
        } else {
          final suffix = pre.error != null ? ' ${pre.error}' : '';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Ispravka je spremljena.$suffix'),
            ),
          );
        }
      } catch (e) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(userFacingError(e))),
        );
      }
    });
  }

  Future<void> _onManagerStartSnapshotCorrection(
    BuildContext context,
    InventoryItem item,
  ) async {
    final shiftCubit = context.read<ShiftCubit>();
    final shiftState = shiftCubit.state;
    if (shiftState is! ShiftActive) return;

    final shiftId = shiftState.shift.id;
    double? startQty;
    try {
      await _runWithBlockingLoader(context, () async {
        startQty = await shiftCubit.getShiftStartSnapshotQuantity(
          shiftId: shiftId,
          inventoryItemId: item.id,
        );
      });
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(userFacingError(e))),
      );
      return;
    }

    if (startQty == null) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Nema početnog snapshota za ovaj artikl (samo šank / prodaja).',
          ),
        ),
      );
      return;
    }

    final snapshotStart = startQty!;
    if (!context.mounted) return;
    final result = await showShiftStartSnapshotCorrectionDialog(
      context,
      itemName: item.name,
      unit: item.unit,
      currentStartQuantity: snapshotStart,
      currentBarStockQuantity: item.quantity,
    );
    if (result == null || !context.mounted) return;

    final parsed = tryParseDecimalInput(result.qtyText);
    if (parsed == null || parsed < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unesite valjanu količinu (≥ 0).')),
      );
      return;
    }
    if ((parsed - snapshotStart).abs() < 1e-9) return;

    // Correcting opening snapshot by Δ must shift current on-hand by the same Δ
    // (e.g. was 15 at open, truth 12 → Δ=-3; sold 10 → live 5 → 5+Δ=2).
    final invDelta = parsed - snapshotStart;
    if (invDelta.abs() >= 1e-9) {
      final invState = context.read<InventoryCubit>().state;
      if (invState is! InventoryLoaded) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Inventar nije učitan. Osvježite pa pokušajte ponovo.',
            ),
          ),
        );
        return;
      }
      double? liveQty;
      for (final i in invState.items) {
        if (i.id == item.id) {
          liveQty = i.quantity;
          break;
        }
      }
      if (liveQty == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Artikl nije u učitanom inventaru.'),
          ),
        );
        return;
      }
      if (liveQty + invDelta < -1e-9) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Ova ispravka bi dala negativne zalihe (${(liveQty + invDelta).toStringAsFixed(2)}). '
              'Smanjite ispravku početnog stanja ili prvo ispravite prodaju/zalihe.',
            ),
          ),
        );
        return;
      }
    }

    await _runWithBlockingLoader(context, () async {
      try {
        await shiftCubit.updateShiftStartSnapshot(
          venueId: widget.venueId,
          shiftId: shiftId,
          inventoryItemId: item.id,
          newQuantity: parsed,
          reason: result.reasonText.isEmpty ? null : result.reasonText,
        );
        if (!context.mounted) return;

        var stockSyncOk = false;
        var stockError = '';
        if (invDelta.abs() >= 1e-9) {
          try {
            DateTime? shiftStart;
            try {
              final shift = await shiftCubit.getShiftById(shiftId);
              shiftStart = shift.startTime;
            } catch (_) {}
            final notes = shiftStart != null
                ? 'Ispravka početnog stanja - smjena ${DateFormat('dd.MM.yyyy').format(shiftStart.toLocal())} (${DateFormat('HH:mm').format(shiftStart.toLocal())})'
                : 'Ispravka početnog stanja - smjena';

            if (invDelta > 0) {
              await context.read<InventoryCubit>().addStock(
                    itemId: item.id,
                    quantity: invDelta,
                    venueId: widget.venueId,
                    employeeName: widget.userName,
                    notes: notes,
                  );
            } else {
              await context.read<InventoryCubit>().removeStock(
                    itemId: item.id,
                    quantity: -invDelta,
                    venueId: widget.venueId,
                    employeeName: widget.userName,
                    notes: notes,
                  );
            }
            stockSyncOk = true;
          } catch (e) {
            stockError = userFacingError(
              e,
              fallback: 'Zalihe nisu ažurirane.',
            );
          }
        }

        if (!context.mounted) return;
        final summary = invDelta.abs() < 1e-9
            ? 'Početni snapshot smjene je ažuriran.'
            : stockSyncOk
                ? 'Početni snapshot i zalihe na šanku su ažurirani.'
                : 'Početni snapshot je ažuriran. Zalihe nisu: $stockError';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(summary),
            duration: stockError.isNotEmpty
                ? const Duration(seconds: 5)
                : const Duration(seconds: 3),
          ),
        );
      } catch (e) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(userFacingError(e))),
        );
      }
    });
  }

  Future<void> _onManagerStockCorrection(
    BuildContext context,
    InventoryItem item,
  ) async {
    final servingStep = _selectedServing[item.id]?.servingSize;
    final stepQty =
        (item.isLiquidSellable && servingStep != null && servingStep > 0)
            ? servingStep
            : 1.0;
    final enforceServingStep =
        item.isLiquidSellable && servingStep != null && servingStep > 0;

    final result = await showInventoryStockCorrectionDialog(
      context,
      itemName: item.name,
      unit: item.unit,
      currentQuantity: item.quantity,
      stepQty: stepQty,
      enforceServingStep: enforceServingStep,
    );
    if (result == null || !context.mounted) return;

    final parsed = tryParseDecimalInput(result.qtyText);
    if (parsed == null || parsed <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unesite valjanu količinu (> 0).')),
      );
      return;
    }

    await _runWithBlockingLoader(context, () async {
      try {
        final shiftCubit = context.read<ShiftCubit>();
        DateTime? shiftStart;
        final shiftState = shiftCubit.state;
        if (shiftState is ShiftActive) {
          try {
            final shift = await shiftCubit.getShiftById(shiftState.shift.id);
            shiftStart = shift.startTime;
          } catch (_) {}
        }
        var notes = shiftStart != null
            ? 'Ispravka zaliha - smjena ${DateFormat('dd.MM.yyyy').format(shiftStart.toLocal())} (${DateFormat('HH:mm').format(shiftStart.toLocal())})'
            : 'Ispravka zaliha - smjena';
        if (result.reasonText.isNotEmpty) {
          notes = '$notes: ${result.reasonText}';
        }

        await context.read<InventoryCubit>().correctStock(
              itemId: item.id,
              quantity: parsed,
              venueId: widget.venueId,
              employeeName: widget.userName,
              notes: notes,
            );
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Zalihe su ispravljene (nije zabilježeno kao prodaja).',
            ),
          ),
        );
      } catch (e) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(userFacingError(e))),
        );
      }
    });
  }

  void _recordSaleWithCubit(
      ShiftCubit shiftCubit, InventoryItem item, double quantityRemoved) {
    if (!_barRemovalCountsAsSale(item, shiftCubit.state)) return;

    try {
      if (item.isLiquidSellable) {
        final serving = _selectedServing[item.id];
        if (serving == null || serving.servingSize <= 0) return;
        final servingsCount = (quantityRemoved / serving.servingSize).round();
        if (servingsCount <= 0) return;
        shiftCubit.recordSale(
          venueId: widget.venueId,
          itemId: item.id,
          itemName: '${item.name} (${serving.label})',
          quantity: servingsCount.toDouble(),
          price: serving.price,
          unit: serving.label,
        );
      } else {
        if (item.price == null || item.price! <= 0) return;
        shiftCubit.recordSale(
          venueId: widget.venueId,
          itemId: item.id,
          itemName: item.name,
          quantity: quantityRemoved,
          price: item.price!,
          unit: item.unit,
        );
      }
    } catch (e, stackTrace) {
      debugPrint('[Shift sale] Failed to record sale: $e');
      debugPrint('[Shift sale] Stack trace: $stackTrace');
    }
  }

  Widget _buildHomeSliverAppBar(BuildContext context, InventoryState? state) {
    return SliverAppBar(
      expandedHeight: 180.0,
      collapsedHeight: 56,
      pinned: true,
      stretch: true,
      backgroundColor: Colors.transparent,
      foregroundColor: Colors.white,
      flexibleSpace: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          return Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                Theme.brightnessOf(context) == Brightness.dark
                    ? 'assets/final-dark-background.png'
                    : 'assets/background.png',
                fit: BoxFit.cover,
              ),
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Theme.brightnessOf(context) == Brightness.dark
                          ? Colors.black.withValues(alpha: 0.9)
                          : Colors.black.withValues(alpha: 0.3),
                      Theme.brightnessOf(context) == Brightness.dark
                          ? Colors.brown[800]!.withValues(alpha: 0.88)
                          : Colors.brown[600]!.withValues(alpha: 0.7),
                    ],
                  ),
                ),
              ),
              FlexibleSpaceBar(
                title: SizedBox(
                  width: double.infinity,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.end,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        widget.venueName,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                      ),
                      if (_lastRefreshedAt != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          _formatLastRefreshed(_lastRefreshedAt!),
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: Colors.white70,
                                    fontSize: 10,
                                  ),
                        ),
                      ],
                    ],
                  ),
                ),
                titlePadding: const EdgeInsets.only(bottom: 64),
                background: const SizedBox.shrink(),
              ),
            ],
          );
        },
      ),
      leadingWidth: 50,
      leading: ProfileAvatarButton(userName: widget.userName),
      actions: [
        _buildAppBarSortAction(context),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(56),
        child: AppBarFilterPillsRow(
          children: [
            _buildAppBarLocationPill(context),
            _buildAppBarInventoryTypePill(context),
          ],
        ),
      ),
    );
  }

  bool _canEditItems(AuthState authState, ShiftState shiftState) {
    if (authState is! AuthAuthenticated) return true;
    if (!authState.isEmployee) return true;
    if (shiftState is! ShiftActive) return false;
    final shift = shiftState.shift;
    return shift.openedByUserId == authState.user.id ||
        shift.closeShiftAllowedUserId == authState.user.id;
  }

  List<Widget> _buildHomeBodySlivers(
      BuildContext context, InventoryState? state, bool canEditItems) {
    if (state is InventoryLoading) {
      return [
        const SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }
    if (state is InventoryError) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: _buildHomeErrorContent(context, state.message)),
        ),
      ];
    }
    if (state is InventoryLoaded) {
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: _buildSearchField(context),
          ),
        ),
        _buildItemsListSliver(
          context,
          state.items,
          _selectedInventoryType,
          _selectedInventoryType == InventoryType.sellable
              ? Colors.green
              : Colors.blue,
          _selectedInventoryType == InventoryType.sellable
              ? Icons.shopping_cart_outlined
              : Icons.inventory_2_outlined,
          canEditItems,
        ),
      ];
    }
    return [];
  }

  Widget _buildHomeErrorContent(BuildContext context, String message) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.error_outline, size: 64, color: Colors.red[300]),
        const SizedBox(height: 16),
        Text(
          'Nije moguće učitati inventar',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        Text(
          message,
          style: Theme.of(context).textTheme.bodyMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        ElevatedButton(
          onPressed: () {
            context.read<InventoryCubit>().loadInventory(widget.venueId);
          },
          child: const Text('Pokušaj ponovo'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Stack(
      children: [
        Scaffold(
          backgroundColor: theme.scaffoldBackgroundColor,
          body: BlocBuilder<InventoryCubit, InventoryState>(
            builder: (context, state) {
              return RefreshIndicator(
                onRefresh: () async {
                  if (state is InventoryLoaded) {
                    await context
                        .read<InventoryCubit>()
                        .refreshInventory(widget.venueId);
                  } else {
                    await context
                        .read<InventoryCubit>()
                        .loadInventory(widget.venueId);
                  }
                  if (mounted &&
                      context.read<InventoryCubit>().state is InventoryLoaded) {
                    setState(() => _lastRefreshedAt = DateTime.now());
                  }
                },
                color: Colors.white,
                backgroundColor: Colors.brown[500],
                strokeWidth: 3.0,
                displacement: 90.0,
                child: NotificationListener<ScrollNotification>(
                  onNotification: (ScrollNotification notification) {
                    if (notification is ScrollStartNotification) {
                      FocusManager.instance.primaryFocus?.unfocus();
                    }
                    return false;
                  },
                  child: GestureDetector(
                    onTap: () {
                      FocusManager.instance.primaryFocus?.unfocus();
                    },
                    behavior: HitTestBehavior.translucent,
                    child: BlocBuilder<ShiftCubit, ShiftState>(
                      builder: (context, shiftState) {
                        return BlocBuilder<AuthCubit, AuthState>(
                          builder: (context, authState) {
                            final canEditItems =
                                _canEditItems(authState, shiftState);
                            return CustomScrollView(
                              controller: _homeScrollController,
                              physics: const AlwaysScrollableScrollPhysics(),
                              slivers: [
                                _buildHomeSliverAppBar(context, state),
                                ..._buildHomeBodySlivers(
                                    context, state, canEditItems),
                              ],
                            );
                          },
                        );
                      },
                    ),
                  ),
                ),
              );
            },
          ),
          floatingActionButton: AnimatedSlide(
            offset:
                _pendingChanges.isNotEmpty ? Offset.zero : const Offset(0, 0.5),
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
            child: AnimatedOpacity(
              opacity: _pendingChanges.isNotEmpty ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 200),
              child: _pendingChanges.isNotEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Container(
                        height: 56,
                        decoration: BoxDecoration(
                          color: theme.cardColor,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.1),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                          border: Border.all(
                            color: theme.dividerColor.withOpacity(0.3),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  onTap: _isApplyingChanges
                                      ? null
                                      : _cancelAllChanges,
                                  borderRadius: const BorderRadius.horizontal(
                                    left: Radius.circular(16),
                                  ),
                                  child: Container(
                                    alignment: Alignment.center,
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.close,
                                          size: 20,
                                          color: Colors.grey[700],
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          'Odustani',
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.grey[700],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 32,
                              color: Colors.grey[300],
                            ),
                            Expanded(
                              flex: 2,
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  onTap: _isApplyingChanges
                                      ? null
                                      : () => _confirmAllChanges(context),
                                  borderRadius: const BorderRadius.horizontal(
                                    right: Radius.circular(16),
                                  ),
                                  child: Container(
                                    alignment: Alignment.center,
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.check_circle_outline,
                                          size: 20,
                                          color: Colors.green[700],
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          'Potvrdi ${_pendingChanges.length} promjen${_pendingChanges.length > 1 ? 'a' : 'u'}',
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.green[700],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ),
          floatingActionButtonLocation:
              FloatingActionButtonLocation.centerFloat,
        ),
        if (_isApplyingChanges)
          Positioned.fill(
            child: AbsorbPointer(
              child: Container(
                color: Colors.black.withValues(alpha: 0.35),
                alignment: Alignment.center,
                child: const CircularProgressIndicator(),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildSearchField(BuildContext context) {
    final theme = Theme.of(context);
    const fieldHeight = 48.0;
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
            color: Colors.black.withOpacity(0.05),
            blurRadius: 6,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: TextField(
        controller: _searchController,
        textAlignVertical: TextAlignVertical.center,
        style: textStyle,
        decoration: InputDecoration(
          hintText: 'Pretraži...',
          hintStyle: textStyle?.copyWith(
            color: theme.textTheme.bodyMedium?.color?.withOpacity(0.7),
          ),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
          isDense: true,
          prefixIcon: Icon(
            Icons.search,
            color: theme.iconTheme.color?.withOpacity(0.7),
            size: 20,
          ),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 44,
            minHeight: fieldHeight,
          ),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  icon: Icon(
                    Icons.clear,
                    color: theme.iconTheme.color?.withOpacity(0.7),
                    size: 20,
                  ),
                  onPressed: () => _searchController.clear(),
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
      ),
    );
  }

  Future<void> _openSortAndCategoryModal(BuildContext context) async {
    _ItemSortOrder sort = _sortOrder;
    ItemCategory? category = _selectedCategory;

    final isSellable = _selectedInventoryType == InventoryType.sellable;

    const categories = <ItemCategory>[
      ItemCategory.topliNapitci,
      ItemCategory.gaziranoPrice,
      ItemCategory.negaziranoPrice,
      ItemCategory.zestokoPrice,
      ItemCategory.alkoholnoPrice,
    ];

    await showFilterSortSheet(
      context: context,
      builder: (sheetContext, setSheetState) {
        final hasActive = sort != _ItemSortOrder.defaultOrder ||
            (isSellable && category != null);

        return FilterSortSheetScaffold(
          sheetContext: sheetContext,
          showReset: hasActive,
          onReset: () => setSheetState(() {
            sort = _ItemSortOrder.defaultOrder;
            category = null;
          }),
          onApply: () {
            setState(() {
              _sortOrder = sort;
              _selectedCategory = category;
            });
            Navigator.pop(sheetContext);
          },
          children: [
            FilterSortSheetSection<_ItemSortOrder>(
              title: 'Sortiranje',
              selected: sort,
              onSelected: (v) => setSheetState(() => sort = v),
              options: const [
                FilterSortOption(
                  value: _ItemSortOrder.defaultOrder,
                  label: 'Zadano',
                ),
                FilterSortOption(
                  value: _ItemSortOrder.nameAsc,
                  label: 'Naziv A → Ž',
                ),
                FilterSortOption(
                  value: _ItemSortOrder.nameDesc,
                  label: 'Naziv Ž → A',
                ),
              ],
            ),
            if (isSellable)
              FilterSortSheetSection<ItemCategory?>(
                title: 'Kategorija',
                selected: category,
                onSelected: (v) => setSheetState(() => category = v),
                options: [
                  const FilterSortOption<ItemCategory?>(
                    value: null,
                    label: 'Sve',
                  ),
                  for (final cat in categories)
                    FilterSortOption<ItemCategory?>(
                      value: cat,
                      label: cat.label,
                    ),
                ],
              ),
          ],
        );
      },
    );
  }

  Widget _buildAppBarSortAction(BuildContext context) {
    final isActive = _sortOrder != _ItemSortOrder.defaultOrder ||
        (_selectedInventoryType == InventoryType.sellable &&
            _selectedCategory != null);
    return AppBarSquareAction(
      icon: Icons.sort,
      tooltip: 'Sortiraj i filtriraj',
      isActive: isActive,
      onPressed: () async {
        if (!mounted) return;
        await _openSortAndCategoryModal(context);
      },
    );
  }

  Widget _buildItemCard(
    BuildContext context,
    InventoryItem item,
    InventoryType type,
    Color color,
    bool canEditItems, {
    double headerTrailingReserve = 0,
  }) {
    final isSellable = type == InventoryType.sellable;
    final hasPendingChange = _pendingChanges.containsKey(item.id);
    final displayQuantity =
        hasPendingChange ? _pendingChanges[item.id]! : item.quantity;

    // Auto-select the first serving option if none is chosen yet.
    if (item.isLiquidSellable && !_selectedServing.containsKey(item.id)) {
      final active = item.servingOptions.where((o) => o.active);
      if (active.isNotEmpty) {
        _selectedServing[item.id] = active.first;
      }
    }

    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: theme.dividerColor.withOpacity(0.3),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black
                .withOpacity(theme.brightness == Brightness.light ? 0.05 : 0.7),
            blurRadius: 6,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with item name and type icon
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  item.category != null
                      ? _itemCategoryIcon(item.category!)
                      : item.isLiquidSellable
                          ? Icons.local_bar
                          : isSellable
                              ? Icons.shopping_cart_outlined
                              : Icons.inventory_2_outlined,
                  color: color,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: headerTrailingReserve),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (item.isLiquidSellable) ...[
                        const SizedBox(height: 2),
                        Builder(builder: (_) {
                          final sel = _selectedServing[item.id];
                          if (sel != null) {
                            return Text(
                              '${sel.label} — ${sel.price.toStringAsFixed(2)} KM',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.green[700],
                                fontWeight: FontWeight.w600,
                              ),
                            );
                          }
                          return Text(
                            'Odaberite točenje',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.orange[700],
                              fontWeight: FontWeight.w600,
                            ),
                          );
                        }),
                      ] else if (isSellable && item.price != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          '${item.price!.toStringAsFixed(2)} KM',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.green[700],
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
          // Serving option selector for liquid sellable items
          if (item.isLiquidSellable &&
              canEditItems &&
              item.servingOptions.where((o) => o.active).length > 1) ...[
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: item.servingOptions.where((o) => o.active).map((opt) {
                  final isSelected = _selectedServing[item.id]?.id == opt.id;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(
                        '${opt.label}  ${opt.price.toStringAsFixed(2)} KM',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isSelected ? Colors.white : Colors.orange[800],
                        ),
                      ),
                      selected: isSelected,
                      selectedColor: Colors.orange[700],
                      backgroundColor: Colors.orange.withOpacity(0.1),
                      side: BorderSide(
                        color: isSelected
                            ? Colors.orange[700]!
                            : Colors.orange.withOpacity(0.4),
                      ),
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      onSelected: (_) {
                        setState(() {
                          _selectedServing[item.id] = opt;
                        });
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
          const SizedBox(height: 12),
          // Quantity and actions on one row
          SizedBox(
            height: 48,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 1,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.grey.withAlpha(50),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    padding: const EdgeInsets.all(4),
                    child: canEditItems
                        ? Container(
                            width: double.infinity,
                            height: double.infinity,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              color: hasPendingChange
                                  ? theme.colorScheme.secondaryContainer
                                  : theme.cardColor,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: hasPendingChange
                                    ? theme.colorScheme.secondary
                                    : Colors.grey.withAlpha(100),
                                width: hasPendingChange ? 2 : 1,
                              ),
                            ),
                            child: Center(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Builder(
                                  builder: (context) {
                                    const valueFontSize = 16.0;
                                    const unitFontSize = 12.0;
                                    final valueLineHeight = MediaQuery.textScalerOf(
                                      context,
                                    ).scale(valueFontSize);

                                    return Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      children: [
                                        Text(
                                          displayQuantity.toStringAsFixed(
                                              displayQuantity % 1 == 0 ? 0 : 2),
                                          style: TextStyle(
                                            fontSize: valueFontSize,
                                            fontWeight: FontWeight.bold,
                                            height: 1.0,
                                            leadingDistribution:
                                                TextLeadingDistribution.even,
                                            color: hasPendingChange
                                                ? theme.colorScheme.secondary
                                                : theme
                                                    .textTheme.bodyLarge?.color,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        SizedBox(
                                          height: valueLineHeight,
                                          child: Center(
                                            child: Text(
                                              inventoryUnitDisplayLabel(
                                                  item.unit),
                                              style: TextStyle(
                                                fontSize: unitFontSize,
                                                height: 1.0,
                                                leadingDistribution:
                                                    TextLeadingDistribution.even,
                                                color: hasPendingChange
                                                    ? Colors.orange[700]
                                                    : Colors.grey,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ),
                                        ),
                                        if (hasPendingChange) ...[
                                          const SizedBox(width: 4),
                                          SizedBox(
                                            height: valueLineHeight,
                                            child: Center(
                                              child: Icon(
                                                Icons.edit_outlined,
                                                size: 14,
                                                color: Colors.orange[700],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    );
                                  },
                                ),
                              ),
                            ),
                          )
                        : Center(
                            child: Text(
                              'Sakriveno',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey[600],
                              ),
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: 8),
                if (canEditItems && hasPendingChange)
                  Expanded(
                    flex: 1,
                    child: Row(
                      children: [
                        Expanded(
                          child: AppButton(
                            label: 'Odustani',
                            icon: Icons.close,
                            variant: AppButtonVariant.cancel,
                            fullWidth: true,
                            compact: true,
                            onPressed: _quickConfirmLoadingIds.contains(item.id)
                                ? null
                                : () => _removePendingChange(item.id),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: AppButton(
                            label: 'Potvrdi',
                            icon: Icons.check,
                            variant: AppButtonVariant.success,
                            fullWidth: true,
                            compact: true,
                            isLoading:
                                _quickConfirmLoadingIds.contains(item.id),
                            onPressed: _quickConfirmLoadingIds.contains(item.id)
                                ? null
                                : () async {
                                    final oldQuantity = item.quantity;
                                    final newQuantity =
                                        _pendingChanges[item.id]!;
                                    final quantityDiff =
                                        newQuantity - oldQuantity;
                                    final scaffoldMessenger =
                                        ScaffoldMessenger.of(context);
                                    final shiftCubit =
                                        context.read<ShiftCubit>();

                                    setState(() {
                                      _quickConfirmLoadingIds.add(item.id);
                                    });
                                    try {
                                      if (quantityDiff > 0) {
                                        await context
                                            .read<InventoryCubit>()
                                            .addStock(
                                              itemId: item.id,
                                              quantity: quantityDiff,
                                              venueId: widget.venueId,
                                              employeeName: widget.userName,
                                            );
                                        scaffoldMessenger.showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              'Dodano ${quantityDiff.toStringAsFixed(quantityDiff % 1 == 0 ? 0 : 2)} ${inventoryUnitDisplayLabel(item.unit)} u ${item.name}',
                                            ),
                                            backgroundColor: Colors.green,
                                          ),
                                        );
                                      } else if (quantityDiff < 0) {
                                        await context
                                            .read<InventoryCubit>()
                                            .removeStock(
                                              itemId: item.id,
                                              quantity: -quantityDiff,
                                              venueId: widget.venueId,
                                              employeeName: widget.userName,
                                            );
                                        _recordSaleWithCubit(
                                          shiftCubit,
                                          item,
                                          -quantityDiff,
                                        );
                                        final serving =
                                            _selectedServing[item.id];
                                        final msg = item.isLiquidSellable &&
                                                serving != null
                                            ? '${((-quantityDiff) / serving.servingSize).round()}× ${serving.label} ${item.name}'
                                            : 'Uklonjeno ${(-quantityDiff).toStringAsFixed((-quantityDiff) % 1 == 0 ? 0 : 2)} ${inventoryUnitDisplayLabel(item.unit)} iz ${item.name}';
                                        scaffoldMessenger.showSnackBar(
                                          SnackBar(
                                            content: Text(msg),
                                            backgroundColor: Colors.orange,
                                          ),
                                        );
                                      }
                                    } catch (e) {
                                      scaffoldMessenger.showSnackBar(
                                        SnackBar(
                                          content: Text(userFacingError(
                                            e,
                                            fallback:
                                                'Nije moguće ukloniti zalihe. Pokušajte ponovo.',
                                          )),
                                          backgroundColor: Colors.red,
                                          duration: const Duration(seconds: 4),
                                        ),
                                      );
                                    } finally {
                                      if (mounted) {
                                        setState(() {
                                          _quickConfirmLoadingIds
                                              .remove(item.id);
                                        });
                                      }
                                    }

                                    if (mounted) {
                                      _removePendingChange(item.id);
                                    }
                                  },
                          ),
                        ),
                      ],
                    ),
                  )
                else if (canEditItems)
                  Expanded(
                    flex: 1,
                    child: FilledButton(
                      onPressed: () => _showMoreOptionsModal(
                        context,
                        item,
                        listInventoryType: type,
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.grey.withAlpha(50),
                        foregroundColor: theme.textTheme.bodyMedium?.color,
                        padding: EdgeInsets.zero,
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.more_horiz,
                                size: 18,
                                color: theme.textTheme.bodyMedium?.color
                                    ?.withOpacity(0.8),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Opcije',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  height: 1.0,
                                  leadingDistribution:
                                      TextLeadingDistribution.even,
                                  color: theme.textTheme.bodyMedium?.color,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  Expanded(
                    flex: 1,
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.grey.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey, width: 1),
                      ),
                      child: const Icon(
                        Icons.close,
                        color: Colors.grey,
                        size: 24,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          // Quick +/- buttons disabled — restore with _InventoryRepeatButton below.
        ],
      ),
    );
  }

  void _showMoreOptionsModal(
    BuildContext context,
    InventoryItem item, {
    required InventoryType listInventoryType,
  }) {
    // Capture the original context that has access to the provider
    final originalContext = context;
    final cubit = context.read<InventoryCubit>();
    final venueId = widget.venueId;
    final shiftState = context.read<ShiftCubit>().state;
    final authState = context.read<AuthCubit>().state;
    final showSaleCorrection = _saleCorrectionVisibleForItem(
      item,
      listInventoryType,
      authState,
      shiftState,
    );
    final showStartSnapshotCorrection = _startSnapshotCorrectionVisibleForItem(
      item,
      listInventoryType,
      authState,
      shiftState,
    );
    final showStockCorrection = _stockCorrectionVisibleForItem(
      item,
      listInventoryType,
      authState,
      shiftState,
    );
    final shiftActive = shiftState is ShiftActive;

    showAppModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      isScrollControlled: true,
      useRouteSafeArea: true,
      builder: (modalContext) {
        final theme = Theme.of(modalContext);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
              // Header
              Row(
                children: [
                  Icon(
                    Icons.local_drink,
                    color: theme.colorScheme.primary,
                    size: 24,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      item.name,
                      style:
                          Theme.of(modalContext).textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(modalContext),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              // Options
              if (item.location == Location.bar)
                _buildOptionButton(
                  context: modalContext,
                  label: 'Premjesti u skladište',
                  icon: Icons.arrow_forward,
                  color: Colors.blue,
                  onTap: () {
                    Navigator.pop(modalContext);
                    _showMoveStockModal(
                        originalContext, item, Location.bar, Location.storage,
                        cubit: cubit, venueId: venueId);
                  },
                )
              else
                _buildOptionButton(
                  context: modalContext,
                  label: 'Premjesti u šank',
                  icon: Icons.arrow_forward,
                  color: Colors.blue,
                  onTap: () {
                    Navigator.pop(modalContext);
                    _showMoveStockModal(
                        originalContext, item, Location.storage, Location.bar,
                        cubit: cubit, venueId: venueId);
                  },
                ),
              const SizedBox(height: 12),
              _buildOptionButton(
                context: modalContext,
                label: shiftActive ? 'Dodaj zalihe (nabavka)' : 'Dodaj zalihe',
                icon: Icons.add,
                color: Colors.green,
                onTap: () {
                  Navigator.pop(modalContext);
                  _showAddStockModal(originalContext, item,
                      cubit: cubit,
                      venueId: venueId,
                      userName: widget.userName);
                },
              ),
              const SizedBox(height: 12),
              _buildOptionButton(
                context: modalContext,
                label: (shiftActive && item.location == Location.bar)
                    ? 'Ukloni zalihe (prodaja)'
                    : 'Ukloni zalihe',
                icon: Icons.remove,
                color: Colors.red,
                onTap: () {
                  Navigator.pop(modalContext);
                  _showRemoveStockModal(originalContext, item,
                      cubit: cubit,
                      venueId: venueId,
                      userName: widget.userName);
                },
              ),
              if (showStockCorrection ||
                  showSaleCorrection ||
                  showStartSnapshotCorrection) ...[
                const SizedBox(height: 24),
                Divider(
                  color: Theme.of(modalContext)
                      .dividerColor
                      .withValues(alpha: 0.5),
                ),
                const SizedBox(height: 12),
                _buildOptionButton(
                  context: modalContext,
                  label: 'Ispravi stanje…',
                  icon: Icons.edit_outlined,
                  color: Colors.amber.shade800,
                  onTap: () {
                    Navigator.pop(modalContext);
                    _openCorrectionFlow(
                      originalContext,
                      item,
                      showStockCorrection: showStockCorrection,
                      showSaleCorrection: showSaleCorrection,
                      showStartSnapshotCorrection: showStartSnapshotCorrection,
                    );
                  },
                ),
              ],
              ],
            ),
          ),
        );
      },
    );
  }

  void _openCorrectionFlow(
    BuildContext context,
    InventoryItem item, {
    required bool showStockCorrection,
    required bool showSaleCorrection,
    required bool showStartSnapshotCorrection,
  }) {
    final options = <CorrectionOption>[
      if (showStockCorrection)
        CorrectionOption(
          icon: Icons.inventory_2_outlined,
          color: Colors.amber.shade800,
          title: 'Prebrojao/la sam stvarno stanje',
          description:
              'Fizički sam izbrojao — na šanku je druga količina. '
              'Ne bilježi se kao prodaja.',
          onSelected: () => _onManagerStockCorrection(context, item),
        ),
      if (showSaleCorrection)
        CorrectionOption(
          icon: Icons.edit_note,
          color: Colors.orange,
          title: 'Pogrešno evidentirana prodaja',
          description:
              'Prodano je više ili manje nego što je zabilježeno u ovoj smjeni.',
          onSelected: () => _onManagerSellableSaleCorrection(context, item),
        ),
      if (showStartSnapshotCorrection)
        CorrectionOption(
          icon: Icons.history_toggle_off,
          color: Colors.purple,
          title: 'Početno stanje je bilo pogrešno',
          description: 'Količina na otvaranju smjene nije bila tačna.',
          onSelected: () => _onManagerStartSnapshotCorrection(context, item),
        ),
    ];

    if (options.length == 1) {
      // Single-option shortcut: no point showing a one-row chooser.
      options.first.onSelected();
      return;
    }
    showCorrectionChooser(context, itemName: item.name, options: options);
  }

  Widget _buildOptionButton({
    required BuildContext context,
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: color.withOpacity(0.3),
              width: 1,
            ),
          ),
          child: Row(
            children: [
              Icon(icon, color: color, size: 24),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: color,
                      ),
                ),
              ),
              Icon(Icons.chevron_right, color: color),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMoveLocationQtyCard({
    required ThemeData theme,
    required String locationLabel,
    required double quantity,
    required String unit,
    required bool highlight,
  }) {
    final qtyText = quantity.toStringAsFixed(quantity % 1 == 0 ? 0 : 2);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: theme.dividerColor.withValues(alpha: 0.6),
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            locationLabel,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '$qtyText $unit',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color:
                  highlight ? Colors.blue : theme.textTheme.titleLarge?.color,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildMoveStockDualQuantityPreview({
    required ThemeData theme,
    required InventoryItem item,
    required String title,
    required String sourceLabel,
    required double sourceQuantity,
    required String destinationLabel,
    required double destinationQuantity,
    required bool hasChange,
  }) {
    return AnimatedContainer(
      width: double.infinity,
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: hasChange ? Colors.blue.withValues(alpha: 0.2) : theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: hasChange
              ? Colors.blue
              : theme.dividerColor.withValues(alpha: 0.6),
          width: hasChange ? 2 : 0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: hasChange
                  ? Colors.blue
                  : theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: _buildMoveLocationQtyCard(
                  theme: theme,
                  locationLabel: sourceLabel,
                  quantity: sourceQuantity,
                  unit: item.unit,
                  highlight: hasChange,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Icon(
                  Icons.arrow_forward,
                  color: hasChange ? Colors.blue : theme.iconTheme.color,
                  size: 28,
                ),
              ),
              Expanded(
                child: _buildMoveLocationQtyCard(
                  theme: theme,
                  locationLabel: destinationLabel,
                  quantity: destinationQuantity,
                  unit: item.unit,
                  highlight: hasChange,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showMoveStockModal(
    BuildContext context,
    InventoryItem item,
    Location fromLocation,
    Location toLocation, {
    required InventoryCubit cubit,
    required String venueId,
  }) {
    final defaultQty = item.bottleSize;
    final stepQty =
        (item.isLiquidSellable && defaultQty != null && defaultQty > 0)
            ? defaultQty
            : 1.0;
    final enforceBottleStep =
        fromLocation == Location.bar && item.isLiquidSellable && stepQty > 0;
    final quantityController = TextEditingController(
      text: defaultQty != null
          ? defaultQty.toStringAsFixed(defaultQty % 1 == 0 ? 0 : 2)
          : '',
    );
    final formKey = GlobalKey<FormState>();
    final parentContext = context;
    final isBarToStorage =
        fromLocation == Location.bar && toLocation == Location.storage;
    final isStorageToBar =
        fromLocation == Location.storage && toLocation == Location.bar;
    final storageBaseQty = isBarToStorage
        ? _quantityAtLocation(cubit, item.name, Location.storage)
        : 0.0;
    final barBaseQty = isStorageToBar
        ? _quantityAtLocation(cubit, item.name, Location.bar)
        : 0.0;

    final submitting = ValueNotifier(false);
    showAppModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      isScrollControlled: true,
      builder: (modalContext) {
        final theme = Theme.of(modalContext);
        return ValueListenableBuilder<bool>(
          valueListenable: submitting,
          builder: (context, isSubmitting, _) {
            return PopScope(
              canPop: !isSubmitting,
              child: AppModalScrollBody(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.local_drink,
                              color: theme.colorScheme.primary, size: 24),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              item.name,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: isSubmitting
                                ? null
                                : () => Navigator.pop(modalContext),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      ValueListenableBuilder<TextEditingValue>(
                        valueListenable: quantityController,
                        builder: (_, textValue, __) {
                          final enteredQty =
                              tryParseDecimalInput(textValue.text) ?? 0;
                          final hasChange = enteredQty > 0;
                          final remainingQty = (item.quantity - enteredQty)
                              .clamp(0.0, double.infinity);
                          final displayQty =
                              hasChange ? remainingQty : item.quantity;

                          if (isBarToStorage) {
                              final barQty =
                                  hasChange ? remainingQty : item.quantity;
                              final storageQty = hasChange
                                  ? storageBaseQty + enteredQty
                                  : storageBaseQty;
                              return _buildMoveStockDualQuantityPreview(
                                theme: theme,
                                item: item,
                                title: 'Premještanje u skladište',
                                sourceLabel: 'Šank',
                                sourceQuantity: barQty,
                                destinationLabel: 'Skladište',
                                destinationQuantity: storageQty,
                                hasChange: hasChange,
                              );
                            }

                            if (isStorageToBar) {
                              final storageQty =
                                  hasChange ? remainingQty : item.quantity;
                              final barQty = hasChange
                                  ? barBaseQty + enteredQty
                                  : barBaseQty;
                              return _buildMoveStockDualQuantityPreview(
                                theme: theme,
                                item: item,
                                title: 'Premještanje u šank',
                                sourceLabel: 'Skladište',
                                sourceQuantity: storageQty,
                                destinationLabel: 'Šank',
                                destinationQuantity: barQty,
                                hasChange: hasChange,
                              );
                            }

                            return AnimatedContainer(
                              width: double.infinity,
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: hasChange
                                    ? Colors.blue.withValues(alpha: 0.2)
                                    : theme.cardColor,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: hasChange
                                      ? Colors.blue
                                      : theme.dividerColor
                                          .withValues(alpha: 0.6),
                                  width: hasChange ? 2 : 0,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Text(
                                    'Premještanje u ${toLocation == Location.bar ? 'šank' : 'skladište'}',
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: hasChange
                                          ? Colors.blue
                                          : theme.textTheme.bodyMedium?.color
                                              ?.withValues(alpha: 0.7),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    hasChange
                                        ? '${displayQty.toStringAsFixed(displayQty % 1 == 0 ? 0 : 2)} ${inventoryUnitDisplayLabel(item.unit)} preostalo'
                                        : 'Trenutno: ${item.quantity.toStringAsFixed(item.quantity % 1 == 0 ? 0 : 2)} ${inventoryUnitDisplayLabel(item.unit)}',
                                    style: theme.textTheme.titleLarge?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: hasChange
                                          ? Colors.blue
                                          : theme.textTheme.titleLarge?.color,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 24),
                        QuantityStepperField(
                          controller: quantityController,
                          enabled: !isSubmitting,
                          stepQty: stepQty,
                          onDecrement: () {
                            final current =
                                tryParseDecimalInput(quantityController.text) ??
                                    0;
                            if (current > 0) {
                              quantityController.text = formatQuantityValue(
                                (current - stepQty).clamp(0.0, double.infinity),
                                stepQty,
                              );
                            }
                          },
                          onIncrement: () {
                            final current =
                                tryParseDecimalInput(quantityController.text) ??
                                    0;
                            final newValue =
                                (current + stepQty).clamp(0.0, item.quantity);
                            quantityController.text =
                                formatQuantityValue(newValue, stepQty);
                          },
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Unesite količinu';
                            }
                            final qty = tryParseDecimalInput(value);
                            if (qty == null || qty <= 0) {
                              return 'Količina mora biti veća od 0';
                            }
                            if (qty > item.quantity) {
                              return 'Količina ne može preći ${item.quantity}';
                            }
                            if (enforceBottleStep) {
                              if (qty < stepQty) {
                                return 'Minimalno premještanje je ${stepQty.toStringAsFixed(stepQty % 1 == 0 ? 0 : 2)} ${inventoryUnitDisplayLabel(item.unit)}';
                              }
                              final ratio = qty / stepQty;
                              final isMultiple =
                                  (ratio - ratio.round()).abs() < 0.0001;
                              if (!isMultiple) {
                                return 'Premještanje mora biti višekratnik od ${stepQty.toStringAsFixed(stepQty % 1 == 0 ? 0 : 2)} ${inventoryUnitDisplayLabel(item.unit)}';
                              }
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 24),
                        ShiftModalButtonRow(
                          secondaryLabel: 'Odustani',
                          primaryLabel: 'Potvrdi',
                          secondary: AppButton(
                            label: 'Odustani',
                            variant: AppButtonVariant.cancel,
                            fullWidth: true,
                            onPressed: isSubmitting
                                ? null
                                : () => Navigator.pop(modalContext),
                          ),
                          primary: AppButton(
                            label: 'Potvrdi',
                            variant: AppButtonVariant.moveStockModal,
                            fullWidth: true,
                            isLoading: isSubmitting,
                            onPressed: isSubmitting
                                ? null
                                : () async {
                                        if (!formKey.currentState!.validate()) {
                                          return;
                                        }
                                        submitting.value = true;
                                        try {
                                          final quantity = parseDecimalInput(
                                              quantityController.text);
                                          final itemExists =
                                              await cubit.itemExistsInLocation(
                                            venueId: venueId,
                                            itemName: item.name,
                                            location: toLocation,
                                          );

                                          if (!itemExists) {
                                            if (modalContext.mounted) {
                                              Navigator.pop(modalContext);
                                            }
                                            final scaffoldMessenger =
                                                ScaffoldMessenger.of(
                                                    parentContext);
                                            final moveOk =
                                                await showDialog<bool>(
                                              context: parentContext,
                                              barrierDismissible: false,
                                              useRootNavigator: true,
                                              builder: (dialogContext) {
                                                var dialogLoading = false;
                                                return StatefulBuilder(
                                                  builder:
                                                      (dCtx, setDialogState) {
                                                    return PopScope(
                                                      canPop: !dialogLoading,
                                                      child: AlertDialog(
                                                        backgroundColor:
                                                            Colors.grey[50],
                                                        title: Row(
                                                          children: [
                                                            Icon(
                                                                Icons
                                                                    .warning_amber_rounded,
                                                                color: Colors
                                                                        .orange[
                                                                    700],
                                                                size: 28),
                                                            const SizedBox(
                                                                width: 12),
                                                            Expanded(
                                                              child: Text(
                                                                'Artikal nije pronađen',
                                                                style: Theme.of(
                                                                        dialogContext)
                                                                    .textTheme
                                                                    .titleLarge
                                                                    ?.copyWith(
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .bold,
                                                                    ),
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                        content: Column(
                                                          mainAxisSize:
                                                              MainAxisSize.min,
                                                          crossAxisAlignment:
                                                              CrossAxisAlignment
                                                                  .start,
                                                          children: [
                                                            Text(
                                                              '${item.name} ne postoji u ${toLocation == Location.bar ? 'šanku' : 'skladištu'}.',
                                                              style: const TextStyle(
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w600),
                                                            ),
                                                            const SizedBox(
                                                                height: 12),
                                                            Text(
                                                              'Novi artikal će biti kreiran u ${toLocation == Location.bar ? 'šanku' : 'skladištu'} s količinom ${quantity.toStringAsFixed(quantity % 1 == 0 ? 0 : 2)} ${inventoryUnitDisplayLabel(item.unit)}.',
                                                            ),
                                                            const SizedBox(
                                                                height: 8),
                                                            const Text(
                                                              'Želite li nastaviti?',
                                                              style: TextStyle(
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w500),
                                                            ),
                                                          ],
                                                        ),
                                                        actions: [
                                                          AppButton(
                                                            label: 'Odustani',
                                                            variant:
                                                                AppButtonVariant
                                                                    .cancel,
                                                            fullWidth: true,
                                                            onPressed: dialogLoading
                                                                ? null
                                                                : () => Navigator
                                                                    .pop(
                                                                        dialogContext,
                                                                        false),
                                                          ),
                                                          const SizedBox(
                                                              height: 12),
                                                          AppButton(
                                                            label: 'Nastavi',
                                                            variant:
                                                                AppButtonVariant
                                                                    .success,
                                                            fullWidth: true,
                                                            isLoading:
                                                                dialogLoading,
                                                            onPressed:
                                                                dialogLoading
                                                                    ? null
                                                                    : () async {
                                                                        setDialogState(() =>
                                                                            dialogLoading =
                                                                                true);
                                                                        try {
                                                                          await cubit
                                                                              .moveStock(
                                                                            venueId:
                                                                                venueId,
                                                                            itemName:
                                                                                item.name,
                                                                            fromLocation:
                                                                                fromLocation,
                                                                            toLocation:
                                                                                toLocation,
                                                                            quantity:
                                                                                quantity,
                                                                            employeeName:
                                                                                widget.userName,
                                                                          );
                                                                          if (dialogContext
                                                                              .mounted) {
                                                                            Navigator.pop(dialogContext,
                                                                                true);
                                                                          }
                                                                        } catch (e) {
                                                                          if (dialogContext
                                                                              .mounted) {
                                                                            setDialogState(() =>
                                                                                dialogLoading = false);
                                                                            ScaffoldMessenger.of(dialogContext).showSnackBar(
                                                                              SnackBar(
                                                                                content: Text(userFacingError(
                                                                                  e,
                                                                                  fallback:
                                                                                      'Nije moguće premjestiti zalihe. Pokušajte ponovo.',
                                                                                )),
                                                                                backgroundColor: Colors.red,
                                                                                duration: const Duration(seconds: 4),
                                                                              ),
                                                                            );
                                                                          }
                                                                        }
                                                                      },
                                                          ),
                                                        ],
                                                      ),
                                                    );
                                                  },
                                                );
                                              },
                                            );

                                            if (moveOk == true &&
                                                parentContext.mounted) {
                                              Future.delayed(
                                                const Duration(
                                                    milliseconds: 200),
                                                () {
                                                  if (parentContext.mounted) {
                                                    scaffoldMessenger
                                                        .showSnackBar(
                                                      SnackBar(
                                                        content: Text(
                                                          'Uspješno premješteno ${quantity.toStringAsFixed(quantity % 1 == 0 ? 0 : 2)} ${inventoryUnitDisplayLabel(item.unit)} u ${toLocation == Location.bar ? 'šank' : 'skladište'}',
                                                        ),
                                                        backgroundColor:
                                                            Colors.green,
                                                      ),
                                                    );
                                                  }
                                                },
                                              );
                                            }
                                            return;
                                          }

                                          final scaffoldMessenger =
                                              ScaffoldMessenger.of(
                                                  parentContext);
                                          try {
                                            await cubit.moveStock(
                                              venueId: venueId,
                                              itemName: item.name,
                                              fromLocation: fromLocation,
                                              toLocation: toLocation,
                                              quantity: quantity,
                                              employeeName: widget.userName,
                                            );
                                            if (modalContext.mounted) {
                                              Navigator.pop(modalContext);
                                              Future.delayed(
                                                const Duration(
                                                    milliseconds: 200),
                                                () {
                                                  scaffoldMessenger
                                                      .showSnackBar(
                                                    SnackBar(
                                                      content: Text(
                                                        'Uspješno premješteno ${quantity.toStringAsFixed(quantity % 1 == 0 ? 0 : 2)} ${inventoryUnitDisplayLabel(item.unit)} u ${toLocation == Location.bar ? 'šank' : 'skladište'}',
                                                      ),
                                                      backgroundColor:
                                                          Colors.green,
                                                    ),
                                                  );
                                                },
                                              );
                                            }
                                          } catch (e) {
                                            if (modalContext.mounted) {
                                              ScaffoldMessenger.of(modalContext)
                                                  .showSnackBar(
                                                SnackBar(
                                                  content: Text(userFacingError(
                                                    e,
                                                    fallback:
                                                        'Nije moguće premjestiti zalihe. Pokušajte ponovo.',
                                                  )),
                                                  backgroundColor: Colors.red,
                                                  duration: const Duration(
                                                      seconds: 4),
                                                ),
                                              );
                                            }
                                          }
                                        } finally {
                                          if (modalContext.mounted) {
                                            submitting.value = false;
                                          }
                                        }
                                      },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            );
          },
        );
      },
    ).whenComplete(submitting.dispose);
  }

  void _showAddStockModal(
    BuildContext context,
    InventoryItem item, {
    required InventoryCubit cubit,
    required String venueId,
    String? userName,
  }) {
    final defaultQty = item.bottleSize;
    final stepQty =
        (item.isLiquidSellable && defaultQty != null && defaultQty > 0)
            ? defaultQty
            : 1.0;
    final quantityController = TextEditingController(
      text: defaultQty != null
          ? defaultQty.toStringAsFixed(defaultQty % 1 == 0 ? 0 : 2)
          : '',
    );
    final formKey = GlobalKey<FormState>();
    final parentContext = context;

    final submitting = ValueNotifier(false);
    showAppModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      isScrollControlled: true,
      builder: (modalContext) {
        final theme = Theme.of(modalContext);
        return ValueListenableBuilder<bool>(
          valueListenable: submitting,
          builder: (context, isSubmitting, _) {
            return PopScope(
              canPop: !isSubmitting,
              child: AppModalScrollBody(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.local_drink,
                              color: theme.colorScheme.primary, size: 24),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              item.name,
                              style: Theme.of(modalContext)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: isSubmitting
                                ? null
                                : () => Navigator.pop(modalContext),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      ValueListenableBuilder<TextEditingValue>(
                        valueListenable: quantityController,
                        builder: (_, textValue, __) {
                          final enteredQty =
                              tryParseDecimalInput(textValue.text) ?? 0;
                          final hasChange = enteredQty > 0;
                          final previewQty = item.quantity + enteredQty;

                          return AnimatedContainer(
                              width: double.infinity,
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: hasChange
                                    ? Colors.green.withValues(alpha: 0.2)
                                    : theme.cardColor,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: hasChange
                                      ? Colors.green
                                      : theme.dividerColor
                                          .withValues(alpha: 0.6),
                                  width: hasChange ? 2 : 0,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Text(
                                    'Dodavanje zaliha',
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: hasChange
                                          ? Colors.green
                                          : theme.textTheme.bodyMedium?.color
                                              ?.withOpacity(0.7),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    hasChange
                                        ? '${previewQty.toStringAsFixed(previewQty % 1 == 0 ? 0 : 2)} ${inventoryUnitDisplayLabel(item.unit)} nakon dodavanja'
                                        : 'Trenutno: ${item.quantity.toStringAsFixed(item.quantity % 1 == 0 ? 0 : 2)} ${inventoryUnitDisplayLabel(item.unit)}',
                                    style: theme.textTheme.titleLarge?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: hasChange
                                          ? Colors.green
                                          : theme.textTheme.titleLarge?.color,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 24),
                        QuantityStepperField(
                          controller: quantityController,
                          enabled: !isSubmitting,
                          stepQty: stepQty,
                          onDecrement: () {
                            final current =
                                tryParseDecimalInput(quantityController.text) ??
                                    0;
                            if (current > 0) {
                              quantityController.text = formatQuantityValue(
                                (current - stepQty).clamp(0.0, double.infinity),
                                stepQty,
                              );
                            }
                          },
                          onIncrement: () {
                            final current =
                                tryParseDecimalInput(quantityController.text) ??
                                    0;
                            quantityController.text = formatQuantityValue(
                              current + stepQty,
                              stepQty,
                            );
                          },
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Unesite količinu';
                            }
                            final qty = tryParseDecimalInput(value);
                            if (qty == null || qty <= 0) {
                              return 'Količina mora biti veća od 0';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 24),
                        ShiftModalButtonRow(
                          secondaryLabel: 'Odustani',
                          primaryLabel: 'Potvrdi',
                          secondary: AppButton(
                            label: 'Odustani',
                            variant: AppButtonVariant.cancel,
                            fullWidth: true,
                            onPressed: isSubmitting
                                ? null
                                : () => Navigator.pop(modalContext),
                          ),
                          primary: AppButton(
                            label: 'Potvrdi',
                            variant: AppButtonVariant.success,
                            fullWidth: true,
                            isLoading: isSubmitting,
                            onPressed: isSubmitting
                                ? null
                                : () async {
                                        if (!formKey.currentState!.validate()) {
                                          return;
                                        }
                                        submitting.value = true;
                                        var succeeded = false;
                                        late final double quantity;
                                        try {
                                          quantity = parseDecimalInput(
                                              quantityController.text);
                                          await cubit.addStock(
                                            itemId: item.id,
                                            quantity: quantity,
                                            venueId: venueId,
                                            employeeName: userName,
                                          );
                                          succeeded = true;
                                        } catch (e) {
                                          if (modalContext.mounted) {
                                            ScaffoldMessenger.of(modalContext)
                                                .showSnackBar(
                                              SnackBar(
                                                content: Text(userFacingError(
                                                  e,
                                                  fallback:
                                                      'Nije moguće dodati zalihe. Pokušajte ponovo.',
                                                )),
                                                backgroundColor: Colors.red,
                                                duration:
                                                    const Duration(seconds: 4),
                                              ),
                                            );
                                          }
                                        } finally {
                                          if (modalContext.mounted &&
                                              !succeeded) {
                                            submitting.value = false;
                                          }
                                        }

                                        if (!succeeded) return;
                                        if (!modalContext.mounted) return;

                                        Navigator.pop(modalContext);
                                        WidgetsBinding.instance
                                            .addPostFrameCallback((_) {
                                          if (!parentContext.mounted) {
                                            return;
                                          }
                                          ScaffoldMessenger.of(parentContext)
                                              .showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                'Uspješno dodano ${quantity.toStringAsFixed(quantity % 1 == 0 ? 0 : 2)} ${inventoryUnitDisplayLabel(item.unit)}',
                                              ),
                                              backgroundColor: Colors.green,
                                            ),
                                          );
                                        });
                                      },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            );
          },
        );
      },
    ).whenComplete(submitting.dispose);
  }

  void _showRemoveStockModal(
    BuildContext context,
    InventoryItem item, {
    required InventoryCubit cubit,
    required String venueId,
    String? userName,
  }) {
    final servingStep = _selectedServing[item.id]?.servingSize;
    final stepQty =
        (item.isLiquidSellable && servingStep != null && servingStep > 0)
            ? servingStep
            : 1.0;
    final enforceServingStep =
        item.isLiquidSellable && servingStep != null && servingStep > 0;
    final quantityController = TextEditingController(
      text: item.isLiquidSellable && servingStep != null
          ? servingStep.toStringAsFixed(servingStep % 1 == 0 ? 0 : 2)
          : '',
    );
    final formKey = GlobalKey<FormState>();
    final parentContext = context;

    final submitting = ValueNotifier(false);
    showAppModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      isScrollControlled: true,
      builder: (modalContext) {
        final theme = Theme.of(modalContext);
        return ValueListenableBuilder<bool>(
          valueListenable: submitting,
          builder: (context, isSubmitting, _) {
            return PopScope(
              canPop: !isSubmitting,
              child: AppModalScrollBody(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.local_drink,
                              color: theme.colorScheme.primary, size: 24),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              item.name,
                              style: Theme.of(modalContext)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: isSubmitting
                                ? null
                                : () => Navigator.pop(modalContext),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      ValueListenableBuilder<TextEditingValue>(
                        valueListenable: quantityController,
                        builder: (_, textValue, __) {
                          final enteredQty =
                              tryParseDecimalInput(textValue.text) ?? 0;
                          final hasChange = enteredQty > 0;
                          final remainingQty = (item.quantity - enteredQty)
                              .clamp(0.0, double.infinity);

                          return AnimatedContainer(
                              width: double.infinity,
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: hasChange
                                    ? Colors.red.withValues(alpha: 0.2)
                                    : theme.cardColor,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: hasChange
                                      ? Colors.red
                                      : theme.dividerColor.withOpacity(0.6),
                                  width: hasChange ? 2 : 0,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Text(
                                    'Uklanjanje zaliha',
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: hasChange
                                          ? theme.colorScheme.error
                                          : theme.textTheme.bodyMedium?.color
                                              ?.withOpacity(0.7),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    hasChange
                                        ? '${remainingQty.toStringAsFixed(remainingQty % 1 == 0 ? 0 : 2)} ${inventoryUnitDisplayLabel(item.unit)} preostalo'
                                        : 'Trenutno: ${item.quantity.toStringAsFixed(item.quantity % 1 == 0 ? 0 : 2)} ${inventoryUnitDisplayLabel(item.unit)}',
                                    style: theme.textTheme.titleLarge?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: hasChange
                                          ? Colors.red
                                          : theme.textTheme.titleLarge?.color,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 24),
                        QuantityStepperField(
                          controller: quantityController,
                          enabled: !isSubmitting,
                          stepQty: stepQty,
                          onDecrement: () {
                            final current =
                                tryParseDecimalInput(quantityController.text) ??
                                    0;
                            if (current > 0) {
                              quantityController.text = formatQuantityValue(
                                (current - stepQty).clamp(0.0, double.infinity),
                                stepQty,
                              );
                            }
                          },
                          onIncrement: () {
                            final current =
                                tryParseDecimalInput(quantityController.text) ??
                                    0;
                            final newValue =
                                (current + stepQty).clamp(0.0, item.quantity);
                            quantityController.text =
                                formatQuantityValue(newValue, stepQty);
                          },
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Unesite količinu';
                            }
                            final qty = tryParseDecimalInput(value);
                            if (qty == null || qty <= 0) {
                              return 'Količina mora biti veća od 0';
                            }
                            if (qty > item.quantity) {
                              return 'Količina ne može preći ${item.quantity}';
                            }
                            if (enforceServingStep) {
                              if (qty < stepQty) {
                                return 'Minimalno uklanjanje je ${stepQty.toStringAsFixed(stepQty % 1 == 0 ? 0 : 2)} ${inventoryUnitDisplayLabel(item.unit)}';
                              }
                              final ratio = qty / stepQty;
                              final isMultiple =
                                  (ratio - ratio.round()).abs() < 0.0001;
                              if (!isMultiple) {
                                return 'Uklanjanje mora biti višekratnik od ${stepQty.toStringAsFixed(stepQty % 1 == 0 ? 0 : 2)} ${inventoryUnitDisplayLabel(item.unit)}';
                              }
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 24),
                        ShiftModalButtonRow(
                          secondaryLabel: 'Odustani',
                          primaryLabel: 'Potvrdi',
                          secondary: AppButton(
                            label: 'Odustani',
                            variant: AppButtonVariant.cancel,
                            fullWidth: true,
                            onPressed: isSubmitting
                                ? null
                                : () => Navigator.pop(modalContext),
                          ),
                          primary: AppButton(
                            label: 'Potvrdi',
                            variant: AppButtonVariant.destructive,
                            fullWidth: true,
                            isLoading: isSubmitting,
                            onPressed: isSubmitting
                                ? null
                                : () async {
                                        if (!formKey.currentState!.validate()) {
                                          return;
                                        }
                                        submitting.value = true;
                                        try {
                                          final quantity = parseDecimalInput(
                                              quantityController.text);
                                          final shiftCubit =
                                              parentContext.read<ShiftCubit>();
                                          await cubit.removeStock(
                                            itemId: item.id,
                                            quantity: quantity,
                                            venueId: venueId,
                                            employeeName: userName,
                                          );
                                          _recordSaleWithCubit(
                                              shiftCubit, item, quantity);
                                          if (modalContext.mounted) {
                                            Navigator.pop(modalContext);
                                            WidgetsBinding.instance
                                                .addPostFrameCallback((_) {
                                              if (parentContext.mounted) {
                                                ScaffoldMessenger.of(
                                                        parentContext)
                                                    .showSnackBar(
                                                  SnackBar(
                                                    content: Text(
                                                      'Uspješno uklonjeno ${quantity.toStringAsFixed(quantity % 1 == 0 ? 0 : 2)} ${inventoryUnitDisplayLabel(item.unit)}',
                                                    ),
                                                    backgroundColor:
                                                        Colors.green,
                                                  ),
                                                );
                                              }
                                            });
                                          }
                                        } catch (e) {
                                          if (modalContext.mounted) {
                                            ScaffoldMessenger.of(modalContext)
                                                .showSnackBar(
                                              SnackBar(
                                                content: Text(userFacingError(
                                                  e,
                                                  fallback:
                                                      'Nije moguće ukloniti zalihe. Pokušajte ponovo.',
                                                )),
                                                backgroundColor: Colors.red,
                                                duration:
                                                    const Duration(seconds: 4),
                                              ),
                                            );
                                            submitting.value = false;
                                          }
                                        }
                                      },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            );
          },
        );
      },
    ).whenComplete(submitting.dispose);
  }
}

/// Owns [TextEditingController] so it is disposed after the sheet subtree
/// unmounts (avoids framework assertions when closing the modal).
/// 3×3 dot square for reorder drag affordance (top-right on item cards).
class _ReorderNineDotGrip extends StatelessWidget {
  const _ReorderNineDotGrip({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    const double dot = 3.2;
    const double gap = 2.8;
    return SizedBox(
      width: dot * 3 + gap * 2,
      height: dot * 3 + gap * 2,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: List.generate(
          3,
          (_) => Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(
              3,
              (_) => Container(
                width: dot,
                height: dot,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Quantity tap sheet disabled — restore with _showInventoryQuantitySheet above.
//
// class _InventoryQuantitySheetContent extends StatefulWidget { ... }
// class _InventoryQuantitySheetContentState extends State<...> { ... }

// Quick +/- buttons disabled — restore with item card quantity row above.
//
// class _InventoryRepeatButton extends StatefulWidget {
//   final VoidCallback onTap;
//   final IconData icon;
//   final Color backgroundColor;
//   final Color borderColor;
//   final Color iconColor;
//
//   const _InventoryRepeatButton({
//     required this.onTap,
//     required this.icon,
//     required this.backgroundColor,
//     required this.borderColor,
//     required this.iconColor,
//   });
//
//   @override
//   State<_InventoryRepeatButton> createState() => _InventoryRepeatButtonState();
// }
//
// class _InventoryRepeatButtonState extends State<_InventoryRepeatButton> {
//   Timer? _timer;
//
//   void _startRepeating() {
//     widget.onTap();
//     _timer = Timer(const Duration(milliseconds: 400), () {
//       _timer = Timer.periodic(const Duration(milliseconds: 120), (_) {
//         widget.onTap();
//       });
//     });
//   }
//
//   void _stopRepeating() {
//     _timer?.cancel();
//     _timer = null;
//   }
//
//   @override
//   void dispose() {
//     _stopRepeating();
//     super.dispose();
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return GestureDetector(
//       onLongPressStart: (_) => _startRepeating(),
//       onLongPressEnd: (_) => _stopRepeating(),
//       onLongPressCancel: _stopRepeating,
//       child: Material(
//         color: Colors.transparent,
//         child: InkWell(
//           onTap: widget.onTap,
//           borderRadius: BorderRadius.circular(8),
//           child: Container(
//             padding: const EdgeInsets.all(8),
//             decoration: BoxDecoration(
//               color: widget.backgroundColor,
//               borderRadius: BorderRadius.circular(8),
//               border: Border.all(
//                 color: widget.borderColor,
//                 width: 1,
//               ),
//             ),
//             child: Icon(
//               widget.icon,
//               color: widget.iconColor,
//               size: 18,
//             ),
//           ),
//         ),
//       ),
//     );
//   }
// }
