// Fixture list row: teams, score or kick-off time, venue and a textual status label
import 'package:flutter/material.dart';

import '../../models/matchModel.dart';
import '../../theme/appTheme.dart';
import '../shared/statusLabel.dart';

String formatKickoff(DateTime? time) {
  if (time == null) return 'Time to be confirmed';
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final hh = time.hour.toString().padLeft(2, '0');
  final mm = time.minute.toString().padLeft(2, '0');
  return '${time.day} ${months[time.month - 1]} · $hh:$mm';
}

StatusLabel matchStatusLabel(String status) => switch (status) {
      'in_progress' => const StatusLabel(text: 'Live', icon: Icons.sensors, color: AppColors.danger),
      'completed' => const StatusLabel(text: 'Full time', icon: Icons.flag, color: AppColors.success),
      'postponed' => const StatusLabel(text: 'Postponed', icon: Icons.update, color: AppColors.warning),
      'abandoned' => const StatusLabel(text: 'Abandoned', icon: Icons.block, color: AppColors.danger),
      'cancelled' => const StatusLabel(text: 'Cancelled', icon: Icons.cancel_outlined, color: AppColors.danger),
      _ => const StatusLabel(text: 'Upcoming', icon: Icons.schedule, color: AppColors.warning),
    };

class MatchCard extends StatelessWidget {
  const MatchCard({super.key, required this.match, required this.onTap});

  final MatchSummary match;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final showScore = !match.isUpcoming;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.radius),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  matchStatusLabel(match.status),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(formatKickoff(match.scheduledAt), style: theme.textTheme.bodySmall, textAlign: TextAlign.end),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              _teamLine(theme, match.home, showScore),
              _teamLine(theme, match.away, showScore),
              if (match.venue != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Row(children: [
                  const Icon(Icons.place_outlined, size: 16),
                  const SizedBox(width: 4),
                  Expanded(child: Text(match.venue!, style: theme.textTheme.bodySmall)),
                ]),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _teamLine(ThemeData theme, TeamScore team, bool showScore) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Expanded(child: Text(team.name, style: theme.textTheme.titleMedium, overflow: TextOverflow.ellipsis)),
            if (showScore) Text('${team.score}', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
          ],
        ),
      );
}
