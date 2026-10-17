// Fixtures tab: photo hero with filters, team search, bento stats, featured live/next match and the schedule card
import 'package:flutter/material.dart';

import '../../components/fixtures/featuredMatchCard.dart';
import '../../components/fixtures/leagueHero.dart';
import '../../components/fixtures/leagueControlCard.dart';
import '../../components/fixtures/matchCard.dart';
import '../../components/fixtures/yourClubCard.dart';
import '../../components/layout/auroraCanvas.dart';
import '../../components/layout/syncStatusChip.dart';
import '../../components/shared/emptyState.dart';
import '../../components/shared/messageView.dart';
import '../../components/shared/noticeBanner.dart';
import '../../components/shared/sectionCard.dart';
import '../../components/shared/statTile.dart';
import '../../models/matchModel.dart';
import '../../state/appScope.dart';
import '../../state/league/leagueController.dart';
import '../../theme/appTheme.dart';
import '../club/clubScreen.dart';
import '../match/matchScreen.dart';
import '../store/ordersScreen.dart';

class FixturesScreen extends StatelessWidget {
  const FixturesScreen({super.key});

  void _open(BuildContext context, MatchSummary match) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => MatchScreen(matchId: match.matchId)));

  Widget _yourClub(BuildContext context, LeagueController league, String clubId, bool isManager) {
    final row = league.standings?.rows.where((item) => item.teamId == clubId).firstOrNull;
    final clubName = league.standings?.nameOf(clubId) ?? 'Your club';
    final upcoming = league.fixtures
        .where((match) => match.isUpcoming && (match.home.teamId == clubId || match.away.teamId == clubId) && match.scheduledAt != null)
        .toList()
      ..sort((a, b) => a.scheduledAt!.compareTo(b.scheduledAt!));
    return YourClubCard(
      clubName: clubName,
      clubId: clubId,
      position: row?.rank,
      points: row?.points,
      nextMatch: upcoming.firstOrNull,
      shortcuts: [
        if (isManager) ...[
          ClubShortcut('Manage roster', Icons.swap_horiz, () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ClubScreen(clubId: clubId)))),
          ClubShortcut('Club orders', Icons.receipt_long, () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OrdersScreen()))),
        ] else
          ClubShortcut('View club', Icons.shield_outlined, () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ClubScreen(clubId: clubId)))),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final deps = AppScope.of(context);
    final league = deps.league;
    return AuroraCanvas(
      child: ListenableBuilder(
        listenable: league,
        builder: (context, _) {
          final leagues = deps.auth.home?.leagues ?? const [];
          final leagueName = leagues.where((item) => item.id == league.leagueId).map((item) => item.name).firstOrNull ?? 'Fixtures';
          final featured = league.liveMatches.firstOrNull ?? league.nextMatch;
          final visible = league.visibleFixtures;
          final user = deps.auth.user;
          return RefreshIndicator(
            onRefresh: league.refresh,
            child: ListView(
              padding: const EdgeInsets.only(bottom: AppSpacing.xl),
              children: [
                LeagueHero(
                  leagueName: leagueName,
                  leagues: leagues,
                  selectedLeagueId: league.leagueId,
                  onLeagueChanged: league.select,
                  subtitle: 'Fixtures, live scores and results',
                  filters: [
                    HeroFilter('All', league.fixtures.length),
                    HeroFilter('Live', league.liveMatches.length),
                    HeroFilter('Upcoming', league.upcomingCount),
                    HeroFilter('Results', league.playedCount),
                  ],
                  selectedFilter: league.filter.index,
                  onFilterChanged: (index) => league.setFilter(FixtureFilter.values[index]),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
                  child: TextField(
                    onChanged: league.setQuery,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: 'Search a team or venue',
                      labelText: 'Search fixtures',
                      prefixIcon: const Icon(Icons.search, color: AppColors.ink),
                      fillColor: Colors.white.withValues(alpha: 0.62),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppSpacing.radius),
                        borderSide: const BorderSide(color: Color(0xCCFFFFFF), width: 1.2),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppSpacing.radius),
                        borderSide: const BorderSide(color: AppColors.night, width: 2),
                      ),
                      labelStyle: const TextStyle(color: AppColors.inkSoft),
                    ),
                  ),
                ),
                if (league.fromCache) const NoticeBanner(message: 'You are offline. Showing fixtures saved on this phone.'),
                if (league.errorMessage != null)
                  MessageView(icon: Icons.wifi_off, title: 'Could not load fixtures', message: league.errorMessage, actionLabel: 'Retry', onAction: league.refresh)
                else if (league.isLoading && league.fixtures.isEmpty)
                  const Padding(padding: EdgeInsets.only(top: 48), child: MessageView.loading(title: 'Loading fixtures…'))
                else if (league.fixtures.isEmpty)
                  EmptyState(
                    icon: Icons.event_busy,
                    title: 'No matches yet',
                    message: 'Fixtures for this league appear here once the organizer schedules them.',
                    actionLabel: 'Refresh',
                    onAction: league.refresh,
                  )
                else ...[
                  if (user?.clubId != null) _yourClub(context, league, user!.clubId!, user.isClubManager),
                  if (user != null && user.isOrganizer && user.clubId == null)
                    LeagueControlCard(
                      live: league.liveMatches,
                      next: league.nextMatch,
                      postponedCount: league.fixtures.where((match) => match.status == 'postponed').length,
                      onOpen: (match) => _open(context, match),
                    ),
                  _StatGrid(league: league),
                  if (featured != null) FeaturedMatchCard(match: featured, onTap: () => _open(context, featured)),
                  SectionCard(
                    title: 'Schedule',
                    subtitle: visible.isEmpty ? 'No matches match this filter.' : 'Tap a match for the live score and timeline.',
                    child: Column(children: [
                      _ScheduleFilters(league: league, clubName: user?.clubId == null ? null : league.standings?.nameOf(user!.clubId!)),
                      if (visible.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          child: Column(children: [
                            const Icon(Icons.filter_alt_off_outlined, size: 32, color: AppColors.muted),
                            const SizedBox(height: AppSpacing.sm),
                            TextButton(
                              onPressed: () => league.setFilter(FixtureFilter.all),
                              child: const Text('Show all matches'),
                            ),
                          ]),
                        ),
                      for (var i = 0; i < visible.length; i++) ...[
                        if (i > 0) const Divider(height: 1, indent: AppSpacing.md, endIndent: AppSpacing.md),
                        MatchCard(match: visible[i], emphasize: visible[i].isLive, onTap: () => _open(context, visible[i])),
                      ],
                      const SizedBox(height: AppSpacing.sm),
                    ]),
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

class _StatGrid extends StatelessWidget {
  const _StatGrid({required this.league});

  final LeagueController league;

  @override
  Widget build(BuildContext context) {
    final total = league.fixtures.length;
    final next = league.nextMatch?.scheduledAt;
    final scoredPerMatch = [
      for (final match in league.fixtures.where((match) => !match.isUpcoming)) match.home.score + match.away.score,
    ];
    final brand = Theme.of(context).colorScheme.primary;
    final tiles = [
      StatTile(
        label: 'Played',
        value: '${league.playedCount}/$total',
        icon: Icons.flag_outlined,
        caption: 'matches completed',
        visual: StripedProgress(fraction: total == 0 ? 0 : league.playedCount / total, color: brand),
      ),
      StatTile(
        label: 'Live now',
        value: '${league.liveMatches.length}',
        icon: Icons.sensors,
        caption: league.liveMatches.isEmpty ? 'no match in play' : 'in play right now',
        visual: Row(children: [
          if (league.liveMatches.isNotEmpty)
            const StatusDot(light: Color(0xFFFF7070), deep: Color(0xFFB00000), size: 14)
          else
            const StatusDot(light: Color(0xFFE5E7EB), deep: Color(0xFF9CA3AF), size: 14),
        ]),
      ),
      StatTile(
        label: 'Upcoming',
        value: '${league.upcomingCount}',
        icon: Icons.schedule,
        caption: next == null ? 'none scheduled' : 'next on ${next.day}/${next.month}',
        visual: StripedProgress(fraction: total == 0 ? 0 : league.upcomingCount / total, color: AppColors.warning),
      ),
      StatTile(
        label: 'Scored',
        value: '${league.totalScored}',
        icon: Icons.sports_score,
        caption: 'in played games',
        visual: MiniBars(values: scoredPerMatch, color: AppColors.danger),
      ),
    ];
    return StatGrid(tiles: tiles);
  }
}

class _ScheduleFilters extends StatelessWidget {
  const _ScheduleFilters({required this.league, required this.clubName});

  final LeagueController league;
  final String? clubName;

  @override
  Widget build(BuildContext context) {
    final club = clubName;
    final ourOnly = club != null && league.query == club.toLowerCase();
    final otherQuery = league.query.isNotEmpty && !ourOnly;
    if (club == null && !otherQuery) return const SizedBox(height: AppSpacing.xs);
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.xs),
      child: Wrap(spacing: AppSpacing.sm, runSpacing: AppSpacing.sm, children: [
        if (club != null)
          FilterChip(
            avatar: Icon(ourOnly ? Icons.check : Icons.shield_outlined, size: 18, color: ourOnly ? Colors.white : AppColors.ink),
            showCheckmark: false,
            label: Text('Our matches only', style: TextStyle(color: ourOnly ? Colors.white : AppColors.ink, fontWeight: FontWeight.w700)),
            selected: ourOnly,
            selectedColor: AppColors.night,
            backgroundColor: Colors.white.withValues(alpha: 0.85),
            side: BorderSide(color: ourOnly ? AppColors.night : Colors.white),
            onSelected: (on) {
              league.setFilter(FixtureFilter.all);
              league.setQuery(on ? club : '');
            },
          ),
        if (otherQuery)
          InputChip(
            avatar: const Icon(Icons.search, size: 18, color: AppColors.ink),
            label: Text('Search: ${league.query}', style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w700)),
            backgroundColor: Colors.white.withValues(alpha: 0.85),
            deleteIcon: const Icon(Icons.close, color: AppColors.ink),
            deleteButtonTooltipMessage: 'Clear search',
            onDeleted: () => league.setQuery(''),
          ),
      ]),
    );
  }
}
