import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/auth/auth_cubit.dart';
import '../widgets/app_button.dart';

/// Shown for [AuthConnectionError]. The session is intact, so the main action
/// is a retry. Sign-out is the escape hatch — without it, a user whose retry
/// can never succeed would be stuck here with nowhere to go.
class ConnectionErrorScreen extends StatelessWidget {
  const ConnectionErrorScreen({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.wifi_off, size: 64, color: theme.colorScheme.primary),
                const SizedBox(height: 24),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge,
                ),
                const SizedBox(height: 32),
                AppButton(
                  label: 'Pokušajte ponovo',
                  variant: AppButtonVariant.primary,
                  onPressed: () => context.read<AuthCubit>().retryRoleCheck(),
                ),
                const SizedBox(height: 12),
                AppButton(
                  label: 'Odjavi se',
                  variant: AppButtonVariant.destructive,
                  onPressed: () => context.read<AuthCubit>().logout(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
