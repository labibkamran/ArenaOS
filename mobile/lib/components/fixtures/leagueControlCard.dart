// Organizer control card: live matches needing scoring, next kick-off and attention counts with direct actions
import 'package:flutter/material.dart';

import '../../models/matchModel.dart';
import '../../theme/appTheme.dart';
import 'matchCard.dart';

class LeagueControlCard extends StatelessWidget {
  const LeagueControlCard({
    super.key,
    required this.live,
    required this.next,
    required this.postponedCount,
    required this.onOpen,
  });

  final List<MatchSummary> live;
  final MatchSummary? next;
  final int postponedCount;
  final ValueChanged<MatchSummary> onOpen;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final liveMatch = live.firstOrNull;
    final upcoming = next;
    Widget line(IconData icon, Color color, String text) => Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: Text(text, style: textTheme.bodyMedium?.copyWith(color: AppColors.ink, fontWeight: FontWeight.w600))),
          ]),
        );
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: AppGlass.card(),
      child: Theme(
        data: AppGlass.content(Theme.of(context)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Icon(Icons.sports, color: AppColors.ink),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: Text('Your league today', style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800, color: AppColors.ink))),
          ]),
          const SizedBox(height: AppSpacing.sm),
          line(
            Icons.sensors,
            live.isEmpty ? AppColors.muted : AppColors.danger,
            live.isEmpty ? 'No match in play right now' : '${live.length} live — ${liveMatch!.home.name} vs ${liveMatch.away.name}',
          ),
          line(
            Icons.schedule,
            AppColors.warning,
            upcoming == null ? 'No upcoming kick-off' : 'Next: ${upcoming.home.name} vs ${upcoming.away.name} · ${formatKickoff(upcoming.scheduledAt)}',
          ),
          if (postponedCount > 0) line(Icons.update, AppColors.warning, '$postponedCount postponed — open to reschedule'),
          const SizedBox(height: AppSpacing.sm),
          if (liveMatch != null)
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: AppColors.danger, minimumSize: const Size.fromHeight(52)),
              onPressed: () => onOpen(liveMatch),
              icon: const Icon(Icons.scoreboard_outlined),
              label: const Text('Score live match'),
            )
          else if (upcoming != null)
            OutlinedButton.icon(
              onPressed: () => onOpen(upcoming),
              icon: const Icon(Icons.play_arrow),
              label: const Text('Open next match to start it'),
            ),
        ]),
      ),
    );
  }
}
