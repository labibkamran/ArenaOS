// Standings tab: league hero, leader card, glass standings table with playoff line and tie-break explanation
import 'package:flutter/material.dart';

import '../../components/fixtures/leagueHero.dart';
import '../../components/layout/auroraCanvas.dart';
import '../../components/shared/emptyState.dart';
import '../../components/shared/messageView.dart';
import '../../components/shared/noticeBanner.dart';
import '../../components/shared/sectionCard.dart';
import '../../components/standings/leaderCard.dart';
import '../../components/standings/standingsTable.dart';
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
                LeagueHero(
                  leagueName: leagueName,
                  subtitle: hasRows ? 'Top ${standings.qualificationSpots} reach the playoffs' : 'League table',
                  leagues: leagues,
                  selectedLeagueId: league.leagueId,
                  onLeagueChanged: league.select,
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
                  LeaderCard(row: standings.rows.first, name: standings.nameOf(standings.rows.first.teamId)),
                  SectionCard(
                    title: 'League table',
                    subtitle: 'Points first, then the tie-breakers below.',
                    leading: const Icon(Icons.leaderboard_outlined),
                    child: StandingsTable(standings: standings),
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
