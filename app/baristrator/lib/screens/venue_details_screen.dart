import 'package:flutter/material.dart';
import '../models/venue.dart';
import '../services/admin_service.dart';
import '../widgets/app_button.dart';
import 'add_manager_screen.dart';
import 'managers_list_screen.dart';

class VenueDetailsScreen extends StatefulWidget {
  final Venue venue;

  const VenueDetailsScreen({super.key, required this.venue});

  @override
  State<VenueDetailsScreen> createState() => _VenueDetailsScreenState();
}

class _VenueDetailsScreenState extends State<VenueDetailsScreen> {
  final AdminService _adminService = AdminService();
  bool _isUpdatingStatus = false;
  bool _isDeletingVenue = false;
  late bool _isActive;

  @override
  void initState() {
    super.initState();
    _isActive = widget.venue.active;
  }

  Future<void> _toggleVenueActive() async {
    final newActive = !_isActive;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: Theme.of(context).cardColor,
          title: Text(newActive ? 'Omogući ugostiteljski objekat' : 'Onemogući ugostiteljski objekat'),
          content: Text(
            newActive
                ? 'Da li ste sigurni da želite ponovo omogućiti korištenje ovog ugostiteljskog objekta za sve korisnike?'
                : 'Da li ste sigurni da želite onemogućiti korištenje ovog ugostiteljskog objekta za sve korisnike? Svi prijavljeni korisnici (menadžeri i zaposleni) trebaju biti odjavljeni i više neće imati pristup.',
          ),
          actions: [
            AppButton(
              onPressed: () => Navigator.of(context).pop(false),
              label: 'Otkaži',
              variant: AppButtonVariant.cancel,
              fullWidth: true,
            ),
            const SizedBox(height: 12),
            AppButton(
              onPressed: () => Navigator.of(context).pop(true),
              label: newActive ? 'Omogući' : 'Onemogući',
              variant: newActive ? AppButtonVariant.success : AppButtonVariant.destructive,
              fullWidth: true,)
          ],
        );
      },
    );

    if (confirm != true) return;

    setState(() {
      _isUpdatingStatus = true;
    });

    try {
      await _adminService.setVenueActive(
        venueId: widget.venue.id,
        active: newActive,
      );

      setState(() {
        _isActive = newActive;
        _isUpdatingStatus = false;
      });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            newActive
                ? 'ugostiteljski objekat je ponovo omogućen za korištenje.'
                : 'ugostiteljski objekat je onemogućen. Korisnici više nemaju pristup ovom lokalu.',
          ),
          backgroundColor: newActive ? Colors.green.shade600 : Colors.red.shade600,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      setState(() {
        _isUpdatingStatus = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Greška pri izmjeni statusa ugostiteljskog objekta: $e'),
          backgroundColor: Colors.red.shade600,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _deleteVenue() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: Theme.of(context).cardColor,
          title: const Text('Obriši ugostiteljski objekat'),
          content: const Text(
            'Ova akcija je trajna. Bit će obrisan cijeli ugostiteljski objekat sa svim podacima '
            '(menadžeri, zaposlenici, smjene, lager, logovi...). '
            'Svi korisnici će biti odjavljeni i izgubit će pristup. '
            'Da li ste sigurni da želite nastaviti?',
          ),
          actions: [
            AppButton(
              onPressed: () => Navigator.of(context).pop(false),
              label: 'Otkaži',
              variant: AppButtonVariant.cancel,
              fullWidth: true,
            ),
            const SizedBox(height: 12),
            AppButton(
              onPressed: () => Navigator.of(context).pop(true),
              label: 'Obriši ugostiteljski objekat',
              variant: AppButtonVariant.destructive,
              fullWidth: true,
            ),
          ],
        );
      },
    );

    if (confirm != true) return;

    setState(() {
      _isDeletingVenue = true;
    });

    try {
      await _adminService.deleteVenue(widget.venue.id);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('ugostiteljski objekat "${widget.venue.name}" je trajno obrisan.'),
          backgroundColor: Colors.red.shade600,
          behavior: SnackBarBehavior.floating,
        ),
      );

      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isDeletingVenue = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Greška pri brisanju ugostiteljskog objekta: $e'),
          backgroundColor: Colors.red.shade600,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          widget.venue.name,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _VenueDetailCard(
              venue: widget.venue.copyWith(active: _isActive),
              theme: theme,
            ),
            const SizedBox(height: 24),
            Text(
              'Akcije',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            AppButton(
              label: 'Pregled menadžera',
              icon: Icons.people_rounded,
              variant: AppButtonVariant.primary,
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) =>
                        ManagersListScreen(venue: widget.venue),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            AppButton(
              label: 'Dodaj menadžera',
              icon: Icons.person_add_rounded,
              variant: AppButtonVariant.success,
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => AddManagerScreen(venue: widget.venue),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            AppButton(
              label: _isActive ? 'Onemogući ugostiteljski objekat' : 'Omogući ugostiteljski objekat',
              icon: _isActive ? Icons.lock_outline : Icons.lock_open_outlined,
              variant: _isActive
                  ? AppButtonVariant.destructive
                  : AppButtonVariant.outlined,
              onPressed:
                  _isUpdatingStatus || _isDeletingVenue ? null : _toggleVenueActive,
              isLoading: _isUpdatingStatus,
            ),
            const SizedBox(height: 24),
            Divider(color: Colors.red.shade100, height: 1),
            const SizedBox(height: 12),
            Text(
              'Opasne akcije',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: Colors.red.shade700,
              ),
            ),
            const SizedBox(height: 12),
            AppButton(
              label: 'Obriši ugostiteljski objekat',
              icon: Icons.delete_forever_rounded,
              variant: AppButtonVariant.destructive,
              onPressed: _isDeletingVenue ? null : _deleteVenue,
              isLoading: _isDeletingVenue,
            ),
          ],
        ),
      ),
    );
  }
}

