import 'package:baristrator/widgets/app_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../bloc/auth/auth_cubit.dart';
import '../../bloc/auth/auth_state.dart' as auth;
import '../../bloc/inventory/inventory_cubit.dart';
import '../../bloc/logs/logs_cubit.dart';
import '../../bloc/shift/shift_cubit.dart';
import '../../bloc/shift/shift_state.dart';
import '../../bloc/stock_warning/stock_warning_cubit.dart';
import '../../widgets/venue_session_resume_listener.dart';
import '../../widgets/modal_sheet_surface.dart';
import 'tabs/home_tab.dart';
import 'tabs/total_stock_overview_tab.dart';
import 'tabs/shifts_tab.dart';
import 'tabs/logs_tab.dart';
import 'tabs/settings_tab.dart';

class ManagerDashboard extends StatefulWidget {
  final String venueId;
  final String venueName;
  final String? userName;

  const ManagerDashboard({
    super.key,
    required this.venueId,
    required this.venueName,
    this.userName,
  });

  @override
  State<ManagerDashboard> createState() => _ManagerDashboardState();
}

class _ManagerDashboardState extends State<ManagerDashboard> {
  int _currentIndex = 0;

  Widget _buildShiftIcon(bool hasActiveShift) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        const Icon(Icons.access_time),
        if (hasActiveShift)
          Positioned(
            right: -2,
            top: -2,
            child: Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: Colors.greenAccent[400],
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withAlpha(80),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (context) => InventoryCubit()..initialize(widget.venueId),
        ),
        BlocProvider(
          create: (context) => LogsCubit(),
        ),
        BlocProvider(
          create: (context) => ShiftCubit()..initialize(widget.venueId),
        ),
        BlocProvider(
          create: (context) =>
              StockWarningCubit()..loadThresholds(widget.venueId),
        ),
      ],
      child: Builder(
        builder: (context) {
          return VenueSessionResumeListener(
            venueId: widget.venueId,
            includeStockWarnings: true,
            child: BlocListener<AuthCubit, auth.AuthState>(
              listenWhen: (previous, current) =>
                  (current is auth.AuthError &&
                      current.message ==
                          'Pristup nije dozvoljen, obratite se administratoru sistema') ||
                  current is auth.AuthAccountDeleted,
              listener: (context, state) async {
                if (!context.mounted) return;
                final String dialogContent = state is auth.AuthAccountDeleted
                    ? state.message
                    : 'Ovaj ugostiteljski objekat je onemogućen od strane administratora sistema. '
                        'Odjavljeni ste iz aplikacije.';
                final isAccountDeleted = state is auth.AuthAccountDeleted;
                await showDialog<void>(
                  context: context,
                  barrierDismissible: false,
                  builder: (context) {
                    return AlertDialog(
                      title: Text(isAccountDeleted
                          ? 'Račun obrisan'
                          : 'Pristup onemogućen'),
                      content: Text(dialogContent),
                      actions: [
                        AppButton(
                          label: 'U redu',
                          variant: AppButtonVariant.cancel,
                          onPressed: () {
                            Navigator.of(context).pop();
                          },
                        ),
                      ],
                    );
                  },
                );
                if (!context.mounted) return;
                context.read<AuthCubit>().logout();
              },
              child: Scaffold(
                body: IndexedStack(
                  index: _currentIndex,
                  children: [
                    ModalSheetSurface.theme(
                      context: context,
                      child: HomeTab(
                        venueId: widget.venueId,
                        venueName: widget.venueName,
                        userName: widget.userName,
                      ),
                    ),
                    ModalSheetSurface.theme(
                      context: context,
                      child: TotalStockOverviewTab(
                        venueId: widget.venueId,
                        venueName: widget.venueName,
                        userName: widget.userName,
                      ),
                    ),
                    ModalSheetSurface.theme(
                      context: context,
                      child: ShiftsTab(
                        venueId: widget.venueId,
                        userName: widget.userName,
                      ),
                    ),
                    ModalSheetSurface.theme(
                      context: context,
                      child: LogsTab(venueId: widget.venueId),
                    ),
                    SettingsTab(venueId: widget.venueId),
                  ],
                ),
                bottomNavigationBar: BlocBuilder<ShiftCubit, ShiftState>(
                  builder: (context, shiftState) {
                    final hasActiveShift = shiftState is ShiftActive;
                    return Container(
                      decoration: BoxDecoration(
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withAlpha(30),
                            blurRadius: 10,
                            offset: const Offset(0, -2),
                          ),
                        ],
                      ),
                      child: BottomNavigationBar(
                        currentIndex: _currentIndex,
                        onTap: (index) {
                          setState(() {
                            _currentIndex = index;
                          });
                        },
                        type: BottomNavigationBarType.fixed,
                        items: [
                          const BottomNavigationBarItem(
                            icon: Icon(Icons.home),
                            label: 'Početna',
                          ),
                          const BottomNavigationBarItem(
                            icon: Icon(Icons.inventory_2_outlined),
                            label: 'Total',
                          ),
                          BottomNavigationBarItem(
                            icon: _buildShiftIcon(hasActiveShift),
                            label: 'Smjene',
                          ),
                          const BottomNavigationBarItem(
                            icon: Icon(Icons.list),
                            label: 'Zapisnici',
                          ),
                          const BottomNavigationBarItem(
                            icon: Icon(Icons.settings),
                            label: 'Postavke',
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
