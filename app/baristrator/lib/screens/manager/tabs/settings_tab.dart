import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../bloc/auth/auth_cubit.dart';
import '../../../bloc/shift/shift_cubit.dart';
import '../../../bloc/shift/shift_state.dart';
import '../../../bloc/stock_warning/stock_warning_cubit.dart';
import '../../../models/inventory_item.dart';
import '../../../models/stock_warning_threshold.dart';
import '../../../services/manager_service.dart';
import '../../../utils/format_quantity.dart';
import '../../../utils/inventory_unit.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/app_modal_bottom_sheet.dart';
import '../../../widgets/app_text_field.dart';
import '../../../widgets/legal_links.dart';
import '../../../widgets/app_theme_mode_button.dart';
import '../../../widgets/shift_detail_rows.dart';
import 'add_inventory_item_form.dart';
import '../../personal_info_screen.dart';

class SettingsTab extends StatelessWidget {
  final String venueId;

  const SettingsTab({
    super.key,
    required this.venueId,
  });

  @override
  Widget build(BuildContext context) {
    final rootContext = context;
    return Navigator(
      onGenerateRoute: (settings) {
        return MaterialPageRoute(
          builder: (context) =>
              _SettingsMainScreen(venueId: venueId, rootContext: rootContext),
        );
      },
    );
  }
}

class _SettingsMainScreen extends StatelessWidget {
  final String venueId;
  final BuildContext rootContext;

  const _SettingsMainScreen({
    required this.venueId,
    required this.rootContext,
  });

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: Theme.of(context)
                  .textTheme
                  .labelSmall
                  ?.color
                  ?.withOpacity(0.7),
              fontWeight: FontWeight.w600,
              letterSpacing: 0.8,
            ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Postavke',
            style: TextStyle(fontWeight: FontWeight.bold)),
        actions: const [
          AppThemeModeButton(),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: theme.dividerColor.withValues(alpha: 0.2),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              children: [
                Image.asset(
                  isDark
                      ? 'assets/dark-shadow-logo.png'
                      : 'assets/light-shadow-logo.png',
                  height: 120,
                  fit: BoxFit.contain,
                ),
                const SizedBox(height: 12),
                Text(
                  'Baristrator',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Informacioni sistem za interne operacije, kontrolu i nadzor ugostiteljskih objekata.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.color
                            ?.withOpacity(0.7),
                      ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Verzija 1.0',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.color
                            ?.withOpacity(0.7),
                      ),
                ),
                const SizedBox(height: 4),
                const LegalLinks(),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _buildSectionHeader(context, 'Općenito'),
          Container(
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: theme.dividerColor.withValues(alpha: 0.2),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const PersonalInfoScreen(),
                    ),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: Colors.grey.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.grey,
                            width: 1,
                          ),
                        ),
                        child: Icon(
                          Icons.person_outline,
                          color: Colors.grey,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Lični podaci',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Ažuriraj korisničko ime i lozinku',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(
                                    color: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.color
                                        ?.withOpacity(0.7),
                                  ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right,
                        color: theme.iconTheme.color?.withOpacity(0.4),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          _buildSectionHeader(context, 'Dodavanje artikala'),
          Container(
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: theme.dividerColor.withValues(alpha: 0.2),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => _ProductsScreen(venueId: venueId),
                    ),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: Colors.purpleAccent.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.purpleAccent,
                            width: 1,
                          ),
                        ),
                        child: Icon(
                          Icons.inventory_2_outlined,
                          color: Colors.purpleAccent,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Roba i materijal',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Artikli za prodaju i materijal',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(
                                    color: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.color
                                        ?.withOpacity(0.7),
                                  ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right,
                        color: theme.iconTheme.color?.withOpacity(0.4),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: theme.dividerColor.withValues(alpha: 0.2),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => _MenuScreen(venueId: venueId),
                    ),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: Colors.orange.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.orange,
                            width: 1,
                          ),
                        ),
                        child: Icon(
                          Icons.coffee,
                          color: Colors.orange,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Priprema po narudžbi',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Artikli koje pripremate i prodajete',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(
                                    color: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.color
                                        ?.withOpacity(0.7),
                                  ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right,
                        color: theme.iconTheme.color?.withOpacity(0.4),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          _buildSectionHeader(context, 'Upravljanje'),
          Container(
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: theme.dividerColor.withValues(alpha: 0.2),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => _EditItemsScreen(venueId: venueId),
                    ),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: Colors.blue.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.blue,
                            width: 1,
                          ),
                        ),
                        child: const Icon(
                          Icons.tune_outlined,
                          color: Colors.blue,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Uredi artikle',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Promijeni naziv i cijenu artikala',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(
                                    color: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.color
                                        ?.withOpacity(0.7),
                                  ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right,
                        color: theme.iconTheme.color?.withOpacity(0.4),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: theme.dividerColor.withValues(alpha: 0.2),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => _EmployeeManagementScreen(
                        venueId: venueId,
                        rootContext: rootContext,
                      ),
                    ),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: Colors.green.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.green,
                            width: 1,
                          ),
                        ),
                        child: Icon(
                          Icons.groups_outlined,
                          color: Colors.green,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Upravljanje zaposlenicima',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Dodaj, uredi ili ukloni menadžere i zaposlenike',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(
                                    color: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.color
                                        ?.withOpacity(0.7),
                                  ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right,
                        color: theme.iconTheme.color?.withOpacity(0.4),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: theme.dividerColor.withValues(alpha: 0.2),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) =>
                          _StockWarningScreen(venueId: venueId),
                    ),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: Colors.red.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.red,
                            width: 1,
                          ),
                        ),
                        child: Icon(
                          Icons.warning_amber_rounded,
                          color: Colors.red,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Upozorenja za zalihe',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Postavi pragove za niske i kritične zalihe',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(
                                    color: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.color
                                        ?.withOpacity(0.7),
                                  ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right,
                        color: theme.iconTheme.color?.withOpacity(0.4),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          AppButton(
            label: 'Odjavi se',
            variant: AppButtonVariant.destructive,
            onPressed: () => context.read<AuthCubit>().logout(),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class _ProductsScreen extends StatelessWidget {
  final String venueId;

  const _ProductsScreen({required this.venueId});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Roba i materijal'),
      ),
      body: AddInventoryItemForm(venueId: venueId),
    );
  }
}

