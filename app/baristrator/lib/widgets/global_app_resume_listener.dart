import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/auth/auth_cubit.dart';
import '../bloc/auth/auth_state.dart';
import '../bloc/venue/venue_cubit.dart';

/// Recreates auth-related Supabase Realtime when the app returns to foreground,
/// and refreshes the venue list for system admins.
class GlobalAppResumeListener extends StatefulWidget {
  const GlobalAppResumeListener({super.key, required this.child});

  final Widget child;

  @override
  State<GlobalAppResumeListener> createState() =>
      _GlobalAppResumeListenerState();
}

class _GlobalAppResumeListenerState extends State<GlobalAppResumeListener>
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
    final auth = context.read<AuthCubit>();
    await auth.refreshSessionOnResume();
    if (!mounted) return;
    final s = auth.state;
    if (s is AuthAuthenticated && s.isSystemAdmin) {
      context.read<VenueCubit>().loadVenues();
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
