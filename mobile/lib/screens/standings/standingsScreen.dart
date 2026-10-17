// Standings tab: league hero, leader card, glass standings table with playoff line and tie-break explanation
import 'package:flutter/material.dart';

import '../../components/fixtures/leagueHero.dart';
import '../../components/layout/auroraCanvas.dart';
import '../../components/shared/emptyState.dart';
import '../../components/shared/messageView.dart';
import '../../components/shared/noticeBanner.dart';
import '../../components/shared/screenHeader.dart';
import '../../components/shared/sectionCard.dart';
import '../../components/shared/statTile.dart';
import '../../components/standings/podium.dart';
import '../../components/standings/standingsTable.dart';
import '../../models/standingsModel.dart';
import '../../state/appScope.dart';
import '../../theme/appTheme.dart';

class StandingsScreen extends StatelessWidget {
  const StandingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final deps = AppScope.of(context);
    final league = deps.league;
    return AuroraCanvas(
      child: ListenableBuilder(
        listenable: league,
        builder: (context, _) {
          final leagues = deps.auth.home?.leagues ?? const [];
          final leagueName = leagues.where((item) => item.id == league.leagueId).map((item) => item.name).firstOrNull ?? 'Standings';
          final standings = league.standings;
          final hasRows = standings != null && standings.rows.isNotEmpty;
          return RefreshIndicator(
            onRefresh: league.refresh,
            child: ListView(
              padding: const EdgeInsets.only(bottom: AppSpacing.xl),
              children: [
                ScreenHeader(
                  title: leagueName,
                  subtitle: hasRows ? 'Top ${standings.qualificationSpots} reach the playoffs' : 'League table',
                  trailing: LeagueSwitcher(leagues: leagues, selectedId: league.leagueId, onChanged: league.select),
                ),
                if (league.fromCache) const NoticeBanner(message: 'You are offline. Showing the table saved on this phone.'),
                if (league.errorMessage != null)
                  MessageView(icon: Icons.wifi_off, title: 'Could not load standings', message: league.errorMessage, actionLabel: 'Retry', onAction: league.refresh)
                else if (league.isLoading && standings == null)
                  const Padding(padding: EdgeInsets.only(top: 48), child: MessageView.loading(title: 'Loading standings…'))
                else if (!hasRows)
                  EmptyState(
                    icon: Icons.leaderboard_outlined,
                    title: 'No table yet',
                    message: 'The table appears once teams are registered and matches are played.',
                    actionLabel: 'Refresh',
                    onAction: league.refresh,
                  )
                else ...[
                  Podium(standings: standings),
                  _StandingsStats(standings: standings, totalFixtures: league.fixtures.length),
                  SectionCard(
                    title: 'League table',
                    subtitle: 'Points first, then the tie-breakers below.',
                    leading: const Icon(Icons.leaderboard_outlined),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      if (deps.auth.user?.clubId != null)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, 0),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: FilterChip(
                              avatar: Icon(league.standingsClubOnly ? Icons.check : Icons.shield_outlined, size: 18, color: league.standingsClubOnly ? Colors.white : AppColors.ink),
                              showCheckmark: false,
                              label: Text('Our club only', style: TextStyle(color: league.standingsClubOnly ? Colors.white : AppColors.ink, fontWeight: FontWeight.w700)),
                              selected: league.standingsClubOnly,
                              selectedColor: AppColors.night,
                              backgroundColor: Colors.white.withValues(alpha: 0.85),
                              side: BorderSide(color: league.standingsClubOnly ? AppColors.night : Colors.white),
                              onSelected: league.setStandingsClubOnly,
                            ),
                          ),
                        ),
                      StandingsTable(
                        standings: standings,
                        highlightTeamId: deps.auth.user?.clubId,
                        onlyHighlighted: league.standingsClubOnly && deps.auth.user?.clubId != null,
                      ),
                    ]),
                  ),
                  const SectionCard(
                    title: 'How ties are broken',
                    subtitle: 'Head-to-head points, head-to-head difference, overall difference, scored, fair play, then drawing of lots.',
                    leading: Icon(Icons.info_outline),
                    child: SizedBox(height: AppSpacing.sm),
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

class _StandingsStats extends StatelessWidget {
  const _StandingsStats({required this.standings, required this.totalFixtures});

  final Standings standings;
  final int totalFixtures;

  @override
  Widget build(BuildContext context) {
    final brand = Theme.of(context).colorScheme.primary;
    final rows = standings.rows;
    final played = rows.fold<int>(0, (sum, row) => sum + row.played) ~/ 2;
    final qualified = rows.where((row) => row.status == 'clinched').length;
    final scored = rows.fold<num>(0, (sum, row) => sum + row.scored);
    return StatGrid(tiles: [
      StatTile(
        label: 'Teams',
        value: '${rows.length}',
        icon: Icons.groups_outlined,
        caption: 'points by position',
        visual: MiniBars(values: [for (final row in rows) row.points], color: brand),
      ),
      StatTile(
        label: 'Played',
        value: '$played/$totalFixtures',
        icon: Icons.flag_outlined,
        caption: 'results counted',
        visual: StripedProgress(fraction: totalFixtures == 0 ? 0 : played / totalFixtures, color: brand),
      ),
      StatTile(
        label: 'Qualified',
        value: '$qualified/${standings.qualificationSpots}',
        icon: Icons.verified_outlined,
        caption: 'playoff places secured',
        visual: StripedProgress(fraction: standings.qualificationSpots == 0 ? 0 : qualified / standings.qualificationSpots, color: AppColors.success),
      ),
      StatTile(
        label: 'Scored',
        value: '$scored',
        icon: Icons.sports_score,
        caption: 'by all teams',
        visual: MiniBars(values: [for (final row in rows) row.scored], color: AppColors.danger),
      ),
    ]);
  }
}