class _MenuScreen extends StatelessWidget {
  final String venueId;

  const _MenuScreen({required this.venueId});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Priprema po narudžbi'),
      ),
      body: AddInventoryItemForm(venueId: venueId, menuOnly: true),
    );
  }
}

class _EmployeeManagementScreen extends StatelessWidget {
  final String venueId;
  final BuildContext rootContext;

  const _EmployeeManagementScreen({
    required this.venueId,
    required this.rootContext,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Upravljanje zaposlenicima'),
      ),
      body: _EmployeeManagementBody(
        venueId: venueId,
        rootContext: rootContext,
      ),
    );
  }
}

class _EmployeeManagementBody extends StatelessWidget {
  final String venueId;
  final BuildContext rootContext;

  const _EmployeeManagementBody({
    required this.venueId,
    required this.rootContext,
  });

  @override
  Widget build(BuildContext context) {
    return _TeamManagementList(
      venueId: venueId,
      rootContext: rootContext,
    );
  }
}

/// Custom actions menu for employee list rows. Replaces [PopupMenuButton] with
/// a dedicated trigger and menu styled for Edit/Delete actions.
class _EmployeeActionsMenu extends StatelessWidget {
  const _EmployeeActionsMenu({
    required this.onDelete,
  });

  final VoidCallback onDelete;

  static const double _iconSize = 24.0;
  static const double _menuItemIconSize = 20.0;
  static const double _menuItemSpacing = 12.0;

  static const double _menuRadius = 12;
  static const double _itemHeight = 48;
  static const double _menuBorderWidth = 1.0;

  Future<void> _showMenu(BuildContext context) async {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final offset = box.localToGlobal(Offset.zero);
    final size = box.size;

    final position = RelativeRect.fromLTRB(
      offset.dx,
      offset.dy + size.height + 4,
      offset.dx + size.width,
      offset.dy + size.height + 4,
    );

    final value = await showMenu<String>(
      context: context,
      position: position,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(_menuRadius),
        side: BorderSide(
            color: Theme.of(context).dividerColor.withValues(alpha: 0.2),
            width: _menuBorderWidth),
      ),
      color: Theme.of(context).cardColor,
      elevation: 8,
      shadowColor: Colors.black26,
      items: [
        PopupMenuItem<String>(
          value: 'delete',
          height: _itemHeight,
          child: Row(
            children: [
              Icon(Icons.delete, size: _menuItemIconSize, color: Colors.red),
              const SizedBox(width: _menuItemSpacing),
              const Text(
                'Obriši',
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: Colors.red),
              ),
            ],
          ),
        ),
      ],
    );

    if (!context.mounted) return;
    if (value == 'delete') {
      onDelete();
    }
  }

  static const double _triggerBorderRadius = 8;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _showMenu(context),
        borderRadius: BorderRadius.circular(_triggerBorderRadius),
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            border: Border.all(
                color: Theme.of(context).dividerColor.withValues(alpha: 0.2),
                width: 1),
            borderRadius: BorderRadius.circular(_triggerBorderRadius),
          ),
          child: Icon(
            Icons.more_vert,
            size: _iconSize,
            color: Colors.grey.shade600,
          ),
        ),
      ),
    );
  }
}

class _TeamManagementList extends StatefulWidget {
  final String venueId;
  final BuildContext rootContext;

  const _TeamManagementList({
    required this.venueId,
    required this.rootContext,
  });

  @override
  State<_TeamManagementList> createState() => _TeamManagementListState();
}

class _TeamManagementListState extends State<_TeamManagementList> {
  List<Map<String, dynamic>> _managers = [];
  List<Map<String, dynamic>> _employees = [];
  bool _isLoading = true;
  String? _currentUserId;

  @override
  void initState() {
    super.initState();
    _currentUserId = Supabase.instance.client.auth.currentUser?.id;
    _loadTeam();
  }

