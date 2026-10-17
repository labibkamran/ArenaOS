// Standings tab: league picker, points table with qualification status and a legend
import 'package:flutter/material.dart';

import '../../components/fixtures/leaguePicker.dart';
import '../../components/shared/messageView.dart';
import '../../components/shared/noticeBanner.dart';
import '../../components/standings/standingsTable.dart';
import '../../state/appScope.dart';
import '../../theme/appTheme.dart';

class StandingsScreen extends StatelessWidget {
  const StandingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final deps = AppScope.of(context);
    final league = deps.league;
    return ListenableBuilder(
      listenable: league,
      builder: (context, _) {
        final standings = league.standings;
        final hasRows = standings != null && standings.rows.isNotEmpty;
        return RefreshIndicator(
          onRefresh: league.refresh,
          child: ListView(
            children: [
              LeaguePicker(leagues: deps.auth.home?.leagues ?? const [], selectedId: league.leagueId, onChanged: league.select),
              if (league.fromCache) const NoticeBanner(message: 'You are offline. Showing the table saved on this device.'),
              if (league.errorMessage != null)
                MessageView(icon: Icons.wifi_off, title: 'Could not load standings', message: league.errorMessage, actionLabel: 'Retry', onAction: league.refresh)
              else if (league.isLoading && standings == null)
                const Padding(padding: EdgeInsets.only(top: 48), child: MessageView.loading(title: 'Loading standings…'))
              else if (!hasRows)
                const MessageView(icon: Icons.leaderboard_outlined, title: 'No table yet', message: 'The table appears after teams are registered.')
              else ...[
                StandingsTable(standings: standings),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Text(
                    'Top ${standings.qualificationSpots} qualify for the playoffs. Ties are broken by head-to-head, '
                    'goal difference, goals scored, fair play, then drawing of lots.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
