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
  const MatchCard({super.key, required this.match, required this.onTap, this.emphasize = false});

  final MatchSummary match;
  final VoidCallback onTap;
  final bool emphasize;

  static const _months = ['JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', 'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final showScore = !match.isUpcoming && match.status != 'postponed' && match.status != 'cancelled';
    final time = match.scheduledAt;
    final kickoff = time == null ? 'TBC' : '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
    return Semantics(
      button: true,
      label: '${match.home.name} versus ${match.away.name}, ${formatKickoff(time)}${showScore ? ', ${match.home.score} to ${match.away.score}' : ''}',
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 52,
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: BoxDecoration(color: const Color(0xB3FFFFFF), borderRadius: BorderRadius.circular(AppSpacing.radiusSm), border: Border.all(color: Colors.white)),
                child: Column(children: [
                  Text(time == null ? '–' : '${time.day}', style: theme.textTheme.titleLarge?.copyWith(height: 1.1)),
                  Text(time == null ? 'TBC' : _months[time.month - 1], style: theme.textTheme.labelSmall?.copyWith(color: AppColors.inkSoft, fontWeight: FontWeight.w700)),
                ]),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _teamLine(theme, match.home, showScore),
                    const SizedBox(height: 4),
                    _teamLine(theme, match.away, showScore),
                    const SizedBox(height: 6),
                    Row(children: [
                      matchStatusLabel(match.status),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          '$kickoff${match.venue == null ? '' : ' · ${match.venue}'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkSoft),
                        ),
                      ),
                    ]),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.inkSoft),
            ],
          ),
        ),
      ),
    );
  }

  Widget _teamLine(ThemeData theme, TeamScore team, bool showScore) => Row(
        children: [
          Expanded(
            child: Text(
              team.name,
              overflow: TextOverflow.ellipsis,
              style: emphasize ? theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700) : theme.textTheme.titleMedium,
            ),
          ),
          if (showScore)
            Text(
              '${team.score}',
              style: (emphasize ? theme.textTheme.headlineSmall : theme.textTheme.titleLarge)?.copyWith(fontWeight: FontWeight.w800),
            ),
        ],
      );
}
