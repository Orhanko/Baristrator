import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../bloc/shift/shift_cubit.dart';
import '../../../bloc/shift/shift_state.dart';
import '../../../models/shift.dart';
import '../../../models/shift_cost_entry.dart';
import '../../../utils/parse_decimal_input.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/app_modal_bottom_sheet.dart';
import '../../../widgets/shift_add_cost_sheet.dart';
import '../../../widgets/shift_detail_rows.dart';
import '../../../widgets/correction_sheet_colors.dart';
import '../../../widgets/app_text_field.dart';
import '../../../widgets/app_bar_filter_pill.dart';
import '../../../widgets/branded_app_bar_title.dart';
import '../../../widgets/modal_sheet_surface.dart';
import '../../../widgets/profile_avatar_button.dart';
import '../../../widgets/square_stretch.dart';

/// Employee-only shifts tab: start/end shift, active shift view, simple "shift ended" success.
/// No shift history and no full shift result detail (manager sees those in [ShiftsTab]).
class EmployeeShiftsTab extends StatefulWidget {
  final String venueId;
  final String? userName;

  const EmployeeShiftsTab({
    super.key,
    required this.venueId,
    this.userName,
  });

  @override
  State<EmployeeShiftsTab> createState() => _EmployeeShiftsTabState();
}

class _EmployeeShiftsTabState extends State<EmployeeShiftsTab> {
  DateTime? _lastRefreshedAt;

  List<Map<String, dynamic>> _menuItems = [];
  Map<String, double> _menuSalesTotals = {};
  bool _menuLoading = false;
  String? _activeShiftId;

  List<ShiftCostEntry> _costEntries = [];
  bool _costEntriesLoading = false;

  @override
  void initState() {
    super.initState();
    context.read<ShiftCubit>().loadShiftStatus(widget.venueId);
  }

  String get _userId =>
      Supabase.instance.client.auth.currentUser?.id ?? 'unknown';

