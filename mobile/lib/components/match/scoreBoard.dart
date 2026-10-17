// Prominent live scoreboard with team names, score, status and live-connection indicator
import 'package:flutter/material.dart';

import '../../models/matchModel.dart';
import '../../theme/appTheme.dart';
import '../fixtures/matchCard.dart';

class ScoreBoard extends StatelessWidget {
  const ScoreBoard({super.key, required this.match, required this.isLiveConnected});

  final MatchSummary match;
  final bool isLiveConnected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scoreStyle = theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.bold, color: theme.colorScheme.onPrimaryContainer);
    return Semantics(
      label: '${match.home.name} ${match.home.score}, ${match.away.name} ${match.away.score}',
      child: Card(
        color: theme.colorScheme.primaryContainer,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  matchStatusLabel(match.status),
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(isLiveConnected ? Icons.bolt : Icons.bolt_outlined, size: 18, color: theme.colorScheme.onPrimaryContainer),
                    Text(isLiveConnected ? 'Live updates on' : 'Live updates paused',
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onPrimaryContainer)),
                  ]),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(child: _team(theme, match.home.name, TextAlign.start)),
                  Text('${match.home.score} – ${match.away.score}', style: scoreStyle),
                  Expanded(child: _team(theme, match.away.name, TextAlign.end)),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(formatKickoff(match.scheduledAt) + (match.venue == null ? '' : ' · ${match.venue}'),
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onPrimaryContainer), textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }

  Widget _team(ThemeData theme, String name, TextAlign align) => Text(
        name,
        textAlign: align,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.titleMedium?.copyWith(color: theme.colorScheme.onPrimaryContainer),
      );
}