  Future<void> _loadTeam() async {
    setState(() => _isLoading = true);
    try {
      final supabase = Supabase.instance.client;

      final results = await Future.wait([
        supabase
            .from('memberships')
            .select(
                'id, user_id, role, active, created_at, full_name, email, phone')
            .eq('venue_id', widget.venueId)
            .eq('role', 'manager')
            .order('created_at', ascending: false),
        supabase
            .from('memberships')
            .select(
                'id, user_id, role, active, created_at, employee_name, employee_email')
            .eq('venue_id', widget.venueId)
            .eq('role', 'employee')
            .order('created_at', ascending: false),
      ]);

      final managersResponse = results[0] as List;
      final employeesResponse = results[1] as List;

      final managersWithDetails = <Map<String, dynamic>>[];
      for (final membership in managersResponse) {
        managersWithDetails.add({
          'id': membership['id'],
          'user_id': membership['user_id'],
          'role': membership['role'],
          'active': membership['active'],
          'created_at': membership['created_at'],
          'user_email': membership['email'] ?? 'Nepoznato',
          'user_full_name': membership['full_name'] ?? 'Nepoznato',
          'phone': membership['phone'],
        });
      }

      final employeesWithDetails = <Map<String, dynamic>>[];
      for (final membership in employeesResponse) {
        employeesWithDetails.add({
          'id': membership['id'],
          'user_id': membership['user_id'],
          'role': membership['role'],
          'active': membership['active'],
          'created_at': membership['created_at'],
          'user_email': membership['employee_email'] ?? 'Nepoznato',
          'user_full_name': membership['employee_name'] ?? 'Nepoznato',
        });
      }

      setState(() {
        _managers = managersWithDetails;
        _employees = employeesWithDetails;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Greška pri učitavanju osoblja: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showAddManagerDialog() {
    showAppModalBottomSheet(
      context: widget.rootContext,
      backgroundColor: Theme.of(context).cardColor,
      isScrollControlled: true,
      builder: (modalContext) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(modalContext).viewInsets.bottom,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.supervisor_account,
                        color: Theme.of(context).colorScheme.primary,
                        size: 24,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Dodaj menadžera',
                          style: Theme.of(modalContext)
                              .textTheme
                              .titleLarge
                              ?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(modalContext),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  _AddManagerDialog(
                    venueId: widget.venueId,
                    onManagerAdded: () {
                      Navigator.pop(modalContext);
                      _loadTeam();
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _deleteManager(String membershipId, String userId) async {
    if (userId == _currentUserId) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final theme = Theme.of(dialogContext);
        return AlertDialog(
          backgroundColor: theme.cardColor,
          title: Text(
            'Obriši menadžera',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.onSurface,
            ),
          ),
          content: Text(
            'Jeste li sigurni da želite ukloniti ovog menadžera?',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurface,
            ),
          ),
          actions: [
            AppButton(
              label: 'Odustani',
              variant: AppButtonVariant.cancel,
              onPressed: () => Navigator.pop(dialogContext, false),
            ),
            const SizedBox(height: 16),
            AppButton(
              label: 'Obriši',
              variant: AppButtonVariant.destructive,
              onPressed: () => Navigator.pop(dialogContext, true),
            ),
          ],
        );
      },
    );

    if (confirm != true) return;

    try {
      final supabase = Supabase.instance.client;
      final venueId = widget.venueId;

      final activeShift = await supabase
          .from('shifts')
          .select()
          .eq('venue_id', venueId)
          .eq('status', 'in_progress')
          .eq('opened_by_user_id', userId)
          .maybeSingle();

      if (activeShift != null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                  'Ne možete obrisati menadžera dok je njegova smjena aktivna.'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      final session = supabase.auth.currentSession;
      if (session == null) {
        throw Exception('Niste prijavljeni. Molimo prijavite se ponovo.');
      }

      final logoutResponse = await supabase.functions.invoke(
        'logout-manager',
        body: {'user_id': userId, 'venue_id': venueId},
      );

      if (logoutResponse.status != 200) {
        final error = logoutResponse.data['error'] ?? 'Unknown error';
        throw Exception(error);
      }

      await Future<void>.delayed(const Duration(seconds: 2));

      final response = await supabase.functions.invoke(
        'delete-manager',
        body: {
          'user_id': userId,
          'venue_id': venueId,
          'membership_id': membershipId,
        },
      );

      if (response.status != 200) {
        final error = response.data['error'] ?? 'Unknown error';
        throw Exception(error);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Menadžer je uspješno uklonjen'),
            backgroundColor: Colors.green,
          ),
        );
      }
      _loadTeam();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Greška pri uklanjanju menadžera: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showAddEmployeeDialog() {
    showAppModalBottomSheet(
      context: widget.rootContext,
      backgroundColor: Theme.of(context).cardColor,
      isScrollControlled: true,
      builder: (modalContext) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(modalContext).viewInsets.bottom,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.person_add,
                        color: Colors.green.shade700,
                        size: 24,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Dodaj zaposlenika',
                          style: Theme.of(modalContext)
                              .textTheme
                              .titleLarge
                              ?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(modalContext),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  _AddEmployeeDialog(
                    venueId: widget.venueId,
                    onEmployeeAdded: () {
                      Navigator.pop(modalContext);
                      _loadTeam();
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _deleteEmployee(String membershipId, String userId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final theme = Theme.of(dialogContext);
        return AlertDialog(
          backgroundColor: theme.cardColor,
          title: Text(
            'Obriši zaposlenika',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.onSurface,
            ),
          ),
          content: Text(
            'Jeste li sigurni da želite ukloniti ovog zaposlenika?',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurface,
            ),
          ),
          actions: [
            AppButton(
              label: 'Odustani',
              variant: AppButtonVariant.cancel,
              onPressed: () => Navigator.pop(dialogContext, false),
            ),
            const SizedBox(height: 16),
            AppButton(
              label: 'Obriši',
              variant: AppButtonVariant.destructive,
              onPressed: () => Navigator.pop(dialogContext, true),
            ),
          ],
        );
      },
    );

    if (confirm == true) {
      try {
        final supabase = Supabase.instance.client;

        // First, ensure this employee is not currently on an active shift
        final venueId = widget.venueId;
        final activeShift = await supabase
            .from('shifts')
            .select()
            .eq('venue_id', venueId)
            .eq('status', 'in_progress')
            .eq('opened_by_user_id', userId)
            .maybeSingle();

        if (activeShift != null) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                    'Ne možete obrisati zaposlenika dok je njegova smjena aktivna.'),
                backgroundColor: Colors.red,
              ),
            );
          }
          return;
        }

        final session = supabase.auth.currentSession;
        if (session == null) {
          throw Exception('Niste prijavljeni. Molimo prijavite se ponovo.');
        }

        // 1) Signal employee to log out (Realtime INSERT → dialog + logout)
        final logoutResponse = await supabase.functions.invoke(
          'logout-employee',
          body: {
            'user_id': userId,
            'venue_id': venueId,
          },
        );

        if (logoutResponse.status != 200) {
          final error = logoutResponse.data['error'] ?? 'Unknown error';
          throw Exception(error);
        }

        // 2) Wait so the employee app can receive the signal and log out
        await Future<void>.delayed(const Duration(seconds: 2));

        // 3) Delete the employee from DB and auth
        final response = await supabase.functions.invoke(
          'delete-employee',
          body: {
            'user_id': userId,
            'venue_id': venueId,
            'membership_id': membershipId,
          },
        );

        if (response.status != 200) {
          final error = response.data['error'] ?? 'Unknown error';
          throw Exception(error);
        }

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Zaposlenik je uspješno uklonjen'),
              backgroundColor: Colors.green,
            ),
          );
        }
        _loadTeam();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Greška pri uklanjanju zaposlenika: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Widget _buildTeamMemberCard({
    required String fullName,
    required String email,
    required Color accentColor,
    required VoidCallback? onDelete,
    bool isCurrentUser = false,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Theme.of(context).dividerColor.withValues(alpha: 0.2),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: accentColor.withValues(alpha: 0.2),
              child: Text(
                fullName.isNotEmpty ? fullName[0].toUpperCase() : '?',
                style: TextStyle(
                  color: accentColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          fullName,
                          style:
                              Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                        ),
                      ),
                      if (isCurrentUser) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: accentColor.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Vi',
                            style: TextStyle(
                              color: accentColor,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    email,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.grey.shade600,
                        ),
                  ),
                ],
              ),
            ),
            if (onDelete != null) ...[
              const SizedBox(width: 8),
              _EmployeeActionsMenu(onDelete: onDelete),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeaderRow({
    required String countLabel,
    required String addLabel,
    required VoidCallback onAdd,
    required Color buttonColor,
    required Color buttonForegroundColor,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            countLabel,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: onAdd,
              icon: Icon(Icons.add, color: buttonForegroundColor),
              label: Text(
                addLabel,
                style: TextStyle(color: buttonForegroundColor),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: buttonColor,
                foregroundColor: buttonForegroundColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  ({Color background, Color foreground}) _managerAddButtonColors(
      BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (isDark) {
      return (
        background: const Color(0xffe7b48a),
        foreground: const Color(0xff1f1f1f),
      );
    }
    return (
      background: const Color(0xff8e6a55),
      foreground: Colors.white,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final managerButtonColors = _managerAddButtonColors(context);

    return RefreshIndicator(
      onRefresh: _loadTeam,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          _buildSectionHeaderRow(
            countLabel:
                '${_managers.length} ${_managers.length == 1 ? 'menadžer' : 'menadžera'}',
            addLabel: 'Dodaj menadžera',
            onAdd: _showAddManagerDialog,
            buttonColor: managerButtonColors.background,
            buttonForegroundColor: managerButtonColors.foreground,
          ),
          if (_managers.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
              child: Column(
                children: [
                  Icon(
                    Icons.supervisor_account_outlined,
                    size: 48,
                    color: Colors.grey.shade400,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Još nema drugih menadžera',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: Colors.grey.shade600,
                        ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            )
          else
            ..._managers.map((manager) {
              final userId = manager['user_id'] as String;
              final isCurrentUser = userId == _currentUserId;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _buildTeamMemberCard(
                  fullName: manager['user_full_name'] as String? ?? 'Unknown',
                  email: manager['user_email'] as String? ?? 'Unknown',
                  accentColor: managerButtonColors.background,
                  isCurrentUser: isCurrentUser,
                  onDelete: isCurrentUser
                      ? null
                      : () => _deleteManager(
                            manager['id'] as String,
                            userId,
                          ),
                ),
              );
            }),
          const SizedBox(height: 8),
          Divider(
            height: 32,
            indent: 16,
            endIndent: 16,
            color: Theme.of(context).dividerColor.withValues(alpha: 0.3),
          ),
          _buildSectionHeaderRow(
            countLabel:
                '${_employees.length} ${_employees.length == 1 ? 'zaposlenik' : 'zaposlenika'}',
            addLabel: 'Dodaj zaposlenika',
            onAdd: _showAddEmployeeDialog,
            buttonColor: Colors.green.shade600,
            buttonForegroundColor: Colors.white,
          ),
          if (_employees.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
              child: Column(
                children: [
                  Icon(
                    Icons.groups_outlined,
                    size: 48,
                    color: Colors.grey.shade400,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Još nema zaposlenika',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: Colors.grey.shade600,
                        ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Dodajte prvog zaposlenika da biste započeli',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.grey.shade500,
                        ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            )
          else
            ..._employees.map((employee) {
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _buildTeamMemberCard(
                  fullName: employee['user_full_name'] as String? ?? 'Unknown',
                  email: employee['user_email'] as String? ?? 'Unknown',
                  accentColor: Colors.green,
                  onDelete: () => _deleteEmployee(
                    employee['id'] as String,
                    employee['user_id'] as String,
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _AddEmployeeDialog extends StatefulWidget {
  final String venueId;
  final VoidCallback onEmployeeAdded;

  const _AddEmployeeDialog({
    required this.venueId,
    required this.onEmployeeAdded,
  });

  @override
  State<_AddEmployeeDialog> createState() => _AddEmployeeDialogState();
}

class _AddEmployeeDialogState extends State<_AddEmployeeDialog> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _fullNameController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _fullNameController.dispose();
    super.dispose();
  }

  Future<void> _addEmployee() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final supabase = Supabase.instance.client;
      final session = supabase.auth.currentSession;
      if (session == null) {
        throw Exception('Niste prijavljeni. Molimo prijavite se ponovo.');
      }

      // Call Edge Function to create employee
      final response = await supabase.functions.invoke(
        'create-employee',
        body: {
          'email': _emailController.text.trim(),
          'password': _passwordController.text,
          'full_name': _fullNameController.text.trim(),
          'venue_id': widget.venueId,
        },
      );

      if (response.status != 200) {
        final error = response.data['error'] ?? 'Unknown error';
        throw Exception(error);
      }

      if (mounted) {
        // Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Zaposlenik je uspješno dodan'),
            backgroundColor: Colors.green,
          ),
        );
        widget.onEmployeeAdded();
      }
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Greška pri dodavanju zaposlenika: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppTextField(
                  controller: _fullNameController,
                  decoration: const InputDecoration(
                    labelText: 'Puno ime',
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Unesite puno ime';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _emailController,
                  decoration: const InputDecoration(
                    labelText: 'Email adresa',
                  ),
                  keyboardType: TextInputType.emailAddress,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Unesite email adresu';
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
                  decoration: const InputDecoration(
                    labelText: 'Lozinka',
                  ),
                  obscureText: true,
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Unesite lozinku';
                    }
                    if (value.length < 6) {
                      return 'Lozinka mora imati najmanje 6 znakova';
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'Odustani',
                  variant: AppButtonVariant.cancel,
                  onPressed: () => Navigator.pop(context),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: AppButton(
                  label: 'Dodaj',
                  variant: AppButtonVariant.success,
                  onPressed: _isLoading ? null : _addEmployee,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AddManagerDialog extends StatefulWidget {
  final String venueId;
  final VoidCallback onManagerAdded;

  const _AddManagerDialog({
    required this.venueId,
    required this.onManagerAdded,
  });

  @override
  State<_AddManagerDialog> createState() => _AddManagerDialogState();
}

class _AddManagerDialogState extends State<_AddManagerDialog> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _fullNameController = TextEditingController();
  final _phoneController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _fullNameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _addManager() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final supabase = Supabase.instance.client;
      final session = supabase.auth.currentSession;
      if (session == null) {
        throw Exception('Niste prijavljeni. Molimo prijavite se ponovo.');
      }

      final response = await supabase.functions.invoke(
        'create-venue-manager',
        body: {
          'email': _emailController.text.trim(),
          'password': _passwordController.text,
          'full_name': _fullNameController.text.trim(),
          'venue_id': widget.venueId,
          'phone': _phoneController.text.trim(),
        },
      );

      if (response.status != 200) {
        final error = response.data['error'] ?? 'Unknown error';
        throw Exception(error);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Menadžer je uspješno dodan'),
            backgroundColor: Colors.green,
          ),
        );
        widget.onManagerAdded();
      }
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Greška pri dodavanju menadžera: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppTextField(
                  controller: _fullNameController,
                  decoration: const InputDecoration(
                    labelText: 'Ime menadžera',
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Unesite ime menadžera';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _emailController,
                  decoration: const InputDecoration(
                    labelText: 'Email adresa',
                  ),
                  keyboardType: TextInputType.emailAddress,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Unesite email adresu';
                    }
                    if (!value.contains('@')) {
                      return 'Unesite ispravnu email adresu';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _phoneController,
                  decoration: const InputDecoration(
                    labelText: 'Broj telefona',
                  ),
                  keyboardType: TextInputType.phone,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Unesite broj telefona';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _passwordController,
                  decoration: const InputDecoration(
                    labelText: 'Lozinka',
                  ),
                  obscureText: true,
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Unesite lozinku';
                    }
                    if (value.length < 6) {
                      return 'Lozinka mora imati najmanje 6 znakova';
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'Odustani',
                  variant: AppButtonVariant.cancel,
                  onPressed: () => Navigator.pop(context),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: AppButton(
                  label: 'Dodaj',
                  variant: AppButtonVariant.success,
                  onPressed: _isLoading ? null : _addManager,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StockWarningScreen extends StatefulWidget {
  final String venueId;

  const _StockWarningScreen({required this.venueId});

  @override
  State<_StockWarningScreen> createState() => _StockWarningScreenState();
}

class _StockWarningScreenState extends State<_StockWarningScreen> {
  final ManagerService _managerService = ManagerService();
  List<String> _units = [];
  final Map<String, TextEditingController> _minControllers = {};
  final Map<String, TextEditingController> _maxControllers = {};
  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    for (final c in _minControllers.values) {
      c.dispose();
    }
    for (final c in _maxControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final units =
          await _managerService.getDistinctUnitsForVenue(widget.venueId);
      final thresholds =
          await _managerService.getStockWarningThresholds(widget.venueId);

      final thresholdMap = <String, StockWarningThreshold>{};
      for (final t in thresholds) {
        thresholdMap[t.unit] = t;
      }

      for (final unit in units) {
        final existing = thresholdMap[unit];
        _minControllers[unit] = TextEditingController(
          text: existing != null && existing.lowStockMin > 0
              ? formatQuantity(existing.lowStockMin)
              : '',
        );
        _maxControllers[unit] = TextEditingController(
          text: existing != null && existing.lowStockMax > 0
              ? formatQuantity(existing.lowStockMax)
              : '',
        );
      }

      setState(() {
        _units = units;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Greška pri učitavanju: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _saveAll() async {
    setState(() => _isSaving = true);
    try {
      for (final unit in _units) {
        final minText = _minControllers[unit]?.text.trim() ?? '';
        final maxText = _maxControllers[unit]?.text.trim() ?? '';
        final minVal = double.tryParse(minText) ?? 0;
        final maxVal = double.tryParse(maxText) ?? 0;

        if (minVal > maxVal && maxVal > 0) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                    'Greška za ${inventoryUnitDisplayLabel(unit)}: kritični prag ne može biti veći od niskog praga'),
                backgroundColor: Colors.red,
              ),
            );
          }
          setState(() => _isSaving = false);
          return;
        }

        await _managerService.upsertStockWarningThreshold(
          venueId: widget.venueId,
          unit: unit,
          lowStockMin: minVal,
          lowStockMax: maxVal,
        );
      }

      if (mounted) {
        context.read<StockWarningCubit>().loadThresholds(widget.venueId);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Pragovi upozorenja su uspješno sačuvani'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Greška pri čuvanju: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
    setState(() => _isSaving = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Upozorenja za zalihe'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _units.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.inventory_2_outlined,
                            size: 64, color: Colors.grey.shade400),
                        const SizedBox(height: 16),
                        Text(
                          'Nema artikala u inventaru',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: Colors.grey.shade600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Dodajte artikle u Postavkama da biste postavili pragove upozorenja',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: Colors.grey.shade500,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.orange.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Colors.orange.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.info_outline,
                              color: Colors.orange, size: 20),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Artikli ispod kritičnog praga bit će označeni crveno, a ispod niskog praga narančasto u ukupnom pregledu stanja.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: Colors.orange.shade800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    ..._units.map((unit) => _buildUnitCard(context, unit)),
                    const SizedBox(height: 8),
                    AppButton(
                      label: 'Sačuvaj postavke',
                      variant: AppButtonVariant.success,
                      onPressed: _isSaving ? null : _saveAll,
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
    );
  }

  bool _shouldStackThresholdColumns({
    required double maxWidth,
    required TextScaler textScaler,
    required TextDirection textDirection,
    required TextStyle criticalLabelStyle,
    required TextStyle lowLabelStyle,
    required String unit,
    required String minSample,
    required String maxSample,
  }) {
    const gap = 16.0;
    const fieldStyle = TextStyle(fontSize: 16);
    const fieldPadding = 56.0;
    const labelLeading = 16.0;

    double columnWidth(String label, TextStyle style, String sampleValue) {
      final labelWidth = measureShiftDetailTextWidth(
        text: label,
        style: style,
        textScaler: textScaler,
        textDirection: textDirection,
      );
      final fieldWidth = measureShiftDetailTextWidth(
        text: '$sampleValue $unit',
        style: fieldStyle,
        textScaler: textScaler,
        textDirection: textDirection,
      );
      return (labelWidth + labelLeading) > (fieldWidth + fieldPadding)
          ? labelWidth + labelLeading
          : fieldWidth + fieldPadding;
    }

    final criticalWidth =
        columnWidth('Kritični prag', criticalLabelStyle, minSample);
    final lowWidth = columnWidth('Niski prag', lowLabelStyle, maxSample);
    return criticalWidth + gap + lowWidth > maxWidth;
  }

  Widget _buildThresholdColumn({
    required ThemeData theme,
    required Color dotColor,
    required String label,
    required Color labelColor,
    required TextEditingController controller,
    required String unit,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: dotColor,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: labelColor,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        AppTextField(
          controller: controller,
          decoration: InputDecoration(
            hintText: '0',
            suffixText: unit,
            isDense: true,
          ),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
        ),
      ],
    );
  }

  Widget _buildUnitCard(BuildContext context, String unit) {
    final theme = Theme.of(context);
    final label = inventoryUnitDisplayLabel(unit);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: theme.dividerColor.withValues(alpha: 0.2),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  label,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final textScaler = MediaQuery.textScalerOf(context);
              final textDirection = Directionality.of(context);
              final criticalLabelStyle = theme.textTheme.bodySmall!.copyWith(
                fontWeight: FontWeight.w600,
                color: Colors.red,
              );
              final lowLabelStyle = theme.textTheme.bodySmall!.copyWith(
                fontWeight: FontWeight.w600,
                color: Colors.orange,
              );
              final minSample = _minControllers[unit]?.text.trim().isNotEmpty ==
                      true
                  ? _minControllers[unit]!.text.trim()
                  : '0.10';
              final maxSample = _maxControllers[unit]?.text.trim().isNotEmpty ==
                      true
                  ? _maxControllers[unit]!.text.trim()
                  : '0.20';
              final stackVertically = _shouldStackThresholdColumns(
                maxWidth: constraints.maxWidth,
                textScaler: textScaler,
                textDirection: textDirection,
                criticalLabelStyle: criticalLabelStyle,
                lowLabelStyle: lowLabelStyle,
                unit: unit,
                minSample: minSample,
                maxSample: maxSample,
              );

              final criticalColumn = _buildThresholdColumn(
                theme: theme,
                dotColor: Colors.red,
                label: 'Kritični prag',
                labelColor: Colors.red,
                controller: _minControllers[unit]!,
                unit: unit,
              );
              final lowColumn = _buildThresholdColumn(
                theme: theme,
                dotColor: Colors.orange,
                label: 'Niski prag',
                labelColor: Colors.orange,
                controller: _maxControllers[unit]!,
                unit: unit,
              );

              if (stackVertically) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    criticalColumn,
                    const SizedBox(height: 16),
                    lowColumn,
                  ],
                );
              }

              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: criticalColumn),
                  const SizedBox(width: 16),
                  Expanded(child: lowColumn),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Edit Items Screen
// ─────────────────────────────────────────────────────────────────────────────

class _EditItemsScreen extends StatefulWidget {
  final String venueId;

  const _EditItemsScreen({required this.venueId});

  @override
  State<_EditItemsScreen> createState() => _EditItemsScreenState();
}

class _EditItemsScreenState extends State<_EditItemsScreen> {
  final ManagerService _managerService = ManagerService();
  final TextEditingController _searchController = TextEditingController();
  List<InventoryItem> _items = [];
  bool _isLoading = true;
  Location _selectedLocation = Location.bar;
  String _searchQueryLower = '';

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      if (!mounted) return;
      setState(() => _searchQueryLower = _searchController.text.toLowerCase());
    });
    _loadItems();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadItems() async {
    setState(() => _isLoading = true);
    try {
      final items = await _managerService.getInventoryItems(widget.venueId);
      if (mounted) {
        setState(() {
          _items = items;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Greška pri učitavanju: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  List<InventoryItem> get _filteredItems {
    final query = _searchQueryLower.trim();
    return _items.where((i) {
      if (i.location != _selectedLocation) return false;
      if (query.isEmpty) return true;
      return i.name.toLowerCase().contains(query);
    }).toList();
  }

  void _showEditSheet(InventoryItem item) {
    showAppModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _EditItemSheet(
        item: item,
        onSaved: _loadItems,
      ),
    );
  }

  Widget _buildSearchField(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: theme.dividerColor.withValues(alpha: 0.2),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 6,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      alignment: Alignment.centerLeft,
      child: TextField(
        controller: _searchController,
        style: theme.textTheme.bodyMedium?.copyWith(fontSize: 15, height: 1.0),
        decoration: InputDecoration(
          hintText: 'Pretraži...',
          hintStyle: TextStyle(
            color: theme.textTheme.bodyMedium?.color?.withOpacity(0.7),
            fontSize: 15,
            height: 1.0,
          ),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
          isDense: true,
          prefixIcon: Icon(Icons.search,
              color: theme.iconTheme.color?.withOpacity(0.7), size: 20),
          prefixIconConstraints:
              const BoxConstraints(minWidth: 44, minHeight: 24),
          suffixIcon: _searchQueryLower.isNotEmpty
              ? IconButton(
                  icon: Icon(Icons.clear,
                      color: theme.iconTheme.color?.withOpacity(0.7), size: 20),
                  onPressed: () => _searchController.clear(),
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints(minWidth: 44, minHeight: 24),
                )
              : null,
          suffixIconConstraints:
              const BoxConstraints(minWidth: 44, minHeight: 24),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filtered = _filteredItems;

    return BlocBuilder<ShiftCubit, ShiftState>(
      builder: (context, shiftState) {
        final shiftActive = shiftState is ShiftActive;

        return Scaffold(
          backgroundColor: theme.scaffoldBackgroundColor,
          appBar: AppBar(
            title: const Text(
              'Uredi artikle',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          body: Column(
            children: [
              if (shiftActive)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.orange.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.orange.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.lock_outline,
                          color: Colors.orange, size: 18),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Uređivanje je onemogućeno dok je smjena aktivna',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: Colors.orange.shade800,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              Padding(
                padding: EdgeInsets.fromLTRB(16, shiftActive ? 12 : 16, 16, 8),
                child: _LocationSegmentedPicker(
                  selected: _selectedLocation,
                  onChanged: (loc) => setState(() => _selectedLocation = loc),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: _buildSearchField(context),
              ),
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : filtered.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(32),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    _searchQueryLower.trim().isNotEmpty
                                        ? Icons.search_off
                                        : Icons.inventory_2_outlined,
                                    size: 64,
                                    color: Colors.grey.shade400,
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    _searchQueryLower.trim().isNotEmpty
                                        ? 'Nema rezultata pretrage'
                                        : 'Nema artikala na ovoj lokaciji',
                                    style:
                                        theme.textTheme.titleMedium?.copyWith(
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    _searchQueryLower.trim().isNotEmpty
                                        ? 'Pokušajte s drugim pojmom pretrage'
                                        : 'Dodajte artikle putem Roba i materijal ili Priprema po narudžbi',
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: Colors.grey.shade500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                            itemCount: filtered.length,
                            itemBuilder: (context, index) {
                              final item = filtered[index];
                              return _ItemEditRow(
                                item: item,
                                editingDisabled: shiftActive,
                                onEdit: () => _showEditSheet(item),
                              );
                            },
                          ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ─── Segmented Location Picker ───────────────────────────────────────────────

class _LocationSegmentedPicker extends StatelessWidget {
  final Location selected;
  final ValueChanged<Location> onChanged;

  const _LocationSegmentedPicker({
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      height: 46,
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: theme.dividerColor.withValues(alpha: 0.2),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SegmentOption(
            label: 'Šank',
            icon: Icons.local_bar_outlined,
            isSelected: selected == Location.bar,
            onTap: () => onChanged(Location.bar),
          ),
          _SegmentOption(
            label: 'Skladište',
            icon: Icons.warehouse_outlined,
            isSelected: selected == Location.storage,
            onTap: () => onChanged(Location.storage),
          ),
        ],
      ),
    );
  }
}

class _SegmentOption extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  const _SegmentOption({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final activeColor =
        isDark ? const Color(0xffe7b48a) : const Color(0xff8e6a55);
    final activeText = isDark ? Colors.black : Colors.white;
    final inactiveText =
        theme.textTheme.bodyMedium?.color?.withOpacity(0.55) ?? Colors.grey;

    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          margin: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: isSelected ? activeColor : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: isSelected ? activeText : inactiveText,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                  color: isSelected ? activeText : inactiveText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Item Row ─────────────────────────────────────────────────────────────────

class _ItemEditRow extends StatelessWidget {
  final InventoryItem item;
  final VoidCallback onEdit;
  final bool editingDisabled;

  const _ItemEditRow({
    required this.item,
    required this.onEdit,
    this.editingDisabled = false,
  });

  String _typeLabel(InventoryType type) {
    switch (type) {
      case InventoryType.sellable:
        return 'Prodaja';
      case InventoryType.consumable:
        return 'Potrošnja';
      case InventoryType.recipe:
        return 'Po narudžbi';
    }
  }

  Color _typeColor(InventoryType type) {
    switch (type) {
      case InventoryType.sellable:
        return Colors.purpleAccent;
      case InventoryType.consumable:
        return Colors.grey;
      case InventoryType.recipe:
        return Colors.orange;
    }
  }

  String _priceSubtitle(InventoryItem item) {
    if (item.isLiquidSellable) {
      final parts = item.servingOptions
          .map((o) => '${o.label}: ${o.price.toStringAsFixed(2)} KM')
          .join('  ·  ');
      return parts.isEmpty ? 'Bez opcija posluživanja' : parts;
    }
    if (item.price != null) {
      return '${item.price!.toStringAsFixed(2)} KM';
    }
    return 'Bez cijene';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final typeColor = _typeColor(item.inventoryType);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: theme.dividerColor.withValues(alpha: 0.2),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          item.name,
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: typeColor.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          _typeLabel(item.inventoryType),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: typeColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _priceSubtitle(item),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.textTheme.bodySmall?.color?.withOpacity(0.6),
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: editingDisabled ? null : onEdit,
                borderRadius: BorderRadius.circular(9),
                child: Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: editingDisabled
                          ? theme.dividerColor.withValues(alpha: 0.15)
                          : theme.dividerColor.withValues(alpha: 0.25),
                      width: 1,
                    ),
                    borderRadius: BorderRadius.circular(9),
                    color: editingDisabled
                        ? theme.dividerColor.withValues(alpha: 0.06)
                        : null,
                  ),
                  child: Icon(
                    editingDisabled ? Icons.lock_outline : Icons.edit_outlined,
                    size: 20,
                    color: editingDisabled
                        ? theme.iconTheme.color?.withOpacity(0.25)
                        : theme.colorScheme.primary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Edit Item Bottom Sheet ───────────────────────────────────────────────────

class _EditItemSheet extends StatefulWidget {
  final InventoryItem item;
  final VoidCallback onSaved;

  const _EditItemSheet({required this.item, required this.onSaved});

  @override
  State<_EditItemSheet> createState() => _EditItemSheetState();
}

class _EditItemSheetState extends State<_EditItemSheet> {
  final ManagerService _managerService = ManagerService();
  late TextEditingController _nameController;
  late TextEditingController _priceController;
  late Map<String, TextEditingController> _servingPriceControllers;
  bool _isSaving = false;
  bool _isDeleting = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.item.name);
    _priceController = TextEditingController(
      text: widget.item.price != null ? _formatNum(widget.item.price!) : '',
    );
    _servingPriceControllers = {
      for (final opt in widget.item.servingOptions)
        opt.id: TextEditingController(text: _formatNum(opt.price)),
    };
  }

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    for (final c in _servingPriceControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _formatNum(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Naziv ne može biti prazan'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      double? price;
      bool clearPrice = false;

      if (!widget.item.isLiquidSellable) {
        final raw = _priceController.text.trim().replaceAll(',', '.');
        if (raw.isEmpty) {
          clearPrice = widget.item.price != null;
        } else {
          price = double.tryParse(raw);
        }
      }

      await _managerService.updateInventoryItemDetails(
        itemId: widget.item.id,
        name: name,
        price: price,
        clearPrice: clearPrice,
      );

      if (widget.item.isLiquidSellable) {
        for (final opt in widget.item.servingOptions) {
          final ctrl = _servingPriceControllers[opt.id];
          if (ctrl == null) continue;
          final raw = ctrl.text.trim().replaceAll(',', '.');
          final newPrice = double.tryParse(raw);
          if (newPrice != null && newPrice != opt.price) {
            await _managerService.updateServingOptionPrice(
              optionId: opt.id,
              price: newPrice,
            );
          }
        }
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Artikal uspješno ažuriran'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context);
        widget.onSaved();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Greška: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
    if (mounted) setState(() => _isSaving = false);
  }

  Future<void> _confirmAndDelete() async {
    if (_isDeleting || _isSaving) return;

    final confirmed = await showDialog<bool>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(ctx).scaffoldBackgroundColor,
        title: const Text('Obriši artikal?'),
        content: Text(
          'Da li ste sigurni da želite obrisati "${widget.item.name}"? Ova radnja se ne može poništiti.',
        ),
        actions: [
          AppButton(
            onPressed: () => Navigator.pop(ctx, false),
            label: 'Odustani',
            variant: AppButtonVariant.cancel,
          ),
          const SizedBox(height: 12),
          AppButton(
            onPressed: () => Navigator.pop(ctx, true),
            label: 'Obriši',
            variant: AppButtonVariant.destructive,
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isDeleting = true);
    try {
      await _managerService.deleteInventoryItem(widget.item.id);
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Artikal obrisan'),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.pop(context);
      widget.onSaved();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Greška pri brisanju: $e'),
          backgroundColor: Colors.red,
        ),
      );
      setState(() => _isDeleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final item = widget.item;
    final hasServingOptions = item.isLiquidSellable;
    final showPriceField =
        !hasServingOptions && item.inventoryType != InventoryType.consumable;

    return Container(
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.blue.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                      border:
                          Border.all(color: Colors.teal.withValues(alpha: 0.4)),
                    ),
                    child: const Icon(Icons.edit_outlined,
                        color: Colors.blue, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Uredi artikal',
                      style: theme.textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Name field
              Text(
                'NAZIV',
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.8,
                  color: theme.textTheme.labelSmall?.color?.withOpacity(0.6),
                ),
              ),
              const SizedBox(height: 6),
              AppTextField(
                controller: _nameController,
                decoration: const InputDecoration(hintText: 'Naziv artikla'),
                textInputAction: showPriceField || hasServingOptions
                    ? TextInputAction.next
                    : TextInputAction.done,
              ),
              const SizedBox(height: 16),

              // Direct price field
              if (showPriceField) ...[
                Text(
                  'CIJENA',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.8,
                    color: theme.textTheme.labelSmall?.color?.withOpacity(0.6),
                  ),
                ),
                const SizedBox(height: 6),
                AppTextField(
                  controller: _priceController,
                  decoration: const InputDecoration(
                    hintText: '0.00',
                    suffixText: 'KM',
                  ),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  textInputAction: TextInputAction.done,
                ),
                const SizedBox(height: 16),
              ],

              // Serving options prices
              if (hasServingOptions) ...[
                Text(
                  'OPCIJE POSLUŽIVANJA',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.8,
                    color: theme.textTheme.labelSmall?.color?.withOpacity(0.6),
                  ),
                ),
                const SizedBox(height: 10),
                ...item.servingOptions.asMap().entries.map((entry) {
                  final opt = entry.value;
                  final ctrl = _servingPriceControllers[opt.id]!;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary
                                .withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            opt.label,
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: AppTextField(
                            controller: ctrl,
                            decoration: const InputDecoration(
                              hintText: '0.00',
                              suffixText: 'KM',
                              isDense: true,
                            ),
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            textInputAction:
                                entry.key < item.servingOptions.length - 1
                                    ? TextInputAction.next
                                    : TextInputAction.done,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
                const SizedBox(height: 6),
              ],

              AppButton(
                label: _isSaving ? 'Čuvanje...' : 'Sačuvaj izmjene',
                variant: AppButtonVariant.success,
                onPressed: _isSaving ? null : _save,
              ),
              const SizedBox(height: 10),
              AppButton(
                label: _isDeleting ? 'Brisanje...' : 'Obriši artikal',
                icon: Icons.delete_outline,
                variant: AppButtonVariant.destructive,
                onPressed:
                    (_isDeleting || _isSaving) ? null : _confirmAndDelete,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
