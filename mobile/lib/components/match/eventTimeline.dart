// Vertical event timeline in log order (newest first); corrected events are struck through, correctable ones offer "Correct"
import 'package:flutter/material.dart';

import '../../models/matchModel.dart';
import '../../theme/appTheme.dart';

class EventTimeline extends StatelessWidget {
  const EventTimeline({super.key, required this.events, required this.teamName, required this.canCorrect, required this.onCorrect});

  final List<MatchEvent> events;
  final String Function(String teamId) teamName;
  final bool canCorrect;
  final ValueChanged<MatchEvent> onCorrect;

  String describe(MatchEvent event) {
    final team = event.payload['team_id'] is String ? teamName(event.payload['team_id'] as String) : null;
    return switch (event.type) {
      'match_init' => 'Match created',
      'match_start' => 'Kick-off',
      'match_end' => 'Full time',
      'score' => '${(event.payload['event_type'] as String).replaceAll('_', ' ')} — $team',
      'discipline' => 'Discipline ${event.payload['points']} — $team',
      'tiebreak_winner' => 'Tie-break won by $team',
      'compensation' => 'Correction: ${event.payload['reason']}',
      'match_postpone' => 'Postponed: ${event.payload['reason'] ?? ''}',
      'match_abandon' => 'Abandoned: ${event.payload['reason'] ?? ''}',
      'match_cancel' => 'Cancelled',
      'match_reschedule' => 'Rescheduled',
      _ => event.type,
    };
  }

  IconData iconFor(MatchEvent event) => switch (event.type) {
        'score' => Icons.sports_score,
        'match_start' => Icons.play_arrow,
        'match_end' => Icons.flag,
        'compensation' => Icons.undo,
        'discipline' => Icons.style,
        _ => Icons.circle,
      };

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final brand = Theme.of(context).colorScheme.primary;
    if (events.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Text('No events yet. The timeline fills in once the match starts.', style: textTheme.bodyMedium),
      );
    }
    final ordered = events.reversed.toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.sm, AppSpacing.sm),
      child: Column(
        children: [
          for (var i = 0; i < ordered.length; i++)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 32,
                    child: Column(children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: ordered[i].compensated ? AppColors.cardMuted : brand.withValues(alpha: 0.12),
                        ),
                        child: Icon(iconFor(ordered[i]), size: 16, color: ordered[i].compensated ? AppColors.muted : brand),
                      ),
                      if (i < ordered.length - 1) Expanded(child: Container(width: 2, color: AppColors.divider)),
                    ]),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md, top: 3),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            describe(ordered[i]),
                            style: textTheme.titleSmall?.copyWith(
                              decoration: ordered[i].compensated ? TextDecoration.lineThrough : null,
                              color: ordered[i].compensated ? AppColors.muted : AppColors.ink,
                            ),
                          ),
                          Text(
                            ordered[i].compensated ? 'Event ${ordered[i].sequence} · corrected, no longer counts' : 'Event ${ordered[i].sequence}',
                            style: textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (canCorrect && ordered[i].canBeCorrected)
                    Align(alignment: Alignment.topCenter, child: TextButton(onPressed: () => onCorrect(ordered[i]), child: const Text('Correct'))),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
