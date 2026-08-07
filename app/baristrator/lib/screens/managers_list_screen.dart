import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/venue.dart';
import '../models/manager.dart';
import '../services/admin_service.dart';
import '../widgets/admin_ui.dart';
import '../widgets/app_button.dart';

class ManagersListScreen extends StatefulWidget {
  final Venue venue;

  const ManagersListScreen({super.key, required this.venue});

  @override
  State<ManagersListScreen> createState() => _ManagersListScreenState();
}

class _ManagersListScreenState extends State<ManagersListScreen> {
  final _adminService = AdminService();
  List<Manager>? _managers;
  bool _isLoading = true;
  String? _errorMessage;
  String? _deletingManagerId;

  @override
  void initState() {
    super.initState();
    _loadManagers();
  }

  Future<void> _loadManagers() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final managers = await _adminService.getVenueManagers(widget.venue.id);
      if (mounted) {
        setState(() {
          _managers = managers;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _deleteManager(Manager manager) async {
    final isLastManager = _managers != null && _managers!.length == 1;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        title: const Text('Obriši menadžera'),
        content: Text(
          isLastManager
              ? 'Ovo je posljednji menadžer ovog ugostiteljskog objekta. Svi zaposlenici će također biti odjavljeni i uklonjeni. Jeste li sigurni?'
              : 'Jeste li sigurni da želite ukloniti ovog menadžera?',
        ),
        actions: [
          AppButton(
            onPressed: () => Navigator.pop(context, false),
            label: 'Odustani',
            variant: AppButtonVariant.cancel,
            fullWidth: true,
          ),
          const SizedBox(height: 12),
          AppButton(
            onPressed: () => Navigator.pop(context, true),
            label: 'Obriši menadžera',
            variant: AppButtonVariant.destructive,
            fullWidth: true,
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    setState(() => _deletingManagerId = manager.userId);
    final supabase = Supabase.instance.client;
    try {
      final session = supabase.auth.currentSession;
      if (session == null) {
        throw Exception('Niste prijavljeni. Molimo prijavite se ponovo.');
      }

      final venueId = widget.venue.id;

      if (isLastManager) {
        final employees =
            await _adminService.getVenueEmployeeMemberships(venueId);
        for (final emp in employees) {
          await supabase.functions.invoke(
            'logout-employee',
            body: {'user_id': emp['user_id'], 'venue_id': venueId},
          );
        }
        await Future<void>.delayed(const Duration(seconds: 2));
        for (final emp in employees) {
          await supabase.functions.invoke(
            'delete-employee',
            body: {
              'user_id': emp['user_id'],
              'venue_id': venueId,
              'membership_id': emp['id'],
            },
          );
        }
      }

      await supabase.functions.invoke(
        'logout-manager',
        body: {'user_id': manager.userId, 'venue_id': venueId},
      );
      await Future<void>.delayed(const Duration(seconds: 2));
      final response = await supabase.functions.invoke(
        'delete-manager',
        body: {
          'user_id': manager.userId,
          'venue_id': venueId,
          'membership_id': manager.id,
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
        _loadManagers();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Greška pri uklanjanju menadžera: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _deletingManagerId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Menadžeri',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              widget.venue.name,
              style: theme.textTheme.bodySmall?.copyWith(
                color: adminMutedColor(theme),
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(
                color: Color(0xffcd9566),
              ),
            )
          : _errorMessage != null
              ? AdminMessageState(
                  icon: Icons.error_outline_rounded,
                  iconColor: theme.colorScheme.error,
                  title: 'Greška pri učitavanju menadžera',
                  message: _errorMessage!,
                  action: AppButton(
                    label: 'Pokušaj ponovo',
                    icon: Icons.refresh_rounded,
                    variant: AppButtonVariant.primary,
                    fullWidth: false,
                    onPressed: _loadManagers,
                  ),
                )
              : _managers == null || _managers!.isEmpty
                  ? const AdminMessageState(
                      icon: Icons.people_rounded,
                      title: 'Još nema menadžera',
                      message:
                          'Dodajte menadžera da biste započeli s upravljanjem ugostiteljskog objekta.',
                    )
                  : RefreshIndicator(
                      onRefresh: _loadManagers,
                      color: const Color(0xffcd9566),
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                        itemCount: _managers!.length + 1,
                        itemBuilder: (context, index) {
                          if (index == 0) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 14),
                              child: AdminSectionHeader(
                                title: 'Menadžeri objekta',
                                count: bsPlural(
                                  _managers!.length,
                                  'menadžer',
                                  'menadžera',
                                  'menadžera',
                                ),
                              ),
                            );
                          }
                          final manager = _managers![index - 1];
                          return _ManagerCard(
                            manager: manager,
                            theme: theme,
                            isDeleting: _deletingManagerId == manager.userId,
                            onDelete: () => _deleteManager(manager),
                          );
                        },
                      ),
                    ),
    );
  }
}

class _ManagerCard extends StatelessWidget {
  const _ManagerCard({
    required this.manager,
    required this.theme,
    required this.isDeleting,
    required this.onDelete,
  });

  final Manager manager;
  final ThemeData theme;
  final bool isDeleting;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final name = (manager.fullName?.isNotEmpty ?? false)
        ? manager.fullName!
        : 'Bez imena';
    final muted = adminMutedColor(theme);

    // Phone and join date carry the least weight, so they share one line.
    final meta = [
      if (manager.phone != null && manager.phone!.isNotEmpty) manager.phone!,
      'dodan ${DateFormat('dd.MM.yyyy').format(manager.createdAt.toLocal())}',
    ].join('  ·  ');

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AdminCard(
        padding: const EdgeInsets.fromLTRB(16, 14, 6, 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AdminAvatar(
              source: manager.fullName?.isNotEmpty ?? false
                  ? manager.fullName!
                  : manager.email,
              muted: !manager.active,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        name,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      AdminStatusPill(active: manager.active),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    manager.email,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurface,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    meta,
                    style: theme.textTheme.bodySmall?.copyWith(color: muted),
                  ),
                ],
              ),
            ),
            if (isDeleting)
              const Padding(
                padding: EdgeInsets.fromLTRB(8, 8, 14, 8),
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            else
              PopupMenuButton<String>(
                tooltip: 'Opcije',
                icon: Icon(Icons.more_vert, color: muted),
                onSelected: (value) {
                  if (value == 'delete') onDelete();
                },
                itemBuilder: (context) => [
                  PopupMenuItem<String>(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(
                          Icons.delete_outline,
                          size: 20,
                          color: theme.colorScheme.error,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Obriši menadžera',
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
