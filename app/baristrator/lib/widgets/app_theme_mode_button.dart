import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../bloc/theme/theme_cubit.dart';

/// App bar control: cycles system → light → dark; icon reflects the active mode.
class AppThemeModeButton extends StatelessWidget {
  const AppThemeModeButton({super.key});

  static IconData _icon(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.system:
        return Icons.brightness_auto_outlined;
      case ThemeMode.light:
        return Icons.light_mode_outlined;
      case ThemeMode.dark:
        return Icons.dark_mode_outlined;
    }
  }

  static String _tooltip(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.system:
        return 'Tema: prati sistem (dodirnite za promjenu)';
      case ThemeMode.light:
        return 'Tema: svijetla (dodirnite za promjenu)';
      case ThemeMode.dark:
        return 'Tema: tamna (dodirnite za promjenu)';
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ThemeModeCubit, ThemeMode>(
      buildWhen: (a, b) => a != b,
      builder: (context, mode) {
        return Padding(
          padding: const EdgeInsets.only(right: 8),
          child: IconButton(
            tooltip: _tooltip(mode),
            icon: Icon(_icon(mode)),
            onPressed: () {
              final next = switch (mode) {
                ThemeMode.system => ThemeMode.light,
                ThemeMode.light => ThemeMode.dark,
                ThemeMode.dark => ThemeMode.system,
              };
              context.read<ThemeModeCubit>().setThemeMode(next);
            },
          ),
        );
      },
    );
  }
}
