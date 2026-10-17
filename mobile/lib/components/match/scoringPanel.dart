// Organizer scoring controls: start/end match and one button per configured scoring event for each team
import 'package:flutter/material.dart';

import '../../theme/appTheme.dart';

class ScoringPanel extends StatelessWidget {
  const ScoringPanel({
    super.key,
    required this.status,
    required this.homeName,
    required this.awayName,
    required this.eventTypes,
    required this.onScore,
    required this.onStart,
    required this.onEnd,
  });

  final String status;
  final String homeName;
  final String awayName;
  final List<String> eventTypes;
  final void Function(bool isHome, String eventType) onScore;
  final VoidCallback onStart;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Scoring entry', style: theme.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            if (status == 'upcoming')
              FilledButton.icon(onPressed: onStart, icon: const Icon(Icons.play_arrow), label: const Text('Start match')),
            if (status == 'in_progress') ...[
              for (final (isHome, name) in [(true, homeName), (false, awayName)]) ...[
                Text(name, style: theme.textTheme.labelLarge),
                Wrap(
                  spacing: AppSpacing.sm,
                  children: [
                    for (final type in eventTypes)
                      OutlinedButton(onPressed: () => onScore(isHome, type), child: Text('+ ${type.replaceAll('_', ' ')}')),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              OutlinedButton.icon(onPressed: onEnd, icon: const Icon(Icons.flag), label: const Text('End match')),
            ],
            if (status == 'completed') const Text('This match is finished. You can still correct events in the timeline.'),
          ],
        ),
      ),
    );
  }
}
