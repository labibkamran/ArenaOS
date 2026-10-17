// Fixtures tab: league picker and the fixture list with loading, empty, cached and error states
import 'package:flutter/material.dart';

import '../../components/fixtures/leaguePicker.dart';
import '../../components/fixtures/matchCard.dart';
import '../../components/shared/messageView.dart';
import '../../components/shared/noticeBanner.dart';
import '../../state/appScope.dart';
import '../match/matchScreen.dart';

class FixturesScreen extends StatelessWidget {
  const FixturesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final deps = AppScope.of(context);
    final league = deps.league;
    return ListenableBuilder(
      listenable: league,
      builder: (context, _) {
        final leagues = deps.auth.home?.leagues ?? const [];
        return RefreshIndicator(
          onRefresh: league.refresh,
          child: ListView(
            children: [
              LeaguePicker(leagues: leagues, selectedId: league.leagueId, onChanged: league.select),
              if (league.fromCache) const NoticeBanner(message: 'You are offline. Showing fixtures saved on this device.'),
              if (league.errorMessage != null)
                MessageView(icon: Icons.wifi_off, title: 'Could not load fixtures', message: league.errorMessage, actionLabel: 'Retry', onAction: league.refresh)
              else if (league.isLoading && league.fixtures.isEmpty)
                const Padding(padding: EdgeInsets.only(top: 48), child: MessageView.loading(title: 'Loading fixtures…'))
              else if (league.fixtures.isEmpty)
                const MessageView(icon: Icons.event_busy, title: 'No matches yet', message: 'Fixtures appear here once the organizer schedules them.')
              else
                for (final match in league.fixtures)
                  MatchCard(
                    match: match,
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => MatchScreen(matchId: match.matchId))),
                  ),
              const SizedBox(height: 24),
            ],
          ),
        );
      },
    );
  }
}
