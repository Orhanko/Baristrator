import 'package:baristrator/widgets/app_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../bloc/auth/auth_cubit.dart';
import '../bloc/auth/auth_state.dart' as auth;
import '../widgets/app_text_field.dart';
import '../widgets/legal_links.dart';

class ForceChangePasswordScreen extends StatefulWidget {
  final auth.AuthMustChangePassword state;

  const ForceChangePasswordScreen({super.key, required this.state});

  @override
  State<ForceChangePasswordScreen> createState() =>
      _ForceChangePasswordScreenState();
}

class _ForceChangePasswordScreenState extends State<ForceChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  /// Every account is created for the user by an admin or their manager, so
  /// this forced first login is the only moment the app can ask them to accept
  /// the terms. Nobody reaches the app without passing through here.
  bool _acceptedTerms = false;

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

    context.read<AuthCubit>().completePasswordChange(_newPasswordController.text);
  }

  /// Show error SnackBar after the current frame so context is valid.
  void _showErrorSnackBar(BuildContext context, String message) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message),
            backgroundColor: Colors.red.withValues(alpha: 0.2),
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = widget.state;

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
                if (blocState is auth.AuthMustChangePassword &&
                    blocState.errorMessage != null &&
                    blocState.errorMessage!.isNotEmpty) {
                  _showErrorSnackBar(context, blocState.errorMessage!);
                }
              },
              builder: (context, blocState) {
                final isLoading = blocState is auth.AuthLoading;
                final errorMessage = blocState is auth.AuthMustChangePassword
                    ? blocState.errorMessage
                    : null;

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
                        'Promjena lozinke',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 64),
                      if (state.userName != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Pozdrav, ${state.userName}!',
                          style: theme.textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                      const SizedBox(height: 12),
                      Text(
                        'Ovo je vaša prva prijava. Molimo postavite novu lozinku koju ćete koristiti za daljnje prijave.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.textTheme.bodySmall?.color,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      if (errorMessage != null && errorMessage.isNotEmpty && errorMessage == "New password should be different from the old password.") ...[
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
                              Icon(Icons.error_outline, color: Colors.red, size: 24),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  "Lozinka ne može biti ista kao prethodna. Molimo unesite novu lozinku.",
                                  style: TextStyle(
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
                      const SizedBox(height: 24),
                      LegalAcknowledgement(
                        value: _acceptedTerms,
                        onChanged: isLoading
                            ? (_) {}
                            : (accepted) =>
                                setState(() => _acceptedTerms = accepted),
                      ),
                      const SizedBox(height: 24),
                      AppButton(
                        label: 'Spremi lozinku',
                        variant: AppButtonVariant.primary,
                        onPressed: isLoading || !_acceptedTerms
                            ? null
                            : _handleSubmit,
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
