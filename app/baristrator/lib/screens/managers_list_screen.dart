import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/venue.dart';
import '../models/manager.dart';
import '../services/admin_service.dart';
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
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Odustani'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('Obriši'),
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
        title: Text(
          'Menadžeri',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(
                color: Color(0xffcd9566),
              ),
            )
          : _errorMessage != null
              ? _ErrorState(
                  message: _errorMessage!,
                  onRetry: _loadManagers,
                  theme: theme,
                )
              : _managers == null || _managers!.isEmpty
                  ? _EmptyManagersState(theme: theme)
                  : RefreshIndicator(
                      onRefresh: _loadManagers,
                      color: const Color(0xffcd9566),
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                        itemCount: _managers!.length,
                        itemBuilder: (context, index) {
                          final manager = _managers![index];
                          final isLastManager = _managers!.length == 1;
                          return _ManagerCard(
                            manager: manager,
                            theme: theme,
                            isLastManager: isLastManager,
                            isDeleting: _deletingManagerId == manager.userId,
                            onDelete: () => _deleteManager(manager),
                          );
                        },
                      ),
                    ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({
    required this.message,
    required this.onRetry,
    required this.theme,
  });

  final String message;
  final VoidCallback onRetry;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: theme.colorScheme.error.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.error_outline_rounded,
                size: 56,
                color: theme.colorScheme.error,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Greška pri učitavanju menadžera',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
              ),
            ),
            const SizedBox(height: 24),
            AppButton(
              label: 'Pokušaj ponovo',
              icon: Icons.refresh_rounded,
              variant: AppButtonVariant.primary,
              fullWidth: false,
              onPressed: onRetry,
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyManagersState extends StatelessWidget {
  const _EmptyManagersState({required this.theme});

  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: theme.cardColor.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.people_rounded,
                size: 56,
                color: theme.colorScheme.primary.withOpacity(0.6),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Još nema menadžera',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Dodajte menadžera da biste započeli s upravljanjem ugostiteljskog objekta.',
              style: theme.textTheme.bodyMedium?.copyWith(
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _ManagerCard extends StatelessWidget {
  const _ManagerCard({
    required this.manager,
    required this.theme,
    required this.isLastManager,
    required this.isDeleting,
    required this.onDelete,
  });

  final Manager manager;
  final ThemeData theme;
  final bool isLastManager;
  final bool isDeleting;
  final VoidCallback onDelete;

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final initial = (manager.fullName?.isNotEmpty ?? false)
        ? manager.fullName![0].toUpperCase()
        : manager.email[0].toUpperCase();

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        elevation: 1,
        shadowColor:
            theme.brightness == Brightness.light ? Colors.black12 : Colors.black54,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: manager.active
                    ? theme.colorScheme.primary.withOpacity(0.08)
                    : theme.cardColor.withOpacity(0.4),
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: Text(
                  initial,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: manager.active
                        ? theme.colorScheme.primary
                        : theme.textTheme.bodySmall?.color
                            ?.withOpacity(0.7),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      manager.fullName ?? 'Bez imena',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(
                          Icons.email_outlined,
                          size: 14,
                          color: theme.textTheme.bodySmall?.color
                              ?.withOpacity(0.7),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            manager.email,
                            style: theme.textTheme.bodySmall?.copyWith(
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    if (manager.phone != null) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            Icons.phone_outlined,
                            size: 14,
                            color: theme.textTheme.bodySmall?.color
                                ?.withOpacity(0.7),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            manager.phone!,
                            style: theme.textTheme.bodySmall?.copyWith(
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 8),
                    Text(
                      'Dodano: ${_formatDate(manager.createdAt)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Chip(
                      label: Text(
                        manager.active ? 'Aktivan' : 'Neaktivan',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: manager.active
                              ? theme.colorScheme.primary
                              : theme.textTheme.bodySmall?.color
                                  ?.withOpacity(0.7),
                        ),
                      ),
                      backgroundColor: manager.active
                          ? theme.colorScheme.primary.withOpacity(0.08)
                          : theme.cardColor.withOpacity(0.4),
                      padding: EdgeInsets.zero,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
              ),
              if (isDeleting)
                const Padding(
                  padding: EdgeInsets.only(left: 8),
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              else
                PopupMenuButton<String>(
                  padding: EdgeInsets.zero,
                  icon: Icon(
                    Icons.more_vert,
                    color: theme.textTheme.bodySmall?.color?.withOpacity(0.7),
                  ),
                  onSelected: (value) {
                    if (value == 'delete') onDelete();
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem<String>(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(Icons.delete_outline, size: 20),
                          SizedBox(width: 8),
                          Text('Obriši'),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
