import 'package:baristrator/widgets/app_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../../bloc/logs/logs_cubit.dart';
import '../../../bloc/logs/logs_state.dart';
import '../../../models/inventory_log.dart';
import '../../../widgets/app_bar_filter_pill.dart';
import '../../../widgets/app_bar_square_action.dart';
import '../../../widgets/filter_sort_sheet.dart';
import '../../../widgets/profile_avatar_button.dart';

enum _LogsDateRange { all, today, last7Days, thisMonth }

enum _LogsSortOrder { newestFirst, oldestFirst }

class LogsTab extends StatefulWidget {
  final String venueId;

  /// When true (employee dashboard): no per-employee filter, no swipe-delete; title "Moji zapisnici".
  /// RLS should return only that user's rows.
  final bool employeeSelfView;

  const LogsTab({
    super.key,
    required this.venueId,
    this.employeeSelfView = false,
  });

  @override
  State<LogsTab> createState() => _LogsTabState();
}

class _LogsTabState extends State<LogsTab> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => false; // Don't keep alive so we reload each time

  String? _selectedEmployee; // null = all employees
  LogAction? _selectedActionFilter; // null = all actions
  _LogsDateRange _selectedDateRange = _LogsDateRange.all;
  _LogsSortOrder _sortOrder = _LogsSortOrder.newestFirst;
  List<String> _employeeNames = [];
  DateTime? _lastRefreshedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadLogs();
    });
  }

  void _loadLogs() {
    context.read<LogsCubit>().loadLogs(widget.venueId);
  }

  String _formatLastRefreshed(DateTime at) {
    final now = DateTime.now();
    final diff = now.difference(at);
    if (diff.inSeconds < 60) return 'Osvježeno: upravo sada';
    if (diff.inMinutes < 60) return 'Osvježeno: prije ${diff.inMinutes} min';
    if (diff.inHours < 24) return 'Osvježeno: prije ${diff.inHours} h';
    return 'Osvježeno: ${DateFormat('d.M. HH:mm').format(at)}';
  }

  void _updateEmployeeNames(List<InventoryLog> logs) {
    final names = logs
        .map((log) => log.employeeName)
        .whereType<String>()
        .toSet()
        .toList()
      ..sort();
    if (mounted) {
      setState(() {
        _employeeNames = names;
        if (_selectedEmployee != null && !names.contains(_selectedEmployee)) {
          _selectedEmployee = null;
        }
      });
    }
  }

  @override
  void didUpdateWidget(LogsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Reload logs if venueId changed
    if (oldWidget.venueId != widget.venueId ||
        oldWidget.employeeSelfView != widget.employeeSelfView) {
      _loadLogs();
    }
  }

  String get _logsTitle =>
      widget.employeeSelfView ? 'Moji zapisnici' : 'Zapisnici';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    super.build(context); // Required for AutomaticKeepAliveClientMixin
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: BlocConsumer<LogsCubit, LogsState>(
        listener: (context, state) {
          if (state is LogsLoaded && !widget.employeeSelfView) {
            _updateEmployeeNames(state.logs);
          }
        },
        builder: (context, state) {
          if (state is LogsLoading) {
            return RefreshIndicator(
              onRefresh: () async {
                await context.read<LogsCubit>().refreshLogs(widget.venueId);
                if (mounted && context.read<LogsCubit>().state is LogsLoaded) {
                  setState(() => _lastRefreshedAt = DateTime.now());
                }
              },
              color: Colors.white,
              backgroundColor: Colors.brown[500],
              strokeWidth: 3.0,
              displacement: 90.0,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  _buildSliverAppBar(),
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: CircularProgressIndicator(),
                    ),
                  ),
                ],
              ),
            );
          }

          if (state is LogsError) {
            return RefreshIndicator(
              onRefresh: () async {
                await context.read<LogsCubit>().loadLogs(widget.venueId);
                if (mounted && context.read<LogsCubit>().state is LogsLoaded) {
                  setState(() => _lastRefreshedAt = DateTime.now());
                }
              },
              color: Colors.white,
              backgroundColor: Colors.brown[500],
              strokeWidth: 3.0,
              displacement: 90.0,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  _buildSliverAppBar(),
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.error_outline,
                              size: 64, color: Colors.red),
                          const SizedBox(height: 16),
                          Text(
                            state.message,
                            style: const TextStyle(color: Colors.red),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton(
                            onPressed: () {
                              context
                                  .read<LogsCubit>()
                                  .loadLogs(widget.venueId);
                            },
                            child: const Text('Pokušaj ponovo'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          }

          if (state is LogsLoaded) {
            final filteredLogs = _applyFilters(state.logs);

            if (state.logs.isEmpty) {
              return RefreshIndicator(
                onRefresh: () async {
                  await context.read<LogsCubit>().refreshLogs(widget.venueId);
                  if (mounted && context.read<LogsCubit>().state is LogsLoaded) {
                    setState(() => _lastRefreshedAt = DateTime.now());
                  }
                },
                color: Colors.white,
                backgroundColor: Colors.brown[500],
                strokeWidth: 3.0,
                displacement: 90.0,
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    _buildSliverAppBar(),
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.list,
                              size: 64,
                              color: Theme.of(context)
                                  .iconTheme
                                  .color
                                  ?.withOpacity(0.6),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Još nema zapisnika',
                              style: TextStyle(
                                fontSize: 18,
                                color: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.color
                                    ?.withOpacity(0.7),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 32),
                              child: Text(
                                'Zapisnici će se pojaviti kada dodate, uklonite ili premjestite zalihe.\n\nPovucite nadole za osvježavanje.',
                                style: TextStyle(
                                  color: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.color
                                      ?.withOpacity(0.7),
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }

            return RefreshIndicator(
              onRefresh: () async {
                await context.read<LogsCubit>().refreshLogs(widget.venueId);
                if (mounted && context.read<LogsCubit>().state is LogsLoaded) {
                  setState(() => _lastRefreshedAt = DateTime.now());
                }
              },
              color: Colors.white,
              backgroundColor: Colors.brown[500],
              strokeWidth: 3.0,
              displacement: 90.0,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  _buildSliverAppBar(),
                  filteredLogs.isEmpty
                      ? SliverFillRemaining(
                          hasScrollBody: false,
                          child: Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.filter_list_off,
                                  size: 64,
                                  color: Theme.of(context)
                                      .iconTheme
                                      .color
                                      ?.withOpacity(0.6),
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'Nijedan zapisnik ne odgovara filterima',
                                  style: TextStyle(
                                    fontSize: 18,
                                    color: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.color
                                        ?.withOpacity(0.7),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : _buildLogsListSliver(filteredLogs),
                ],
              ),
            );
          }

          return const SizedBox.shrink();
        },
      ),
    );
  }

  List<InventoryLog> _applyFilters(List<InventoryLog> logs) {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);

    DateTime? rangeStart;
    switch (_selectedDateRange) {
      case _LogsDateRange.today:
        rangeStart = todayStart;
        break;
      case _LogsDateRange.last7Days:
        rangeStart = todayStart.subtract(const Duration(days: 6));
        break;
      case _LogsDateRange.thisMonth:
        rangeStart = DateTime(now.year, now.month, 1);
        break;
      case _LogsDateRange.all:
        rangeStart = null;
        break;
    }

    var filtered = logs.where((log) {
      final employeeMatch = widget.employeeSelfView ||
          _selectedEmployee == null ||
          log.employeeName == _selectedEmployee;
      final actionMatch =
          _selectedActionFilter == null || log.action == _selectedActionFilter;
      final dateMatch =
          rangeStart == null || !log.createdAt.isBefore(rangeStart);
      return employeeMatch && actionMatch && dateMatch;
    }).toList();

    filtered.sort((a, b) => _sortOrder == _LogsSortOrder.newestFirst
        ? b.createdAt.compareTo(a.createdAt)
        : a.createdAt.compareTo(b.createdAt));

    return filtered;
  }

  bool get _hasActiveDateOrSort =>
      _selectedDateRange != _LogsDateRange.all ||
      _sortOrder != _LogsSortOrder.newestFirst;

  String get _selectedEmployeeLabel =>
      _selectedEmployee ?? 'Svi zaposlenici';

  String get _selectedActionLabel {
    if (_selectedActionFilter == null) return 'Sve radnje';
    switch (_selectedActionFilter!) {
      case LogAction.add:
        return 'Dodaj';
      case LogAction.remove:
        return 'Ukloni';
      case LogAction.move:
        return 'Premjesti';
      case LogAction.shiftCash:
        return 'Smjena (gotovina)';
      case LogAction.correction:
        return 'Ispravka';
    }
  }

  Widget _buildSliverAppBar() {
    return SliverAppBar(
      expandedHeight: 180.0,
      collapsedHeight: 56,
      pinned: true,
      stretch: true,
      backgroundColor: Colors.transparent,
      foregroundColor: Colors.white,
      leadingWidth: 50,
      leading: const ProfileAvatarButton(),
      actions: [
        AppBarSquareAction(
          icon: Icons.tune,
          tooltip: 'Period i sortiranje',
          isActive: _hasActiveDateOrSort,
          onPressed: () => _showFilterSortSheet(context),
        ),
      ],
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
                        _logsTitle,
                        style: Theme.of(context)
                            .textTheme
                            .titleLarge
                            ?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                      ),
                      if (_lastRefreshedAt != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          _formatLastRefreshed(_lastRefreshedAt!),
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(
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
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(56),
        child: AppBarFilterPillsRow(
          children: [
            if (!widget.employeeSelfView) _buildEmployeePill(context),
            _buildActionPill(context),
          ],
        ),
      ),
    );
  }

  Widget _buildEmployeePill(BuildContext context) {
    final iconColor = Theme.of(context).iconTheme.color?.withOpacity(0.7);
    return AppBarFilterPill(
      label: _selectedEmployeeLabel,
      leadingIcon: Icons.person_outline,
      leadingIconColor: iconColor,
      chevronColor: iconColor,
      horizontalPadding: 16,
      onTap: () => _openEmployeeModal(context),
    );
  }

  Widget _buildActionPill(BuildContext context) {
    final iconColor = Theme.of(context).iconTheme.color?.withOpacity(0.7);
    return AppBarFilterPill(
      label: _selectedActionLabel,
      leadingIcon: Icons.filter_list,
      leadingIconColor: iconColor,
      chevronColor: iconColor,
      horizontalPadding: 16,
      onTap: () => _openActionModal(context),
    );
  }

  Future<void> _openEmployeeModal(BuildContext context) async {
    String? employee = _selectedEmployee;

    await showFilterSortSheet(
      context: context,
      builder: (sheetContext, setSheetState) {
        return FilterSortSheetScaffold(
          sheetContext: sheetContext,
          title: 'Zaposlenik',
          showReset: employee != null,
          onReset: () => setSheetState(() => employee = null),
          onApply: () {
            setState(() => _selectedEmployee = employee);
            Navigator.pop(sheetContext);
          },
          children: [
            FilterSortSheetSection<String?>(
              selected: employee,
              onSelected: (v) => setSheetState(() => employee = v),
              options: [
                const FilterSortOption<String?>(
                  value: null,
                  label: 'Svi zaposlenici',
                ),
                for (final name in _employeeNames)
                  FilterSortOption<String?>(value: name, label: name),
              ],
            ),
          ],
        );
      },
    );
  }

  Future<void> _openActionModal(BuildContext context) async {
    LogAction? action = _selectedActionFilter;

    await showFilterSortSheet(
      context: context,
      builder: (sheetContext, setSheetState) {
        return FilterSortSheetScaffold(
          sheetContext: sheetContext,
          title: 'Radnja',
          showReset: action != null,
          onReset: () => setSheetState(() => action = null),
          onApply: () {
            setState(() => _selectedActionFilter = action);
            Navigator.pop(sheetContext);
          },
          children: [
            FilterSortSheetSection<LogAction?>(
              selected: action,
              onSelected: (v) => setSheetState(() => action = v),
              options: const [
                FilterSortOption<LogAction?>(
                  value: null,
                  label: 'Sve radnje',
                ),
                FilterSortOption<LogAction?>(
                  value: LogAction.add,
                  label: 'Dodaj',
                ),
                FilterSortOption<LogAction?>(
                  value: LogAction.remove,
                  label: 'Ukloni',
                ),
                FilterSortOption<LogAction?>(
                  value: LogAction.move,
                  label: 'Premjesti',
                ),
                FilterSortOption<LogAction?>(
                  value: LogAction.shiftCash,
                  label: 'Smjena (gotovina)',
                ),
                FilterSortOption<LogAction?>(
                  value: LogAction.correction,
                  label: 'Ispravka',
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  void _showFilterSortSheet(BuildContext context) {
    _LogsDateRange dateRange = _selectedDateRange;
    _LogsSortOrder sort = _sortOrder;

    showFilterSortSheet(
      context: context,
      builder: (sheetContext, setSheetState) {
        final hasActive = dateRange != _LogsDateRange.all ||
            sort != _LogsSortOrder.newestFirst;

        return FilterSortSheetScaffold(
          sheetContext: sheetContext,
          title: 'Period i sortiranje',
          showReset: hasActive,
          onReset: () => setSheetState(() {
            dateRange = _LogsDateRange.all;
            sort = _LogsSortOrder.newestFirst;
          }),
          onApply: () {
            setState(() {
              _selectedDateRange = dateRange;
              _sortOrder = sort;
            });
            Navigator.pop(sheetContext);
          },
          children: [
            FilterSortSheetSection<_LogsSortOrder>(
              title: 'Sortiranje',
              selected: sort,
              onSelected: (v) => setSheetState(() => sort = v),
              options: const [
                FilterSortOption(
                  value: _LogsSortOrder.newestFirst,
                  label: 'Najnoviji prvo',
                ),
                FilterSortOption(
                  value: _LogsSortOrder.oldestFirst,
                  label: 'Najstariji prvo',
                ),
              ],
            ),
            FilterSortSheetSection<_LogsDateRange>(
              title: 'Period',
              selected: dateRange,
              onSelected: (v) => setSheetState(() => dateRange = v),
              options: const [
                FilterSortOption(
                  value: _LogsDateRange.all,
                  label: 'Svi datumi',
                ),
                FilterSortOption(
                  value: _LogsDateRange.today,
                  label: 'Danas',
                ),
                FilterSortOption(
                  value: _LogsDateRange.last7Days,
                  label: 'Zadnjih 7 dana',
                ),
                FilterSortOption(
                  value: _LogsDateRange.thisMonth,
                  label: 'Ovaj mjesec',
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _buildLogsListSliver(List<InventoryLog> logs) {
    // Group logs by date
    final Map<String, List<InventoryLog>> groupedLogs = {};
    for (final log in logs) {
      final dateKey = DateFormat('EEEE, d. MMMM').format(log.createdAt);
      if (!groupedLogs.containsKey(dateKey)) {
        groupedLogs[dateKey] = [];
      }
      groupedLogs[dateKey]!.add(log);
    }

    return SliverPadding(
      padding: const EdgeInsets.all(16),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final dateKey = groupedLogs.keys.elementAt(index);
            final logsForDate = groupedLogs[dateKey]!;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (index > 0) const SizedBox(height: 24),
                _buildDateHeader(dateKey),
                const SizedBox(height: 12),
                ...logsForDate.map((log) => _buildLogCard(log)),
              ],
            );
          },
          childCount: groupedLogs.length,
        ),
      ),
    );
  }

  Widget _buildDateHeader(String date) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          Icon(Icons.calendar_today,
              size: 14,
              color: Colors.grey[600]),
          const SizedBox(width: 8),
          Text(
            date.toUpperCase(),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Colors.grey[600]
                  ?.withValues(alpha: 0.8),
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLogCard(InventoryLog log) {
    final body = _buildLogCardBody(log);
    if (widget.employeeSelfView) {
      return body;
    }
    return Dismissible(
      key: Key(log.id),
      direction: DismissDirection.endToStart,
      confirmDismiss: (direction) async {
        return await showDialog<bool>(
              context: context,
              builder: (BuildContext context) {
                return AlertDialog(
                  backgroundColor: Theme.of(context).scaffoldBackgroundColor,
                  title: const Text('Obriši zapisnik'),
                  content: const Text(
                      'Jeste li sigurni da želite obrisati ovaj zapisnik?'),
                  actions: [
                    AppButton(
                      label: 'Odustani',
                      variant: AppButtonVariant.cancel,
                      onPressed: () => Navigator.of(context).pop(false),
                    ),
                    const SizedBox(height: 16),
                    AppButton(
                      label: 'Obriši',
                      variant: AppButtonVariant.destructive,
                      onPressed: () => Navigator.of(context).pop(true),
                    ),
                  ],
                );
              },
            ) ??
            false;
      },
      onDismissed: (direction) async {
        await context.read<LogsCubit>().deleteLog(log.id, widget.venueId);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Zapisnik je uspješno obrisan'),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 2),
            ),
          );
        }
      },
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: Colors.red,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Icon(
          Icons.delete,
          color: Colors.white,
          size: 32,
        ),
      ),
      child: body,
    );
  }

  Widget _buildLogCardBody(InventoryLog log) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _buildActionIcon(log.action),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _getActionName(log.action),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).textTheme.bodyLarge?.color,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      DateFormat('d. MMM HH:mm').format(log.createdAt),
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.color
                            ?.withOpacity(0.7),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              color: Colors.grey.withAlpha(50),
              borderRadius: BorderRadius.circular(8),
            ),
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                Icon(Icons.inventory_2,
                    size: 18,
                    color:
                        Theme.of(context).iconTheme.color?.withOpacity(0.7)),
                const SizedBox(width: 8),
                Expanded(
                  child: log.action == LogAction.shiftCash
                      ? _buildShiftCashTitle(context, log.itemName)
                      : Text(
                          log.itemName,
                          style: TextStyle(
                            fontSize: 16,
                            color: Theme.of(context).textTheme.bodyLarge?.color,
                          ),
                        ),
                ),
                if (log.action != LogAction.shiftCash)
                  Text(
                    log.getQuantityDisplay(),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).textTheme.bodyLarge?.color,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            log.getLocationDescription(),
            style: TextStyle(
              fontSize: 13,
              color: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.color
                  ?.withOpacity(0.7),
            ),
          ),
          if (log.employeeName != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.person,
                    size: 16,
                    color:
                        Theme.of(context).iconTheme.color?.withOpacity(0.7)),
                const SizedBox(width: 6),
                Text(
                  log.employeeName!,
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.color
                        ?.withOpacity(0.7),
                  ),
                ),
              ],
            ),
          ],
          if (log.notes != null && log.action != LogAction.shiftCash) ...[
            const SizedBox(height: 8),
            Text(
              log.notes!,
              style: const TextStyle(
                fontSize: 12,
                color: Colors.orange,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildActionIcon(LogAction action) {
    IconData icon;
    Color iconColor;
    Color backgroundColor;

    switch (action) {
      case LogAction.shiftCash:
        icon = Icons.account_balance_wallet_outlined;
        iconColor = Colors.orange;
        backgroundColor = Colors.orange.withValues(alpha: 0.2);
        break;
      case LogAction.move:
        icon = Icons.arrow_forward;
        iconColor = Colors.blue;
        backgroundColor = Colors.blue.withValues(alpha: 0.2);
        break;
      case LogAction.remove:
        icon = Icons.remove;
        iconColor = Colors.red;
        backgroundColor = Colors.red.withValues(alpha: 0.2);
        break;
      case LogAction.add:
        icon = Icons.add;
        iconColor = Colors.green;
        backgroundColor = Colors.green.withValues(alpha: 0.2);
        break;
      case LogAction.correction:
        icon = Icons.edit_note;
        iconColor = Colors.amber;
        backgroundColor = Colors.amber.withValues(alpha: 0.2);
        break;
    }

    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(icon, color: iconColor, size: 20),
    );
  }

  Widget _buildShiftCashTitle(BuildContext context, String itemName) {
    const prefix = 'Izmjena početnog novca ';
    final baseStyle = TextStyle(
      fontSize: 16,
      color: Theme.of(context).textTheme.bodyLarge?.color,
    );
    final boldStyle = baseStyle.copyWith(fontWeight: FontWeight.w700);

    if (!itemName.startsWith(prefix) || !itemName.contains(' → ')) {
      return Text(itemName, style: baseStyle);
    }

    final rest = itemName.substring(prefix.length);
    final parts = rest.split(' → ');
    if (parts.length != 2) {
      return Text(itemName, style: baseStyle);
    }

    final oldVal = parts[0];
    final newVal = parts[1];

    return RichText(
      text: TextSpan(
        style: baseStyle,
        children: [
          const TextSpan(text: prefix),
          TextSpan(text: oldVal, style: boldStyle),
          const TextSpan(text: ' → '),
          TextSpan(text: newVal, style: boldStyle),
        ],
      ),
    );
  }

  String _getActionName(LogAction action) {
    switch (action) {
      case LogAction.shiftCash:
        return 'Smjena - gotovina';
      case LogAction.move:
        return 'Premještanje';
      case LogAction.remove:
        return 'Uklanjanje';
      case LogAction.add:
        return 'Dodavanje';
      case LogAction.correction:
        return 'Ispravka zaliha';
    }
  }
}
