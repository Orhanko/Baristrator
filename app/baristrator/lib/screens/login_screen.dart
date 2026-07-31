import 'package:baristrator/widgets/app_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../bloc/auth/auth_cubit.dart';
import '../bloc/auth/auth_state.dart' as auth;
import '../widgets/app_text_field.dart';
import 'forgot_password_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _authErrorSnackBarScheduled = false;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _handleLogin() {
    print('Login button pressed'); // Debug
    if (_formKey.currentState!.validate()) {
      print('Form validated, attempting login...'); // Debug
      print('Email: ${_emailController.text.trim()}'); // Debug
      context.read<AuthCubit>().login(
            _emailController.text.trim(),
            _passwordController.text,
          );
    } else {
      print('Form validation failed'); // Debug
    }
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
              listener: (context, state) {
                // AuthError is shown in builder so it works when error was emitted
                // before this screen was mounted (e.g. venue disabled after login attempt).
              },
              builder: (context, state) {
                // Show AuthError (e.g. venue disabled, wrong password) when we have
                // that state. Handle in builder so it works when error was emitted
                // before this screen mounted or while already on screen. Show once.
                if (state is auth.AuthError && !_authErrorSnackBarScheduled) {
                  _authErrorSnackBarScheduled = true;
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(state.message),
                        backgroundColor: Colors.red,
                      ),
                    );
                    context.read<AuthCubit>().clearError();
                  });
                } else if (state is! auth.AuthError) {
                  _authErrorSnackBarScheduled = false;
                }
                final isLoading = state is auth.AuthLoading;

                return Form(
                  key: _formKey,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Image.asset(
                        Theme.brightnessOf(context) == Brightness.dark ? 'assets/dark-shadow-logo.png' : 'assets/light-shadow-logo.png',
                        height: 180,
                        fit: BoxFit.contain,
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'Baristrator',
                        style:
                            Theme.of(context).textTheme.headlineLarge?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 48),
                      AppTextField(
                        controller: _emailController,
                        decoration: const InputDecoration(
                          labelText: 'Email adresa',
                          prefixIcon: Icon(Icons.email),
                        ),
                        keyboardType: TextInputType.emailAddress,
                        enabled: !isLoading,
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Unesite vašu email adresu';
                          }
                          if (!value.contains('@')) {
                            return 'Unesite ispravnu email adresu';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      AppTextField(
                        controller: _passwordController,
                        decoration: InputDecoration(
                          labelText: 'Lozinka',
                          prefixIcon: const Icon(Icons.lock),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                            ),
                            onPressed: () {
                              setState(() {
                                _obscurePassword = !_obscurePassword;
                              });
                            },
                          ),
                        ),
                        obscureText: _obscurePassword,
                        enabled: !isLoading,
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Unesite vašu lozinku';
                          }
                          return null;
                        },
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: isLoading
                              ? null
                              : () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) =>
                                          const ForgotPasswordScreen(),
                                    ),
                                  );
                                },
                          child: const Text('Zaboravili ste lozinku?'),
                        ),
                      ),
                      const SizedBox(height: 48),
                      AppButton(
                        label: 'Prijava',
                        variant: AppButtonVariant.primary,
                        onPressed: isLoading ? null : _handleLogin,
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
