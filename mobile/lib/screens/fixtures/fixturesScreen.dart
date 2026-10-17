// Fixtures tab: photo hero with filters, team search, bento stats, featured live/next match and the schedule card
import 'package:flutter/material.dart';

import '../../components/fixtures/featuredMatchCard.dart';
import '../../components/fixtures/leagueHero.dart';
import '../../components/fixtures/matchCard.dart';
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
import '../match/matchScreen.dart';

class FixturesScreen extends StatelessWidget {
  const FixturesScreen({super.key});

  void _open(BuildContext context, MatchSummary match) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => MatchScreen(matchId: match.matchId)));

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
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
                    child: _StatGrid(league: league),
                  ),
                  if (featured != null) FeaturedMatchCard(match: featured, onTap: () => _open(context, featured)),
                  SectionCard(
                    title: 'Schedule',
                    subtitle: visible.isEmpty ? 'No matches match this filter.' : 'Tap a match for the live score and timeline.',
                    child: Column(children: [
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
    return Column(children: [
      SizedBox(height: 168, child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(child: tiles[0]),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: tiles[1]),
      ])),
      const SizedBox(height: AppSpacing.sm),
      SizedBox(height: 168, child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(child: tiles[2]),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: tiles[3]),
      ])),
    ]);
  }
}