  Future<void> _loadMenuData(String shiftId) async {
    setState(() => _menuLoading = true);
    try {
      final cubit = context.read<ShiftCubit>();
      final items = await cubit.getMenuItems(widget.venueId);
      final totals = await cubit.getShiftMenuSalesTotals(shiftId);
      if (mounted) {
        setState(() {
          _menuItems = items;
          _menuSalesTotals = totals;
          _menuLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _menuLoading = false);
    }
    await _loadCostEntries(shiftId);
  }

  Future<void> _loadCostEntries(String shiftId) async {
    if (!mounted) return;
    setState(() => _costEntriesLoading = true);
    try {
      final cubit = context.read<ShiftCubit>();
      final entries = await cubit.getCostEntries(shiftId);
      if (mounted) {
        setState(() {
          _costEntries = entries;
          _costEntriesLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _costEntriesLoading = false);
    }
  }

  Future<void> _recordMenuSale(Map<String, dynamic> item,
      {double qty = 1}) async {
    final cubit = context.read<ShiftCubit>();
    if (cubit.state is! ShiftActive) return;
    final itemId = item['id'] as String;
    final itemName = item['name'] as String;
    final price = (item['price'] as num).toDouble();
    final current = _menuSalesTotals[itemId] ?? 0;

    if (current + qty < 0) return;

    setState(() {
      _menuSalesTotals[itemId] = current + qty;
    });

    try {
      await cubit.recordSale(
        venueId: widget.venueId,
        itemId: itemId,
        itemName: itemName,
        quantity: qty,
        price: price,
        unit: 'pcs',
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _menuSalesTotals[itemId] = current;
        });
      }
    }
  }

  void _showMenuItemQuantityInput(Map<String, dynamic> item) {
    final itemId = item['id'] as String;
    final current = _menuSalesTotals[itemId] ?? 0;
    final controller = TextEditingController(
      text: current.toStringAsFixed(current % 1 == 0 ? 0 : 1),
    );

    showAppModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      isScrollControlled: true,
      builder: (modalContext) {
        return AppModalScrollBody(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.restaurant_menu,
                      color: Colors.orange[700], size: 24),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      item['name'] as String,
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
              const SizedBox(height: 16),
              TextField(
                controller: controller,
                autofocus: true,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Ukupna količina prodanih',
                  prefixIcon: Icon(Icons.numbers),
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange[700],
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () {
                    final newValue = tryParseDecimalInput(controller.text);
                    if (newValue == null || newValue < 0) return;
                    Navigator.pop(modalContext);
                    final diff = newValue - current;
                    if (diff != 0) {
                      _recordMenuSale(item, qty: diff);
                    }
                  },
                  child: const Text('Potvrdi',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _formatLastRefreshed(DateTime at) {
    final now = DateTime.now();
    final diff = now.difference(at);
    if (diff.inSeconds < 60) return 'Osvježeno: upravo sada';
    if (diff.inMinutes < 60) return 'Osvježeno: prije ${diff.inMinutes} min';
    if (diff.inHours < 24) return 'Osvježeno: prije ${diff.inHours} h';
    return 'Osvježeno: ${DateFormat('d.M. HH:mm').format(at)}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: BlocBuilder<ShiftCubit, ShiftState>(
        builder: (context, state) {
          return RefreshIndicator(
            onRefresh: () async {
              await context.read<ShiftCubit>().loadShiftStatus(widget.venueId);
              if (!mounted) return;
              final newState = context.read<ShiftCubit>().state;
              if (newState is ShiftActive) {
                await _loadMenuData(newState.shift.id);
              }
              if (newState is! ShiftLoading &&
                  newState is! ShiftInitial &&
                  newState is! ShiftError) {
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
                _buildSliverAppBar(context, state),
                ..._buildBodySlivers(context, state),
              ],
            ),
          );
        },
      ),
    );
  }

  List<Widget> _buildBodySlivers(BuildContext context, ShiftState state) {
    if (state is! ShiftActive && _activeShiftId != null) {
      _activeShiftId = null;
      _menuItems = [];
      _menuSalesTotals = {};
      _costEntries = [];
    }

    if (state is ShiftLoading || state is ShiftInitial) {
      return [
        const SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }
    if (state is ShiftError) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: _buildErrorView(context, state.message),
        ),
      ];
    }
    if (state is ShiftNoActive) {
      return [
        SliverPadding(
          padding: const EdgeInsets.all(16),
          sliver: SliverList(
            delegate: SliverChildListDelegate(
              _buildNoActiveShiftContentChildren(context),
            ),
          ),
        ),
      ];
    }
    if (state is ShiftActive) {
      if (_activeShiftId != state.shift.id) {
        _activeShiftId = state.shift.id;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _loadMenuData(state.shift.id);
        });
      }
      return [
        SliverPadding(
          padding: const EdgeInsets.all(16),
          sliver: SliverToBoxAdapter(
            child: _buildActiveShiftView(context, state.shift),
          ),
        ),
      ];
    }
    if (state is ShiftEnding) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: _buildEndingView(context),
        ),
      ];
    }
    if (state is ShiftEnded) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: _buildShiftEndedSuccessView(context, state.shift),
        ),
      ];
    }
    return [];
  }

  Widget _buildSliverAppBar(BuildContext context, ShiftState state) {
    return SliverAppBar(
      expandedHeight: 180.0 + ModalSheetSurface.capExtent,
      collapsedHeight: 56,
      pinned: true,
      stretch: true,
      backgroundColor: Colors.transparent,
      foregroundColor: Colors.white,
      leadingWidth: 50,
      leading: ProfileAvatarButton(userName: widget.userName),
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
                      const BrandedAppBarTitle('Smjene'),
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
                titlePadding: const EdgeInsets.only(
                    bottom: 64 + ModalSheetSurface.capHeight),
                background: const SizedBox.shrink(),
              ),
            ],
          );
        },
      ),
      bottom: ModalSheetAppBarBottom(
        child: AppBarFilterPillsRow(
          children: [_buildShiftActionPill(context, state)],
        ),
      ),
    );
  }

  Widget _buildShiftActionPill(BuildContext context, ShiftState state) {
    final isLoading =
        state is ShiftLoading || state is ShiftInitial || state is ShiftEnding;
    if (state is ShiftActive) {
      final shift = state.shift;
      final canCloseShift = shift.openedByUserId == null ||
          shift.openedByUserId == _userId ||
          shift.closeShiftAllowedUserId == _userId;
      if (canCloseShift) {
        return AppBarFilterPill(
          label: 'Završi smjenu',
          leadingIcon: Icons.stop_rounded,
          leadingIconColor: Colors.red[700],
          showChevron: false,
          showInactiveBorder: true,
          elevation: 1,
          horizontalPadding: 16,
          onTap: isLoading ? null : () => _showEndShiftDialog(context, shift),
        );
      }
      return AppBarFilterPill(
        label: 'Onemogućeno',
        leadingIcon: Icons.lock_outline,
        leadingIconColor: Colors.grey[600],
        labelColor: Colors.grey[600],
        showChevron: false,
        showInactiveBorder: true,
        elevation: 1,
        horizontalPadding: 16,
        onTap: null,
      );
    }
    return AppBarFilterPill(
      label: 'Započni smjenu',
      leadingIcon: Icons.play_arrow_rounded,
      leadingIconColor: Colors.green[700],
      showChevron: false,
      showInactiveBorder: true,
      elevation: 1,
      horizontalPadding: 16,
      onTap: isLoading ? null : () => _showStartShiftDialog(context),
    );
  }

  Widget _buildErrorView(BuildContext context, String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 64, color: Colors.red[300]),
            const SizedBox(height: 16),
            Text(
              'Nešto nije u redu',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              message.replaceAll('Exception: ', ''),
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: Colors.grey[600]),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () =>
                  context.read<ShiftCubit>().loadShiftStatus(widget.venueId),
              child: const Text('Pokušaj ponovo'),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildNoActiveShiftContentChildren(BuildContext context) {
    return [
      const SizedBox(height: 30),
      Icon(Icons.access_time_rounded,
          size: 80, color: Colors.grey.withValues(alpha: 0.7)),
      const SizedBox(height: 16),
      Text(
        'Nema aktivne smjene',
        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: Colors.grey.withValues(alpha: 0.7),
            ),
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 8),
      Text(
        'Započnite novu smjenu za praćenje prodaje',
        style: Theme.of(context)
            .textTheme
            .bodyLarge
            ?.copyWith(color: Colors.grey.withValues(alpha: 0.7)),
        textAlign: TextAlign.center,
      ),
    ];
  }

  Widget _buildActiveShiftView(BuildContext context, Shift shift) {
    final dateFormat = DateFormat('dd.MM.yyyy');
    final timeFormat = DateFormat('HH:mm');
    final duration = DateTime.now().difference(shift.startTime);
    final elapsed = duration.isNegative ? Duration.zero : duration;
    final hours = elapsed.inHours;
    final minutes = elapsed.inMinutes.remainder(60);
    final isOpener = shift.openedByUserId == _userId;
    final canCloseShift = shift.openedByUserId == null ||
        shift.openedByUserId == _userId ||
        shift.closeShiftAllowedUserId == _userId;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.green[300]!, width: 2),
            boxShadow: [
              BoxShadow(
                color: Colors.green.withOpacity(0.1),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const ActiveShiftStatusTitle(),
              const SizedBox(height: 20),
              ShiftInfoRow(
                label: 'Datum',
                value: dateFormat.format(shift.startTime.toLocal()),
                icon: Icons.calendar_today,
              ),
              const SizedBox(height: 12),
              ShiftInfoRow(
                label: 'Započeto u',
                value: timeFormat.format(shift.startTime.toLocal()),
                icon: Icons.access_time,
              ),
              const SizedBox(height: 12),
              ShiftInfoRow(
                label: 'Trajanje',
                value: '${hours}h ${minutes}m',
                icon: Icons.timer_outlined,
              ),
              const SizedBox(height: 12),
              ShiftInfoRow(
                label: 'Započeo/la',
                value: shift.openedByName ?? 'Nepoznato',
                icon: Icons.person_outline,
              ),
              const SizedBox(height: 12),
              if (canCloseShift)
                ShiftInfoRow(
                  label: 'Početni novac',
                  value: '${shift.startingMoney.toStringAsFixed(2)} KM',
                  icon: Icons.account_balance_wallet_outlined,
                  onValueTap: () =>
                      _showEditStartingMoneyBottomSheet(context, shift),
                )
              else
                ShiftInfoRow(
                  label: 'Početni novac',
                  value: 'Sakriveno',
                  icon: Icons.account_balance_wallet_outlined,
                  hidden: true,
                ),
            ],
          ),
        ),
        if (isOpener) ...[
          const SizedBox(height: 16),
          _buildWhoCanCloseSection(context, shift),
        ],
        const SizedBox(height: 16),
        _buildMenuItemsSection(context, enabled: canCloseShift),
        const SizedBox(height: 16),
        _buildCostSection(context, shift, visible: canCloseShift),
        const SizedBox(height: 16),
        const CorrectionInfoBanner(
          message:
              'Idite na početnu karticu za upravljanje inventarom. Sve promjene artikala za prodaju bit će zabilježene za ovu smjenu.',
        ),
      ],
    );
  }

  Widget _buildMenuItemsSection(BuildContext context, {bool enabled = true}) {
    if (_menuLoading) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Theme.of(context).dividerColor.withValues(alpha: 0.3),
          ),
        ),
        child: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_menuItems.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Theme.of(context).dividerColor.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ShiftSectionTitleRow(
            icon: Icons.restaurant_menu,
            title: 'Priprema po narudžbi',
            color: Colors.orange[700]!,
          ),
          const SizedBox(height: 12),
          for (int i = 0; i < _menuItems.length; i++) ...[
            if (i > 0)
              Divider(
                  height: 1,
                  color: Theme.of(context).dividerColor.withValues(alpha: 0.2)),
            Builder(builder: (context) {
              final item = _menuItems[i];
              final itemId = item['id'] as String;
              final itemName = item['name'] as String;
              final price = (item['price'] as num).toDouble();
              final soldCount = _menuSalesTotals[itemId] ?? 0;

              return Padding(
                padding: EdgeInsets.only(
                  top: i > 0 ? 10 : 0,
                  bottom: i < _menuItems.length - 1 ? 10 : 0,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            itemName,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${price.toStringAsFixed(2)} KM',
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (enabled) ...[
                      IntrinsicHeight(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SquareStretch(
                              child: _MenuRepeatButton(
                                icon: Icons.remove,
                                color: Colors.redAccent,
                                enabled: soldCount > 0,
                                onTap: () => _recordMenuSale(item, qty: -1),
                              ),
                            ),
                            const SizedBox(width: 8),
                            GestureDetector(
                              onTap: () => _showMenuItemQuantityInput(item),
                              child: Container(
                                constraints:
                                    const BoxConstraints(minWidth: 44),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: soldCount > 0
                                      ? Colors.orange.withValues(alpha: 0.15)
                                      : Colors.grey.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: soldCount > 0
                                        ? Colors.orange
                                        : Colors.grey.withValues(alpha: 0.4),
                                    width: 1,
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  '${soldCount.toStringAsFixed(soldCount % 1 == 0 ? 0 : 1)}',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    color: soldCount > 0
                                        ? Colors.orange[800]
                                        : Colors.grey[600],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            SquareStretch(
                              child: _MenuRepeatButton(
                                icon: Icons.add,
                                color: Colors.green,
                                onTap: () => _recordMenuSale(item),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Cost section (active shift)
  // ---------------------------------------------------------------------------
  /// [visible] is false for an employee who is not running this shift: the
  /// entered costs, their total and the add/delete actions are hidden, matching
  /// how the starting money is masked for the same user.
  Widget _buildCostSection(BuildContext context, Shift shift,
      {bool visible = true}) {
    final total = _costEntries.fold(0.0, (sum, e) => sum + e.amount);
    final hasEntries = visible && _costEntries.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: hasEntries
              ? Colors.red.withValues(alpha: 0.4)
              : Theme.of(context).dividerColor.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ShiftSectionTitleRow(
            icon: Icons.money_off_rounded,
            title: 'Troškovi smjene',
            color: Colors.red[700]!,
            trailing: hasEntries
                ? Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '- ${total.toStringAsFixed(2)} KM',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: Colors.red[700],
                      ),
                    ),
                  )
                : null,
          ),
          const SizedBox(height: 12),
          if (!visible)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Sakriveno',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[600],
                ),
              ),
            )
          else ...[
            if (_costEntriesLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              )
            else if (!hasEntries)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'Nema evidentiranih troškova',
                  style: TextStyle(fontSize: 13, color: Colors.grey[500]),
                ),
              )
            else
              for (final entry in _costEntries)
                _buildCostEntryRow(context, entry, shift),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _showAddCostDialog(context, shift),
                icon: Icon(Icons.add, size: 18, color: Colors.red[700]),
                label: Text(
                  'Dodaj trošak',
                  style: TextStyle(color: Colors.red[700]),
                ),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: Colors.red.withValues(alpha: 0.5)),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCostEntryRow(
      BuildContext context, ShiftCostEntry entry, Shift shift) {
    final isWithdrawal = entry.isWithdrawal;
    final typeColor = isWithdrawal ? Colors.orange[700]! : Colors.red[700]!;
    final typeIcon =
        isWithdrawal ? Icons.payments_outlined : Icons.no_drinks_outlined;
    final typeLabel =
        isWithdrawal ? 'Povlačenje iz kase' : 'Neplaćena konzumacija';

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: ShiftAmountEntryRow(
        leading: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: typeColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(typeIcon, size: 17, color: typeColor),
        ),
        title: typeLabel,
        subtitle: entry.description,
        amount: '${entry.amount.toStringAsFixed(2)} KM',
        amountStyle: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: typeColor,
        ),
        trailingAction: GestureDetector(
          onTap: () => _deleteCostEntry(context, entry, shift),
          child: Padding(
            padding: const EdgeInsets.all(4),
            child:
                Icon(Icons.delete_outline, size: 18, color: Colors.grey[400]),
          ),
        ),
      ),
    );
  }

  Future<void> _deleteCostEntry(
      BuildContext context, ShiftCostEntry entry, Shift shift) async {
    final cubit = context.read<ShiftCubit>();
    setState(() {
      _costEntries = _costEntries.where((e) => e.id != entry.id).toList();
    });
    try {
      await cubit.deleteCostEntry(entry.id);
    } catch (_) {
      if (mounted) {
        setState(() => _costEntries = [..._costEntries, entry]);
        await _loadCostEntries(shift.id);
      }
    }
  }

  Future<void> _showAddCostDialog(BuildContext context, Shift shift) async {
    final result = await showShiftAddCostSheet(context);
    if (result == null || !mounted) return;

    final cubit = context.read<ShiftCubit>();
    try {
      final entry = await cubit.addCostEntry(
        shiftId: shift.id,
        venueId: widget.venueId,
        type: result.type,
        amount: result.amount,
        description: result.description,
      );
      if (mounted) {
        setState(() => _costEntries = [..._costEntries, entry]);
      }
    } catch (_) {
      if (mounted) {
        await _loadCostEntries(shift.id);
      }
    }
  }

  Widget _buildWhoCanCloseSection(BuildContext context, Shift shift) {
    final currentChoice = shift.closeShiftAllowedUserName != null &&
            shift.closeShiftAllowedUserName!.isNotEmpty
        ? shift.closeShiftAllowedUserName!
        : 'Samo ja';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: Theme.of(context).dividerColor.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tko može zatvoriti smjenu?',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Colors.grey[700],
            ),
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: () => _showWhoCanClosePicker(context, shift),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Icon(Icons.person_outline, size: 20, color: Colors.grey[600]),
                  const SizedBox(width: 10),
                  Text(
                    currentChoice,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const Spacer(),
                  Icon(Icons.arrow_forward_ios,
                      size: 14, color: Colors.grey[500]),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showWhoCanClosePicker(BuildContext context, Shift shift) async {
    final cubit = context.read<ShiftCubit>();
    final members = await cubit.getVenueMembersForClosePicker(widget.venueId);
    if (!context.mounted) return;
    showAppModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (modalContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Odaberite tko može zatvoriti smjenu',
                style: Theme.of(modalContext).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.person),
              title: const Text('Samo ja (samo otvaratelj)'),
              onTap: () async {
                await context.read<ShiftCubit>().setShiftCloseAllowedUser(
                      venueId: widget.venueId,
                      shiftId: shift.id,
                      userId: null,
                      userName: null,
                    );
                if (modalContext.mounted) Navigator.pop(modalContext);
              },
            ),
            ...members.where((m) => m['user_id'] != _userId).map((m) {
              final uid = m['user_id']!;
              final name = m['display_name'] ?? 'Nepoznato';
              return ListTile(
                leading: const Icon(Icons.person_outline),
                title: Text(name),
                onTap: () async {
                  await context.read<ShiftCubit>().setShiftCloseAllowedUser(
                        venueId: widget.venueId,
                        shiftId: shift.id,
                        userId: uid,
                        userName: name,
                      );
                  if (modalContext.mounted) Navigator.pop(modalContext);
                },
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildEndingView(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(),
          SizedBox(height: 16),
          Text('Izračunavanje rezultata smjene...'),
        ],
      ),
    );
  }

  Widget _buildShiftEndedSuccessView(BuildContext context, Shift shift) {
    final helperName = (shift.closeShiftAllowedUserName ?? '').trim();
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.check_circle_rounded,
              size: 80,
              color: Colors.green[600],
            ),
            const SizedBox(height: 24),
            Text(
              'Smjena je uspješno završena.',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Colors.grey[600],
                  ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              'Obratite se Vašem nadređenom za pregled rezultata smjene.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.grey[600],
                  ),
              textAlign: TextAlign.center,
            ),
            if (helperName.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'Ispomoć: $helperName',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: Colors.grey[600],
                    ),
                textAlign: TextAlign.center,
              ),
            ],
            const SizedBox(height: 32),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: AppButton(
                label: 'Zatvori',
                icon: Icons.close,
                variant: AppButtonVariant.cancel,
                fullWidth: true,
                onPressed: () =>
                    context.read<ShiftCubit>().resetToNoActive(widget.venueId),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showStartShiftDialog(BuildContext context) {
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final cubit = context.read<ShiftCubit>();

    showAppModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      isScrollControlled: true,
      builder: (modalContext) => AppModalScrollBody(
        child: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ShiftModalTitleRow(
                icon: Icons.play_arrow_rounded,
                iconColor: Colors.green[700]!,
                title: 'Započni novu smjenu',
                onClose: () => Navigator.pop(modalContext),
              ),
              const SizedBox(height: 24),
              AppTextField(
                controller: controller,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Početni novac (KM)',
                  hintText: 'Unesite gotovinu u blagajni',
                  prefixIcon: Icon(Icons.account_balance_wallet_outlined),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Unesite početni novac';
                  }
                  final amount = tryParseDecimalInput(value);
                  if (amount == null || amount < 0) {
                    return 'Unesite ispravan iznos';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 24),
              ShiftModalButtonRow(
                secondaryLabel: 'Odustani',
                primaryLabel: 'Započni smjenu',
                secondary: AppButton(
                  label: 'Odustani',
                  variant: AppButtonVariant.cancel,
                  fullWidth: true,
                  onPressed: () => Navigator.pop(modalContext),
                ),
                primary: AppButton(
                  label: 'Započni smjenu',
                  variant: AppButtonVariant.success,
                  onPressed: () {
                    if (formKey.currentState!.validate()) {
                      final amount = parseDecimalInput(controller.text);
                      Navigator.pop(modalContext);
                      cubit.startShift(
                        venueId: widget.venueId,
                        startingMoney: amount,
                        userId: _userId,
                        userName: widget.userName ?? 'Nepoznato',
                      );
                    }
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showEditStartingMoneyBottomSheet(
      BuildContext sheetContext, Shift shift) {
    final controller =
        TextEditingController(text: shift.startingMoney.toStringAsFixed(2));
    final formKey = GlobalKey<FormState>();
    final cubit = sheetContext.read<ShiftCubit>();

    showAppModalBottomSheet(
      context: sheetContext,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      isScrollControlled: true,
      builder: (modalContext) => AppModalScrollBody(
        child: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ShiftModalTitleRow(
                icon: Icons.edit_outlined,
                iconColor: Colors.green[700]!,
                title: 'Promijeni početni novac',
                onClose: () => Navigator.pop(modalContext),
              ),
              const SizedBox(height: 24),
              AppTextField(
                controller: controller,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Početni novac (KM)',
                  hintText: 'Unesite gotovinu u blagajni na početku',
                  prefixIcon: Icon(Icons.account_balance_wallet_outlined),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Unesite početni novac';
                  }
                  final amount = tryParseDecimalInput(value);
                  if (amount == null || amount < 0) {
                    return 'Unesite ispravan iznos';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 24),
              ShiftModalButtonRow(
                secondaryLabel: 'Odustani',
                primaryLabel: 'Spremi',
                secondary: AppButton(
                  label: 'Odustani',
                  variant: AppButtonVariant.cancel,
                  fullWidth: true,
                  onPressed: () => Navigator.pop(modalContext),
                ),
                primary: AppButton(
                  label: 'Spremi',
                  variant: AppButtonVariant.success,
                  fullWidth: true,
                  onPressed: () async {
                    if (formKey.currentState!.validate()) {
                      final amount = parseDecimalInput(controller.text);
                      Navigator.pop(modalContext);
                      await cubit.updateStartingMoney(
                        venueId: widget.venueId,
                        shiftId: shift.id,
                        startingMoney: amount,
                        userName: widget.userName ?? 'Nepoznato',
                      );
                      if (!mounted) return;
                      if (cubit.state is ShiftActive) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Početni novac je ažuriran.'),
                          ),
                        );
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
  }

  void _showEndShiftDialog(BuildContext context, Shift shift) {
    final totalMoneyController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final cubit = context.read<ShiftCubit>();
    final costTotal = _costEntries.fold(0.0, (sum, e) => sum + e.amount);
    final costCount = _costEntries.length;

    showAppModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      isScrollControlled: true,
      builder: (modalContext) => AppModalScrollBody(
        child: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ShiftModalTitleRow(
                icon: Icons.stop_rounded,
                iconColor: Colors.red[700]!,
                title: 'Završi smjenu',
                onClose: () => Navigator.pop(modalContext),
              ),
              const SizedBox(height: 8),
              Text(
                'Početni novac: ${shift.startingMoney.toStringAsFixed(2)} KM',
                style: TextStyle(color: Colors.grey[600], fontSize: 14),
              ),
              const SizedBox(height: 20),
              AppTextField(
                controller: totalMoneyController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Ukupna gotovina u blagajni (KM)',
                  hintText: 'Prebrojite sav novac i unesite iznos',
                  prefixIcon: Icon(Icons.account_balance_wallet),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Unesite ukupnu gotovinu';
                  }
                  final amount = tryParseDecimalInput(value);
                  if (amount == null || amount < 0) {
                    return 'Unesite ispravan iznos';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: costTotal > 0
                      ? Colors.red.withValues(alpha: 0.07)
                      : Colors.grey.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: costTotal > 0
                        ? Colors.red.withValues(alpha: 0.3)
                        : Colors.grey.withValues(alpha: 0.3),
                  ),
                ),
                child: ShiftAmountEntryRow(
                  leading: Icon(
                    Icons.money_off_rounded,
                    size: 20,
                    color: costTotal > 0 ? Colors.red[700] : Colors.grey[500],
                  ),
                  leadingWidth: 20,
                  gap: 10,
                  title: 'Evidentirani troškovi',
                  subtitle: costCount == 0
                      ? 'Nema evidentiranih stavki'
                      : '$costCount ${costCount == 1 ? 'stavka' : costCount < 5 ? 'stavke' : 'stavki'} uneseno tokom smjene',
                  amount: '- ${costTotal.toStringAsFixed(2)} KM',
                  amountStyle: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: costTotal > 0 ? Colors.red[700] : Colors.grey[500],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              ShiftModalButtonRow(
                secondaryLabel: 'Odustani',
                primaryLabel: 'Završi smjenu',
                secondary: AppButton(
                  label: 'Odustani',
                  variant: AppButtonVariant.cancel,
                  fullWidth: true,
                  onPressed: () => Navigator.pop(modalContext),
                ),
                primary: AppButton(
                  label: 'Završi smjenu',
                  variant: AppButtonVariant.destructive,
                  fullWidth: true,
                  onPressed: () {
                    if (formKey.currentState!.validate()) {
                      final totalMoney =
                          parseDecimalInput(totalMoneyController.text);
                      Navigator.pop(modalContext);
                      cubit.endShift(
                        shiftId: shift.id,
                        venueId: widget.venueId,
                        totalMoney: totalMoney,
                      );
                    }
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MenuRepeatButton extends StatefulWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final bool enabled;

  const _MenuRepeatButton({
    required this.icon,
    required this.color,
    required this.onTap,
    this.enabled = true,
  });

  @override
  State<_MenuRepeatButton> createState() => _MenuRepeatButtonState();
}

class _MenuRepeatButtonState extends State<_MenuRepeatButton> {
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
              color: effectiveColor.withValues(alpha: 0.18),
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
