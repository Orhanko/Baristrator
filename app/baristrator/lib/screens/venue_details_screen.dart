import 'package:flutter/material.dart';
import '../models/venue.dart';
import '../services/admin_service.dart';
import '../widgets/admin_ui.dart';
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
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _VenueDetailCard(
              venue: widget.venue.copyWith(active: _isActive),
              theme: theme,
            ),
            if (!_isActive) ...[
              const SizedBox(height: 12),
              _InactiveNotice(theme: theme),
            ],
            const SizedBox(height: 28),
            const AdminSectionHeader(title: 'Menadžeri'),
            const SizedBox(height: 12),
            AdminActionTile(
              icon: Icons.people_rounded,
              title: 'Pregled menadžera',
              subtitle: 'Lista menadžera i uklanjanje pristupa.',
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) =>
                        ManagersListScreen(venue: widget.venue),
                  ),
                );
              },
            ),
            const SizedBox(height: 10),
            AdminActionTile(
              icon: Icons.person_add_rounded,
              title: 'Dodaj menadžera',
              subtitle: 'Kreirajte novi menadžerski račun za ovaj objekat.',
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => AddManagerScreen(venue: widget.venue),
                  ),
                );
              },
            ),
            const SizedBox(height: 28),
            const AdminSectionHeader(title: 'Pristup'),
            const SizedBox(height: 12),
            AdminActionTile(
              icon: _isActive ? Icons.lock_outline : Icons.lock_open_outlined,
              title: _isActive
                  ? 'Onemogući ugostiteljski objekat'
                  : 'Omogući ugostiteljski objekat',
              subtitle: _isActive
                  ? 'Menadžeri i zaposlenici bit će odjavljeni i gube pristup.'
                  : 'Vraća pristup menadžerima i zaposlenicima.',
              tone: _isActive
                  ? AdminActionTone.warning
                  : AdminActionTone.neutral,
              showChevron: false,
              isLoading: _isUpdatingStatus,
              onTap: _isDeletingVenue ? null : _toggleVenueActive,
            ),
            const SizedBox(height: 28),
            AdminSectionHeader(
              title: 'Opasne akcije',
              color: theme.colorScheme.error,
            ),
            const SizedBox(height: 8),
            Text(
              'Brisanje trajno uklanja objekat sa svim menadžerima, '
              'zaposlenicima, smjenama i lagerom. Ovo se ne može poništiti.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: adminMutedColor(theme),
                height: 1.4,
              ),
            ),
            const SizedBox(height: 14),
            AppButton(
              label: 'Obriši ugostiteljski objekat',
              icon: Icons.delete_forever_rounded,
              variant: AppButtonVariant.destructive,
              onPressed:
                  _isDeletingVenue || _isUpdatingStatus ? null : _deleteVenue,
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
    final hasLocation = (venue.address?.isNotEmpty ?? false) ||
        (venue.city?.isNotEmpty ?? false) ||
        (venue.country?.isNotEmpty ?? false);

    return AdminCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AdminAvatar(source: venue.name, muted: !venue.active),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      venue.name,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    AdminStatusPill(active: venue.active),
                  ],
                ),
              ),
            ],
          ),
          if (hasLocation) ...[
            const SizedBox(height: 18),
            Divider(height: 1, color: theme.dividerColor),
            const SizedBox(height: 10),
            if (venue.address != null && venue.address!.isNotEmpty)
              AdminInfoRow(
                label: 'Adresa',
                value: venue.address!,
                icon: Icons.location_on_rounded,
              ),
            if (venue.city != null && venue.city!.isNotEmpty)
              AdminInfoRow(
                label: 'Grad',
                value: venue.city!,
                icon: Icons.location_city_rounded,
              ),
            if (venue.country != null && venue.country!.isNotEmpty)
              AdminInfoRow(
                label: 'Država',
                value: venue.country!,
                icon: Icons.public_rounded,
              ),
          ],
        ],
      ),
    );
  }
}

/// Reads before the actions: says why the venue is dark right now.
class _InactiveNotice extends StatelessWidget {
  const _InactiveNotice({required this.theme});

  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final color = adminWarningColor(theme);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.lock_outline, size: 20, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Objekat je onemogućen. Menadžeri i zaposlenici trenutno nemaju '
              'pristup aplikaciji.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