class _VenueDetailCard extends StatelessWidget {
  const _VenueDetailCard({
    required this.venue,
    required this.theme,
  });

  final Venue venue;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: theme.cardColor,
      borderRadius: BorderRadius.circular(12),
      elevation: 1,
      shadowColor:
          theme.brightness == Brightness.light ? Colors.black12 : Colors.black54,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    venue.name.isNotEmpty
                        ? venue.name[0].toUpperCase()
                        : '?',
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: theme.colorScheme.primary,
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
                        venue.name,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Chip(
                        label: Text(
                          venue.active ? 'Aktivan' : 'Neaktivan',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: venue.active
                                ? theme.colorScheme.primary
                                : theme.textTheme.bodySmall?.color
                                    ?.withOpacity(0.7),
                          ),
                        ),
                        backgroundColor: venue.active
                            ? theme.colorScheme.primary.withOpacity(0.08)
                            : theme.cardColor.withOpacity(0.4),
                        padding: EdgeInsets.zero,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            const Divider(height: 1),
            const SizedBox(height: 16),
            _DetailRow(
              label: 'Naziv',
              value: venue.name,
              icon: Icons.store_rounded,
              theme: theme,
            ),
            if (venue.address != null && venue.address!.isNotEmpty)
              _DetailRow(
                label: 'Adresa',
                value: venue.address!,
                icon: Icons.location_on_rounded,
                theme: theme,
              ),
            if (venue.city != null && venue.city!.isNotEmpty)
              _DetailRow(
                label: 'Grad',
                value: venue.city!,
                icon: Icons.location_city_rounded,
                theme: theme,
              ),
            if (venue.country != null && venue.country!.isNotEmpty)
              _DetailRow(
                label: 'Država',
                value: venue.country!,
                icon: Icons.public_rounded,
                theme: theme,
              ),
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    required this.icon,
    required this.theme,
  });

  final String label;
  final String value;
  final IconData icon;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: Colors.grey.shade500),
          const SizedBox(width: 12),
          SizedBox(
            width: 88,
            child: Text(
              '$label:',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: Colors.grey.shade800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
