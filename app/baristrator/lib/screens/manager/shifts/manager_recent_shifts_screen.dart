import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../bloc/shift/shift_cubit.dart';
import '../../../models/shift.dart';
import '../../../widgets/branded_app_bar_title.dart';
import '../../../widgets/shift_history.dart';

class ManagerRecentShiftsScreen extends StatefulWidget {
  final String venueId;
  final String? userName;

  const ManagerRecentShiftsScreen({
    super.key,
    required this.venueId,
    this.userName,
  });

  @override
  State<ManagerRecentShiftsScreen> createState() =>
      _ManagerRecentShiftsScreenState();
}

class _ManagerRecentShiftsScreenState extends State<ManagerRecentShiftsScreen> {
  List<Shift>? _shifts;
  bool _loading = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _loadShifts();
  }

  Future<void> _loadShifts() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list =
          await context.read<ShiftCubit>().getShiftHistory(widget.venueId);
      if (mounted) {
        setState(() {
          _shifts = list;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e;
          _loading = false;
        });
      }
    }
  }

  void _onShiftDeleted(String shiftId) {
    setState(() {
      _shifts?.removeWhere((s) => s.id == shiftId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const BrandedAppBarTitle('Nedavne smjene'),
        centerTitle: true,
        elevation: 0,
        foregroundColor: Colors.white,
        backgroundColor: Colors.transparent,
        flexibleSpace: Stack(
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
          ],
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _loadShifts,
        color: Colors.white,
        backgroundColor: Colors.brown[500],
        strokeWidth: 3.0,
        displacement: 90.0,
        child: _buildBody(context),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_loading && _shifts == null) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [
          SizedBox(height: 200),
          Center(child: CircularProgressIndicator()),
        ],
      );
    }

    if (_error != null && _shifts == null) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          _buildError(context, _error),
        ],
      );
    }

    final history = _shifts ?? const <Shift>[];
    if (history.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          _buildEmpty(context),
        ],
      );
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        ...history.map(
          (shift) => DismissibleShiftHistoryCard(
            key: ValueKey(shift.id),
            shift: shift,
            venueId: widget.venueId,
            userName: widget.userName,
            onDeleted: () => _onShiftDeleted(shift.id),
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _buildEmpty(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 30),
      child: Column(
        children: [
          Icon(
            Icons.receipt_long,
            size: 80,
            color: Colors.grey.withValues(alpha: 0.7),
          ),
          const SizedBox(height: 16),
          Text(
            'Nema nedavnih smjena',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: Colors.grey.withValues(alpha: 0.7),
                ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            'Završene smjene će se pojaviti ovdje.',
            style: Theme.of(context)
                .textTheme
                .bodyLarge
                ?.copyWith(color: Colors.grey.withValues(alpha: 0.7)),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildError(BuildContext context, Object? error) {
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        children: [
          Icon(Icons.error_outline, size: 64, color: Colors.red[300]),
          const SizedBox(height: 16),
          Text(
            'Nešto nije u redu',
            style: Theme.of(context).textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            error.toString().replaceAll('Exception: ', ''),
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(color: Colors.grey[600]),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _loadShifts,
            child: const Text('Pokušaj ponovo'),
          ),
        ],
      ),
    );
  }
}
