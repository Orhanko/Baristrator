import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/auth/auth_cubit.dart';
import '../bloc/auth/auth_state.dart';
import 'app_modal_bottom_sheet.dart';
import 'app_button.dart';

class ProfileAvatarButton extends StatelessWidget {
  final String? userName;
  final EdgeInsetsGeometry padding;
  final double size;
  final double borderWidth;
  final double fontSize;

  const ProfileAvatarButton({
    super.key,
    this.userName,
    this.padding = const EdgeInsets.only(left: 12),
    this.size = 32,
    this.borderWidth = 1.5,
    this.fontSize = 12,
  });

  String _userInitials(AuthState authState) {
    String? name = userName;
    if (name == null && authState is AuthAuthenticated) {
      name = authState.userName ?? authState.user.email ?? '';
    }
    name = name?.trim();
    if (name == null || name.isEmpty) return '?';
    final parts =
        name.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.characters.first.toUpperCase();
    final first = parts.first.characters.first.toUpperCase();
    final last = parts.last.characters.first.toUpperCase();
    return '$first$last';
  }

  void _showProfileModal(BuildContext context, AuthAuthenticated authState) {
    final name =
        (userName ?? authState.userName ?? authState.user.email ?? '').trim();
    final email = authState.user.email ?? '';
    final isEmployee = authState.isEmployee;
    final roleLabel = isEmployee ? 'Konobar' : 'Menadžer';

    showAppModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 24,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.grey.withValues(alpha: 0.25),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      _userInitials(authState),
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name.isEmpty ? 'Korisnik' : name,
                          style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                        const SizedBox(height: 4),
                        if (email.isNotEmpty)
                          Text(
                            email,
                            style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                                  color: Theme.of(ctx)
                                      .textTheme
                                      .bodySmall
                                      ?.color
                                      ?.withOpacity(0.7),
                                ),
                          ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.grey.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isEmployee
                                    ? Icons.local_cafe_outlined
                                    : Icons.manage_accounts_outlined,
                                size: 16,
                                color: Colors.grey,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                roleLabel,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.grey,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              AppButton(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  context.read<AuthCubit>().logout();
                },
                icon: Icons.logout,
                label: 'Odjava',
                variant: AppButtonVariant.destructive,
                fullWidth: true,
              ),
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthCubit, AuthState>(
      builder: (context, authState) {
        return Padding(
          padding: padding,
          child: InkWell(
            onTap: () {
              if (authState is AuthAuthenticated) {
                _showProfileModal(context, authState);
              } else {
                context.read<AuthCubit>().logout();
              }
            },
            customBorder: const CircleBorder(),
            child: ClipOval(
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.2),
                  border: Border.all(
                    color: Colors.white,
                    width: borderWidth,
                  ),
                ),
                alignment: Alignment.center,
                child: Transform.scale(
                  scale: 1.08,
                  alignment: Alignment.center,
                  child: Text(
                    _userInitials(authState),
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      fontSize: fontSize,
                      height: 1.0,
                      letterSpacing: -0.6,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
