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
    required this.onStatusAction,
  });

  final String status;
  final String homeName;
  final String awayName;
  final List<String> eventTypes;
  final void Function(bool isHome, String eventType) onScore;
  final VoidCallback onStart;
  final VoidCallback onEnd;
  final ValueChanged<String> onStatusAction;

  static const _statusActions = {
    'upcoming': [('match_postpone', 'Postpone', Icons.update), ('match_cancel', 'Cancel', Icons.cancel_outlined)],
    'in_progress': [('match_postpone', 'Postpone', Icons.update), ('match_abandon', 'Abandon', Icons.block)],
    'postponed': [('match_reschedule', 'Reschedule', Icons.event), ('match_cancel', 'Cancel', Icons.cancel_outlined)],
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (status == 'upcoming')
              FilledButton.icon(onPressed: onStart, icon: const Icon(Icons.play_arrow), label: const Text('Start match')),
            if (status == 'in_progress') ...[
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (final (isHome, name) in [(true, homeName), (false, awayName)])
                  Expanded(
                    child: Container(
                      margin: EdgeInsets.only(right: isHome ? AppSpacing.sm / 2 : 0, left: isHome ? 0 : AppSpacing.sm / 2),
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                        border: Border.all(color: Colors.white),
                      ),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Text(isHome ? 'HOME' : 'AWAY', style: theme.textTheme.labelSmall?.copyWith(color: AppColors.inkSoft, fontWeight: FontWeight.w800)),
                        Text(name, maxLines: 2, style: theme.textTheme.titleSmall?.copyWith(color: AppColors.ink, fontWeight: FontWeight.w800)),
                        const SizedBox(height: AppSpacing.sm),
                        for (final type in eventTypes) ...[
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.night,
                              minimumSize: const Size.fromHeight(AppSpacing.minTouch),
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                            ),
                            onPressed: () => onScore(isHome, type),
                            child: Text('+ ${type.replaceAll('_', ' ')}', maxLines: 1, overflow: TextOverflow.ellipsis),
                          ),
                          const SizedBox(height: 6),
                        ],
                      ]),
                    ),
                  ),
              ]),
              const SizedBox(height: AppSpacing.md),
              OutlinedButton.icon(onPressed: onEnd, icon: const Icon(Icons.flag), label: const Text('End match')),
            ],
            if (status == 'completed') const Text('This match is finished. You can still correct events in the timeline.'),
            if (status == 'abandoned' || status == 'cancelled') Text('This match is $status. No further changes are possible.'),
            if (_statusActions[status] != null) ...[
              const Divider(height: AppSpacing.lg),
              Text('Match status', style: theme.textTheme.labelLarge),
              Wrap(
                spacing: AppSpacing.sm,
                children: [
                  for (final (type, label, icon) in _statusActions[status]!)
                    OutlinedButton.icon(onPressed: () => onStatusAction(type), icon: Icon(icon), label: Text(label)),
                ],
              ),
            ],
          ],
        ),
    );
  }
}
