import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/inventory/inventory_cubit.dart';
import '../bloc/shift/shift_cubit.dart';
import '../bloc/stock_warning/stock_warning_cubit.dart';

/// Refreshes venue-scoped data and Supabase Realtime when the app returns to foreground.
///
/// Must sit **below** [MultiBlocProvider] that supplies [ShiftCubit], [InventoryCubit],
/// and optionally [StockWarningCubit].
class VenueSessionResumeListener extends StatefulWidget {
  const VenueSessionResumeListener({
    super.key,
    required this.venueId,
    required this.child,
    this.includeStockWarnings = false,
  });

  final String venueId;
  final Widget child;
  final bool includeStockWarnings;

  @override
  State<VenueSessionResumeListener> createState() =>
      _VenueSessionResumeListenerState();
}

class _VenueSessionResumeListenerState extends State<VenueSessionResumeListener>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    _handleResumed();
  }

  Future<void> _handleResumed() async {
    if (!mounted) return;
    final venueId = widget.venueId;
    final shift = context.read<ShiftCubit>();
    final inventory = context.read<InventoryCubit>();
    await Future.wait([
      shift.onAppResumed(venueId),
      inventory.onAppResumed(venueId),
    ]);
    if (!mounted) return;
    if (widget.includeStockWarnings) {
      await context.read<StockWarningCubit>().loadThresholds(venueId);
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
