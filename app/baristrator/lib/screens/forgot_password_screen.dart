import 'package:baristrator/widgets/app_button.dart';
import 'package:baristrator/widgets/app_text_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../bloc/auth/auth_cubit.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _sending = true);
    final err = await context.read<AuthCubit>().sendPasswordResetEmail(
          _emailController.text.trim(),
        );
    if (!mounted) return;
    setState(() => _sending = false);
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err), backgroundColor: Colors.red),
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Ako račun postoji, poslali smo upute za reset lozinke. Provjerite email.',
        ),
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Zaboravljena lozinka'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Unesite email adresu računa. Poslat ćemo vam poveznicu za postavljanje nove lozinke.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.textTheme.bodySmall?.color,
                  ),
                ),
                const SizedBox(height: 24),
                AppTextField(
                  controller: _emailController,
                  decoration: const InputDecoration(
                    labelText: 'Email adresa',
                    prefixIcon: Icon(Icons.email),
                  ),
                  keyboardType: TextInputType.emailAddress,
                  enabled: !_sending,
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
                const SizedBox(height: 32),
                AppButton(
                  label: 'Pošalji poveznicu',
                  variant: AppButtonVariant.primary,
                  onPressed: _sending ? null : _submit,
                  isLoading: _sending,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
