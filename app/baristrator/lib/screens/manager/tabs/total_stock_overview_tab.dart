import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../bloc/inventory/inventory_cubit.dart';
import '../../../bloc/inventory/inventory_state.dart';
import '../../../bloc/stock_warning/stock_warning_cubit.dart';
import '../../../bloc/stock_warning/stock_warning_state.dart';
import '../../../models/inventory_item.dart';
import '../../../utils/inventory_unit.dart';
import '../widgets/stock_overview.dart';
import '../../../widgets/app_bar_filter_pill.dart';
import '../../../widgets/branded_app_bar_title.dart';
import '../../../widgets/modal_sheet_surface.dart';
import '../../../widgets/filter_sort_sheet.dart';
import '../../../widgets/profile_avatar_button.dart';

class TotalStockOverviewTab extends StatefulWidget {
  final String venueId;
  final String venueName;
  final String? userName;

  const TotalStockOverviewTab({
    super.key,
    required this.venueId,
    required this.venueName,
    this.userName,
  });

  @override
  State<TotalStockOverviewTab> createState() => _TotalStockOverviewTabState();
}

class _TotalStockOverviewTabState extends State<TotalStockOverviewTab> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQueryLower = '';

  ItemCategory? _categoryFilter;
  StockOverviewSort _sort = StockOverviewSort.nameAsc;
  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      if (!mounted) return;
      setState(() => _searchQueryLower = _searchController.text.toLowerCase());
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Widget _buildSliverAppBar(BuildContext context) {
    return SliverAppBar(
      expandedHeight: 180.0 + ModalSheetSurface.capExtent,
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
                      const BrandedAppBarTitle('Ukupno stanje'),
                    ],
                  ),
                ),
                titlePadding: const EdgeInsets.only(
                    bottom: 64 + ModalSheetSurface.capHeight),
                background: const SizedBox.shrink(),
              ),
            ],
          );
        },
      ),
      leadingWidth: 50,
      leading: ProfileAvatarButton(userName: widget.userName),
      bottom: ModalSheetAppBarBottom(
        child: AppBarFilterPillsRow(
          children: [
            _buildCategoryPill(context),
            _buildSortPill(context),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryPill(BuildContext context) {
    return AppBarFilterPill(
      label: 'Kategorije',
      leadingIcon: Icons.category_outlined,
      isActive: _categoryFilter != null,
      showInactiveBorder: true,
      elevation: 1,
      horizontalPadding: 16,
      onTap: () => _openCategoryModal(context),
    );
  }

  Widget _buildSortPill(BuildContext context) {
    return AppBarFilterPill(
      label: 'Sortiranje',
      leadingIcon: Icons.sort,
      isActive: _sort != StockOverviewSort.nameAsc,
      showInactiveBorder: true,
      elevation: 1,
      horizontalPadding: 16,
      onTap: () => _openSortModal(context),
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
          suffixIcon: _searchQueryLower.isNotEmpty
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

  Future<void> _openCategoryModal(BuildContext context) async {
    ItemCategory? category = _categoryFilter;

    const overviewCategories = <ItemCategory>[
      ItemCategory.topliNapitci,
      ItemCategory.gaziranoPrice,
      ItemCategory.negaziranoPrice,
      ItemCategory.zestokoPrice,
      ItemCategory.alkoholnoPrice,
      ItemCategory.ostalo,
    ];

    await showFilterSortSheet(
      context: context,
      builder: (sheetContext, setSheetState) {
        return FilterSortSheetScaffold(
          sheetContext: sheetContext,
          title: 'Kategorije',
          showReset: category != null,
          onReset: () => setSheetState(() => category = null),
          onApply: () {
            setState(() => _categoryFilter = category);
            Navigator.pop(sheetContext);
          },
          children: [
            FilterSortSheetSection<ItemCategory?>(
              selected: category,
              onSelected: (v) => setSheetState(() => category = v),
              options: [
                const FilterSortOption<ItemCategory?>(
                  value: null,
                  label: 'Sve',
                ),
                for (final cat in overviewCategories)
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

  Future<void> _openSortModal(BuildContext context) async {
    StockOverviewSort sort = _sort;

    await showFilterSortSheet(
      context: context,
      builder: (sheetContext, setSheetState) {
        return FilterSortSheetScaffold(
          sheetContext: sheetContext,
          title: 'Sortiranje',
          showReset: sort != StockOverviewSort.nameAsc,
          onReset: () => setSheetState(() => sort = StockOverviewSort.nameAsc),
          onApply: () {
            setState(() => _sort = sort);
            Navigator.pop(sheetContext);
          },
          children: [
            FilterSortSheetSection<StockOverviewSort>(
              selected: sort,
              onSelected: (v) => setSheetState(() => sort = v),
              options: const [
                FilterSortOption(
                  value: StockOverviewSort.nameAsc,
                  label: 'Naziv A–Ž',
                ),
                FilterSortOption(
                  value: StockOverviewSort.totalAsc,
                  label: 'Stanje ↑',
                ),
                FilterSortOption(
                  value: StockOverviewSort.totalDesc,
                  label: 'Stanje ↓',
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: BlocBuilder<InventoryCubit, InventoryState>(
        builder: (context, invState) {
          return RefreshIndicator(
            onRefresh: () async {
              await context
                  .read<InventoryCubit>()
                  .refreshInventory(widget.venueId);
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
                onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
                behavior: HitTestBehavior.translucent,
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    _buildSliverAppBar(context),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                        child: _buildSearchField(context),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        child: const StockOverviewLocationLegend(),
                      ),
                    ),
                    if (invState is InventoryLoading)
                      const SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (invState is InventoryError)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(
                          child: Text(
                            invState.message,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      )
                    else if (invState is InventoryLoaded)
                      _buildOverviewListSliver(context, invState.items)
                    else
                      const SliverFillRemaining(child: SizedBox.shrink()),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildOverviewListSliver(
      BuildContext context, List<InventoryItem> items) {
    final grouped = groupItemsByArticle(items);
    return BlocBuilder<StockWarningCubit, StockWarningState>(
      builder: (context, warningState) {
        final thresholds = context.read<StockWarningCubit>().currentThresholds;
        final entries = overviewFilteredSortedEntries(
          grouped,
          categoryFilter: _categoryFilter,
          sort: _sort,
          searchQueryLower: _searchQueryLower,
        );

        if (grouped.isEmpty) {
          return const SliverFillRemaining(
            hasScrollBody: false,
            child: Center(child: Text('Nema artikala za prikaz.')),
          );
        }

        if (warningState is StockWarningLoading && thresholds.isEmpty) {
          return const SliverFillRemaining(
            hasScrollBody: false,
            child: Center(child: CircularProgressIndicator()),
          );
        }

        if (entries.isEmpty) {
          return SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Text(
                _searchQueryLower.trim().isNotEmpty
                    ? 'Nema rezultata za pretragu.'
                    : 'Nema artikala za prikaz.',
              ),
            ),
          );
        }

        return SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          sliver: SliverList.builder(
            itemCount: entries.length,
            itemBuilder: (context, index) {
              final key = entries[index].key;
              final name = key.split('|').first;
              final data = entries[index].value;
              final total = data.bar + data.storage;
              final unit = inventoryUnitDisplayLabel(data.unit);
              return StockOverviewTile(
                name: name,
                total: total,
                unit: unit,
                barQuantity: data.bar,
                storageQuantity: data.storage,
                threshold: thresholds[data.unit],
              );
            },
          ),
        );
      },
    );
  }
}
