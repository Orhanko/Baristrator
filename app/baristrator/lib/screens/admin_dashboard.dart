import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../bloc/auth/auth_cubit.dart';
import '../bloc/venue/venue_cubit.dart';
import '../bloc/venue/venue_state.dart';
import '../models/venue.dart';
import '../widgets/admin_ui.dart';
import '../widgets/app_button.dart';
import 'create_venue_screen.dart';
import 'venue_details_screen.dart';

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  @override
  void initState() {
    super.initState();
    context.read<VenueCubit>().loadVenues();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          'Baristrator administracija',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: IconButton(
                icon: Icon(Icons.logout),
                color: Colors.red,
                onPressed: () => context.read<AuthCubit>().logout(),
              ),
            ),
          ),
        ],
      ),
      body: BlocConsumer<VenueCubit, VenueState>(
        listener: (context, state) {
          if (state is VenueError) {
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
          if (state is VenueLoading) {
            return const Center(
              child: CircularProgressIndicator(
                color: Color(0xffcd9566),
              ),
            );
          }

          final venues = state is VenueLoaded ? state.venues : <Venue>[];

          return RefreshIndicator(
            onRefresh: () => context.read<VenueCubit>().loadVenues(),
            color: const Color(0xffcd9566),
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppButton(
                          label: 'Kreiraj novi ugostiteljski objekat',
                          icon: Icons.add_rounded,
                          variant: AppButtonVariant.success,
                          onPressed: () async {
                            final result = await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const CreateVenueScreen(),
                              ),
                            );
                            if (result == true && mounted) {
                              context.read<VenueCubit>().loadVenues();
                            }
                          },
                        ),
                        if (venues.isNotEmpty) ...[
                          const SizedBox(height: 28),
                          AdminSectionHeader(
                            title: 'Ugostiteljski objekti',
                            count: bsPlural(
                              venues.length,
                              'objekat',
                              'objekta',
                              'objekata',
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (venues.isEmpty)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: AdminMessageState(
                      icon: Icons.storefront_rounded,
                      title: 'Još nema ugostiteljskih objekata',
                      message:
                          'Kreirajte prvi ugostiteljski objekat da biste započeli s upravljanjem.',
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final venue = venues[index];
                          return _VenueCard(
                            venue: venue,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) =>
                                      VenueDetailsScreen(venue: venue),
                                ),
                              ).then((_) =>
                                  context.read<VenueCubit>().loadVenues());
                            },
                          );
                        },
                        childCount: venues.length,
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _VenueCard extends StatelessWidget {
  const _VenueCard({required this.venue, required this.onTap});

  final Venue venue;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final location = [
      if (venue.city != null && venue.city!.isNotEmpty) venue.city,
      if (venue.country != null && venue.country!.isNotEmpty) venue.country,
    ].join(', ');

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AdminCard(
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
        child: Row(
          children: [
            AdminAvatar(source: venue.name, muted: !venue.active),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    venue.name,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (location.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      location,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: adminMutedColor(theme),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const SizedBox(height: 10),
                  AdminStatusPill(active: venue.active),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              Icons.chevron_right_rounded,
              color: adminFaintColor(theme),
              size: 24,
            ),
          ],
        ),
      ),
    );
  }
}
