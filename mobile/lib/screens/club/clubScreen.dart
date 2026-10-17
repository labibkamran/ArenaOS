// Club profile screen and the Club tab (own club for managers/players, club directory for others)
import 'package:flutter/material.dart';

import '../../components/shared/profileHeader.dart';
import '../../components/shared/screenHeader.dart';

import '../../components/shared/statTile.dart';

import '../../components/shared/sectionCard.dart';

import '../../components/layout/auroraCanvas.dart';

import '../../components/club/clubInfoCard.dart';
import '../../components/club/rosterList.dart';
import '../../components/layout/appTopBar.dart';
import '../../components/shared/messageView.dart';
import '../../components/shared/noticeBanner.dart';
import '../../models/userModel.dart';
import '../../state/appScope.dart';
import '../../state/club/clubController.dart';
import '../../theme/appTheme.dart';
import '../roster/rosterActionScreen.dart';

class ClubTab extends StatelessWidget {
  const ClubTab({super.key, required this.user});

  final SessionUser user;

  @override
  Widget build(BuildContext context) {
    final clubId = user.clubId;
    if (clubId != null) {
      return ClubProfileView(key: ValueKey(clubId), clubId: clubId);
    }
    final clubs = AppScope.of(context).auth.home?.clubs ?? const [];
    if (clubs.isEmpty) {
      return const MessageView(
        icon: Icons.groups_outlined,
        title: 'No clubs yet',
      );
    }
    return AuroraCanvas(
      child: ListView(
        padding: const EdgeInsets.only(bottom: AppSpacing.xl),
        children: [
          const ScreenHeader(title: 'Clubs', subtitle: 'Profiles, staff and rosters in your organisation'),
          for (final club in clubs)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 6),
              decoration: AppGlass.card(),
              clipBehavior: Clip.antiAlias,
              child: Material(
                type: MaterialType.transparency,
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 6),
                  leading: CircleAvatar(
                    radius: 24,
                    backgroundColor: AppColors.night,
                    child: Text(
                      club.name.split(' ').where((part) => part.isNotEmpty).take(2).map((part) => part[0]).join().toUpperCase(),
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                    ),
                  ),
                  title: Text(club.name, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
                  subtitle: const Text('View profile and roster', style: TextStyle(color: AppColors.inkSoft)),
                  trailing: const Icon(Icons.chevron_right, color: AppColors.ink),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ClubScreen(clubId: club.id))),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class ClubScreen extends StatelessWidget {
  const ClubScreen({super.key, required this.clubId});

  final String clubId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppTopBar(title: 'Club profile'),
      body: ClubProfileView(clubId: clubId),
    );
  }
}

class ClubProfileView extends StatefulWidget {
  const ClubProfileView({super.key, required this.clubId});

  final String clubId;

  @override
  State<ClubProfileView> createState() => _ClubProfileViewState();
}

class _ClubProfileViewState extends State<ClubProfileView> {
  ClubController? _controller;

