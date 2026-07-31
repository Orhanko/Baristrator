import 'package:baristrator/widgets/app_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../bloc/auth/auth_cubit.dart';
import '../bloc/auth/auth_state.dart' as auth;
import '../widgets/app_text_field.dart';

/// Shown when [auth.AuthPasswordRecovery] is active (deep link from reset email).
class ResetPasswordRecoveryScreen extends StatelessWidget {
  const ResetPasswordRecoveryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthCubit, auth.AuthState>(
      builder: (context, state) {
        if (state is! auth.AuthPasswordRecovery) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        return _ResetPasswordRecoveryBody(recoveryState: state);
      },
    );
  }
}

class _ResetPasswordRecoveryBody extends StatefulWidget {
  const _ResetPasswordRecoveryBody({required this.recoveryState});

  final auth.AuthPasswordRecovery recoveryState;

  @override
  State<_ResetPasswordRecoveryBody> createState() =>
      _ResetPasswordRecoveryBodyState();
}

class _ResetPasswordRecoveryBodyState extends State<_ResetPasswordRecoveryBody> {
  final _formKey = GlobalKey<FormState>();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  @override
  void dispose() {
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _handleSubmit() {
    if (!_formKey.currentState!.validate()) return;

    if (_newPasswordController.text != _confirmPasswordController.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nove lozinke se ne podudaraju'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    context
        .read<AuthCubit>()
        .completePasswordRecovery(_newPasswordController.text);
  }

  void _showErrorSnackBar(BuildContext context, String message) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message),
            backgroundColor: Colors.red,
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: BlocConsumer<AuthCubit, auth.AuthState>(
              listener: (context, blocState) {
                if (blocState is auth.AuthError) {
                  _showErrorSnackBar(context, blocState.message);
                }
                if (blocState is auth.AuthPasswordRecovery &&
                    blocState.errorMessage != null &&
                    blocState.errorMessage!.isNotEmpty) {
                  _showErrorSnackBar(context, blocState.errorMessage!);
                }
              },
              builder: (context, blocState) {
                final isLoading = blocState is auth.AuthLoading ||
                    (blocState is auth.AuthPasswordRecovery &&
                        blocState.isSubmitting);
                final errorMessage = blocState is auth.AuthPasswordRecovery
                    ? blocState.errorMessage
                    : widget.recoveryState.errorMessage;

                return Form(
                  key: _formKey,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Icon(
                        Icons.lock_reset,
                        size: 64,
                        color: theme.colorScheme.primary,
                      ),
                      Text(
                        'Nova lozinka',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Postavite novu lozinku za svoj račun.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.textTheme.bodySmall?.color,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      // Shows whatever AuthCubit reported. It used to match on
                      // the raw English Supabase message, which the cubit
                      // never emits — it maps through userFacingError first —
                      // so this banner never appeared.
                      if (errorMessage != null && errorMessage.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.red.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.red),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.error_outline,
                                  color: Colors.red, size: 24),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  errorMessage,
                                  style: const TextStyle(
                                    color: Colors.red,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 32),
                      AppTextField(
                        controller: _newPasswordController,
                        decoration: const InputDecoration(
                          labelText: 'Nova lozinka',
                          prefixIcon: Icon(Icons.lock_outline),
                        ),
                        obscureText: true,
                        enabled: !isLoading,
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Unesite novu lozinku';
                          }
                          if (value.length < 6) {
                            return 'Lozinka mora imati najmanje 6 znakova';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      AppTextField(
                        controller: _confirmPasswordController,
                        decoration: const InputDecoration(
                          labelText: 'Potvrdite novu lozinku',
                          prefixIcon: Icon(Icons.lock_outline),
                        ),
                        obscureText: true,
                        enabled: !isLoading,
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Potvrdite novu lozinku';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 32),
                      AppButton(
                        label: 'Spremi lozinku',
                        variant: AppButtonVariant.primary,
                        onPressed: isLoading ? null : _handleSubmit,
                        isLoading: isLoading,
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
