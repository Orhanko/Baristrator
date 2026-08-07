import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../bloc/auth/auth_cubit.dart';
import '../services/account_service.dart';
import '../utils/user_facing_error.dart';
import '../widgets/app_button.dart';
import '../widgets/app_modal_bottom_sheet.dart';
import '../widgets/app_text_field.dart';
import '../widgets/delete_account_sheet.dart';

class _PersonalInfoSectionTitle extends StatelessWidget {
  const _PersonalInfoSectionTitle({
    required this.icon,
    required this.iconColor,
    required this.backgroundColor,
    required this.borderColor,
    required this.title,
  });

  final IconData icon;
  final Color iconColor;
  final Color backgroundColor;
  final Color borderColor;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: borderColor,
              width: 1,
            ),
          ),
          child: Icon(
            icon,
            color: iconColor,
            size: 20,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
        ),
      ],
    );
  }
}

class PersonalInfoScreen extends StatefulWidget {
  const PersonalInfoScreen({super.key});

  @override
  State<PersonalInfoScreen> createState() => _PersonalInfoScreenState();
}

class _PersonalInfoScreenState extends State<PersonalInfoScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _isLoading = false;
  bool _obscureCurrentPassword = true;
  bool _obscureNewPassword = true;
  bool _obscureConfirmPassword = true;

  @override
  void initState() {
    super.initState();
    _loadUserInfo();
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _loadUserInfo() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user != null) {
      setState(() {
        _usernameController.text =
            user.userMetadata?['full_name'] as String? ?? '';
      });
    }
  }

  Future<void> _updateUsername() async {
    if (_usernameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Korisničko ime ne smije biti prazno'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final supabase = Supabase.instance.client;
      await supabase.auth.updateUser(
        UserAttributes(
          data: {
            'full_name': _usernameController.text.trim(),
          },
        ),
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Korisničko ime je uspješno ažurirano'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(userFacingError(
              e,
              fallback: 'Korisničko ime nije promijenjeno. Pokušajte ponovo.',
            )),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _openDeleteAccount() async {
    final service = AccountService();

    setState(() => _isLoading = true);
    final AccountDeletionPreview preview;
    try {
      preview = await service.deletionPreview();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(userFacingError(e)),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    if (!mounted) return;
    setState(() => _isLoading = false);

    final deleted = await showAppModalBottomSheet<bool>(
      context: context,
      // This screen sits on a nested navigator, so without the root navigator
      // the sheet is confined to the tab area and stops short of the bottom
      // navigation bar. Every other sheet in the app passes this.
      useRootNavigator: true,
      isDismissible: false,
      enableDrag: false,
      builder: (_) => DeleteAccountSheet(preview: preview, service: service),
    );

    if (deleted != true || !mounted) return;

    // Acknowledge the deletion BEFORE tearing anything down. The teardown below
    // destroys this route's ScaffoldMessenger and Navigator, so a snackbar --
    // or a dialog shown afterwards -- would have no surface left to live on.
    // Awaiting here means the user has dismissed the confirmation by the time
    // the app drops them on the login screen.
    await showAccountDeletedDialog(context);
    if (!mounted) return;

    // AuthWrapper swaps only the home widget, so this pushed route would
    // otherwise stay on screen after the account is gone.
    Navigator.of(context).popUntil((route) => route.isFirst);
    await context.read<AuthCubit>().completeSelfDeletion();
  }

  Future<void> _updatePassword() async {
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

    setState(() => _isLoading = true);

    try {
      final supabase = Supabase.instance.client;

      final email = supabase.auth.currentUser?.email;
      if (email == null) {
        throw Exception('Sesija je istekla. Prijavite se ponovo.');
      }

      // Supabase lets any open session set a new password without proving the
      // old one, so verify it here — otherwise "Trenutna lozinka" is a box that
      // accepts anything. A wrong password leaves the current session intact.
      try {
        await supabase.auth.signInWithPassword(
          email: email,
          password: _currentPasswordController.text,
        );
      } on AuthException catch (e) {
        if (!e.message.toLowerCase().contains('invalid login credentials')) {
          rethrow;
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Trenutna lozinka nije tačna'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      await supabase.auth.updateUser(
        UserAttributes(
          password: _newPasswordController.text,
        ),
      );

      if (mounted) {
        _currentPasswordController.clear();
        _newPasswordController.clear();
        _confirmPasswordController.clear();

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Lozinka je uspješno ažurirana'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(userFacingError(
              e,
              fallback: 'Lozinka nije promijenjena. Pokušajte ponovo.',
            )),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      // Two network round-trips now, so the screen may be gone by this point.
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Lični podaci'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: theme.dividerColor.withOpacity(0.3),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _PersonalInfoSectionTitle(
                    icon: Icons.person_outline,
                    iconColor: Colors.blue,
                    backgroundColor: Colors.blue.withValues(alpha: 0.2),
                    borderColor: Colors.blue,
                    title: 'Ažuriraj korisničko ime',
                  ),
                  const SizedBox(height: 20),
                  AppTextField(
                    controller: _usernameController,
                    decoration: const InputDecoration(
                      labelText: 'Korisničko ime',
                      prefixIcon: Icon(Icons.person),
                    ),
                  ),
                  const SizedBox(height: 16),
                  AppButton(
                    label: 'Ažuriraj korisničko ime',
                    variant: AppButtonVariant.updateUsername,
                    onPressed: _updateUsername,
                    isLoading: _isLoading,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Container(
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: theme.dividerColor.withOpacity(0.3),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              padding: const EdgeInsets.all(20),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _PersonalInfoSectionTitle(
                      icon: Icons.lock_outline,
                      iconColor: Colors.orange,
                      backgroundColor: Colors.orange.withValues(alpha: 0.2),
                      borderColor: Colors.orange,
                      title: 'Promijeni lozinku',
                    ),
                    const SizedBox(height: 20),
                    AppTextField(
                      controller: _currentPasswordController,
                      decoration: InputDecoration(
                        labelText: 'Trenutna lozinka',
                        prefixIcon: const Icon(Icons.lock),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscureCurrentPassword
                                ? Icons.visibility_off
                                : Icons.visibility,
                          ),
                          onPressed: () {
                            setState(() {
                              _obscureCurrentPassword =
                                  !_obscureCurrentPassword;
                            });
                          },
                        ),
                      ),
                      obscureText: _obscureCurrentPassword,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Unesite trenutnu lozinku';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    AppTextField(
                      controller: _newPasswordController,
                      decoration: InputDecoration(
                        labelText: 'Nova lozinka',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscureNewPassword
                                ? Icons.visibility_off
                                : Icons.visibility,
                          ),
                          onPressed: () {
                            setState(() {
                              _obscureNewPassword = !_obscureNewPassword;
                            });
                          },
                        ),
                      ),
                      obscureText: _obscureNewPassword,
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
                      decoration: InputDecoration(
                        labelText: 'Potvrdi novu lozinku',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscureConfirmPassword
                                ? Icons.visibility_off
                                : Icons.visibility,
                          ),
                          onPressed: () {
                            setState(() {
                              _obscureConfirmPassword =
                                  !_obscureConfirmPassword;
                            });
                          },
                        ),
                      ),
                      obscureText: _obscureConfirmPassword,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Potvrdite novu lozinku';
                        }
                        if (value != _newPasswordController.text) {
                          return 'Lozinke se ne podudaraju';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    AppButton(
                      label: 'Promijeni lozinku',
                      variant: AppButtonVariant.updatePassword,
                      onPressed: _updatePassword,
                      isLoading: _isLoading,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: Theme.of(context).colorScheme.error.withOpacity(0.4),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _PersonalInfoSectionTitle(
                    icon: Icons.delete_forever_outlined,
                    iconColor: Theme.of(context).colorScheme.error,
                    backgroundColor:
                        Theme.of(context).colorScheme.error.withOpacity(0.1),
                    borderColor:
                        Theme.of(context).colorScheme.error.withOpacity(0.3),
                    title: 'Brisanje naloga',
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Trajno brisanje vašeg naloga. '
                    'Ova radnja se ne može poništiti.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 16),
                  AppButton(
                    label: 'Obriši nalog',
                    variant: AppButtonVariant.destructive,
                    onPressed: _isLoading ? null : _openDeleteAccount,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
