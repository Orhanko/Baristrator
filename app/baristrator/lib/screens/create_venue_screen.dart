import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../bloc/venue/venue_cubit.dart';
import '../bloc/venue/venue_state.dart';
import '../widgets/app_button.dart';
import '../widgets/app_text_field.dart';
import 'add_manager_screen.dart';

class CreateVenueScreen extends StatefulWidget {
  const CreateVenueScreen({super.key});

  @override
  State<CreateVenueScreen> createState() => _CreateVenueScreenState();
}

class _CreateVenueScreenState extends State<CreateVenueScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _addressController = TextEditingController();
  final _cityController = TextEditingController();
  final _countryController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _addressController.dispose();
    _cityController.dispose();
    _countryController.dispose();
    super.dispose();
  }

  void _handleCreateVenue() {
    if (_formKey.currentState!.validate()) {
      context.read<VenueCubit>().createVenue(
            name: _nameController.text.trim(),
            address: _addressController.text.trim().isEmpty
                ? null
                : _addressController.text.trim(),
            city: _cityController.text.trim().isEmpty
                ? null
                : _cityController.text.trim(),
            country: _countryController.text.trim().isEmpty
                ? null
                : _countryController.text.trim(),
          );
    }
  }

  void _showAddManagerDialog(BuildContext context, VenueCreated state) {
    showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: const Text('Dodati menadžera?'),
        content: const Text(
          'ugostiteljski objekat je kreiran! Želite li sada dodati menadžera?',
        ),
        actions: [
          AppButton(
            label: 'Kasnije',
            variant: AppButtonVariant.outlined,
            fullWidth: false,
            compact: true,
            onPressed: () => Navigator.pop(context, false),
          ),
          const SizedBox(width: 8),
          AppButton(
            label: 'Dodaj menadžera',
            icon: Icons.person_add_rounded,
            variant: AppButtonVariant.success,
            fullWidth: false,
            compact: true,
            onPressed: () => Navigator.pop(context, true),
          ),
        ],
      ),
    ).then((addManager) {
      if (addManager == true) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => AddManagerScreen(venue: state.venue),
          ),
        ).then((_) => Navigator.pop(context, true));
      } else {
        Navigator.pop(context, true);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          'Kreiraj novi ugostiteljski objekat',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: BlocConsumer<VenueCubit, VenueState>(
          listener: (context, state) {
            if (state is VenueCreated) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: const Text('ugostiteljski objekat je uspješno kreiran!'),
                  backgroundColor: Colors.green.shade600,
                  behavior: SnackBarBehavior.floating,
                ),
              );
              _showAddManagerDialog(context, state);
            } else if (state is VenueError) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(state.message),
                  backgroundColor: Colors.red.shade600,
                  behavior: SnackBarBehavior.floating,
                ),
              );
            }
          },
          builder: (context, state) {
            final isLoading = state is VenueCreating;

            return Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Podaci o lokalu',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      labelText: 'Naziv ugostiteljskog objekta *',
                      hintText: 'npr. Kafić Centar',
                      prefixIcon: Icon(Icons.store_rounded),
                    ),
                    enabled: !isLoading,
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Unesite naziv ugostiteljskog objekta';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _addressController,
                    decoration: const InputDecoration(
                      labelText: 'Adresa',
                      hintText: 'Ulica i broj',
                      prefixIcon: Icon(Icons.location_on_rounded),
                    ),
                    enabled: !isLoading,
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: AppTextField(
                          controller: _cityController,
                          decoration: const InputDecoration(
                            labelText: 'Grad',
                            hintText: 'Sarajevo',
                            prefixIcon: Icon(Icons.location_city_rounded),
                          ),
                          enabled: !isLoading,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: AppTextField(
                          controller: _countryController,
                          decoration: const InputDecoration(
                            labelText: 'Država',
                            hintText: 'BiH',
                            prefixIcon: Icon(Icons.public_rounded),
                          ),
                          enabled: !isLoading,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),
                  AppButton(
                    label: 'Kreiraj ugostiteljski objekat',
                    icon: Icons.add_rounded,
                    variant: AppButtonVariant.success,
                    isLoading: isLoading,
                    onPressed: isLoading ? null : _handleCreateVenue,
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