  bool get _canManage {
    final user = AppScope.of(context).auth.user!;
    return user.role == 'super_admin' ||
        (user.role == 'club_manager' && user.clubId == widget.clubId);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller ??= AppScope.of(context).clubController(widget.clubId)
      ..load(withRosterOptions: _canManage);
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller!;
    return AuroraCanvas(
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final club = controller.profile;
          if (club == null) {
            return controller.isLoading
                ? const MessageView.loading(title: 'Loading club…')
                : MessageView(
                    icon: Icons.wifi_off,
                    title: 'Club unavailable',
                    message: controller.errorMessage,
                    actionLabel: 'Retry',
                    onAction: () =>
                        controller.load(withRosterOptions: _canManage),
                  );
          }
          final onLoan = club.roster.where((member) => member.isOnLoan).length;
          final lastSeason = club.history.isEmpty ? null : club.history.last;
          return RefreshIndicator(
            onRefresh: () => controller.load(withRosterOptions: _canManage),
            child: ListView(
              padding: const EdgeInsets.only(bottom: AppSpacing.xl),
              children: [
                if (_canManage) ...[
                ScreenHeader(
                  title: club.name,
                  subtitle: '${club.roster.length} players · $onLoan on loan · ${club.venueName}',
                  trailing: const Icon(Icons.shield, color: AppColors.night, size: 32),
                ),
                if (controller.fromCache)
                  const NoticeBanner(
                    message: 'You are offline. Showing the club profile saved on this phone.',
                  ),
                SectionCard(
                  title: _canManage ? 'Manage roster · ${club.roster.length} players' : 'Active roster (${club.roster.length})',
                  subtitle: _canManage
                      ? 'Tap Manage on a player to transfer, loan or release them.'
                      : 'Players registered for this season.',
                  leading: const Icon(Icons.groups_outlined),
                  child: RosterList(
                    selfPlayerId: AppScope.of(context).auth.user?.playerId,
                    members: club.roster,
                    canManage: _canManage,
                    onManage: (member) => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => RosterActionScreen(
                          controller: controller,
                          member: member,
                        ),
                      ),
                    ),
                  ),
                ),
                StatGrid(
                  tiles: [
                    StatTile(
                      label: 'Players',
                      value: '${club.roster.length}',
                      icon: Icons.groups_outlined,
                      caption: 'on the active roster',
                      visual: StripedProgress(
                        fraction: (club.roster.length / 25).clamp(0, 1),
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                    StatTile(
                      label: 'Staff',
                      value: '${club.staff.length}',
                      icon: Icons.badge_outlined,
                      caption: club.staff.isEmpty
                          ? 'none listed'
                          : club.staff.map((member) => member.role).join(', '),
                      visual: const SizedBox.shrink(),
                    ),
                    StatTile(
                      label: 'Last season',
                      value: lastSeason == null ? '–' : '${lastSeason.won}W',
                      icon: Icons.history,
                      caption: lastSeason == null
                          ? 'no history yet'
                          : '${lastSeason.season}: D${lastSeason.drawn} L${lastSeason.lost}',
                      visual: StripedProgress(
                        fraction: lastSeason == null || lastSeason.played == 0
                            ? 0
                            : lastSeason.won / lastSeason.played,
                        color: AppColors.success,
                      ),
                    ),
                    StatTile(
                      label: 'On loan',
                      value: '$onLoan',
                      icon: Icons.swap_horiz,
                      caption: 'players borrowed in',
                      visual: const SizedBox.shrink(),
                    ),
                  ],
                ),
                ClubInfoCard(club: club),
                ] else ...[
                ProfileHeader(
                name: club.name,
                subtitle: 'Club profile',
                chips: [(Icons.stadium_outlined, club.venueName), for (final entry in club.social.entries) (Icons.alternate_email, entry.value)],
              ),
                if (controller.fromCache)
                  const NoticeBanner(
                    message: 'You are offline. Showing the club profile saved on this phone.',
                  ),
                StatGrid(
                  tiles: [
                    StatTile(
                      label: 'Players',
                      value: '${club.roster.length}',
                      icon: Icons.groups_outlined,
                      caption: 'on the active roster',
                      visual: StripedProgress(
                        fraction: (club.roster.length / 25).clamp(0, 1),
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                    StatTile(
                      label: 'Staff',
                      value: '${club.staff.length}',
                      icon: Icons.badge_outlined,
                      caption: club.staff.isEmpty
                          ? 'none listed'
                          : club.staff.map((member) => member.role).join(', '),
                      visual: const SizedBox.shrink(),
                    ),
                    StatTile(
                      label: 'Last season',
                      value: lastSeason == null ? '–' : '${lastSeason.won}W',
                      icon: Icons.history,
                      caption: lastSeason == null
                          ? 'no history yet'
                          : '${lastSeason.season}: D${lastSeason.drawn} L${lastSeason.lost}',
                      visual: StripedProgress(
                        fraction: lastSeason == null || lastSeason.played == 0
                            ? 0
                            : lastSeason.won / lastSeason.played,
                        color: AppColors.success,
                      ),
                    ),
                    StatTile(
                      label: 'On loan',
                      value: '$onLoan',
                      icon: Icons.swap_horiz,
                      caption: 'players borrowed in',
                      visual: const SizedBox.shrink(),
                    ),
                  ],
                ),
                ClubInfoCard(club: club),
                SectionCard(
                  title: _canManage ? 'Manage roster · ${club.roster.length} players' : 'Active roster (${club.roster.length})',
                  subtitle: _canManage
                      ? 'Tap Manage on a player to transfer, loan or release them.'
                      : 'Players registered for this season.',
                  leading: const Icon(Icons.groups_outlined),
                  child: RosterList(
                    selfPlayerId: AppScope.of(context).auth.user?.playerId,
                    members: club.roster,
                    canManage: _canManage,
                    onManage: (member) => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => RosterActionScreen(
                          controller: controller,
                          member: member,
                        ),
                      ),
                    ),
                  ),
                ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

