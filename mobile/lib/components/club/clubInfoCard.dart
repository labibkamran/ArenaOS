// Club profile header: home venue, social handles, staff and season history
import 'package:flutter/material.dart';

import '../../models/clubModel.dart';
import '../../theme/appTheme.dart';

class ClubInfoCard extends StatelessWidget {
  const ClubInfoCard({super.key, required this.club});

  final ClubProfile club;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(club.name, style: theme.textTheme.headlineSmall),
            const SizedBox(height: AppSpacing.sm),
            _line(Icons.stadium_outlined, 'Home venue: ${club.venueName}'),
            for (final entry in club.social.entries) _line(Icons.alternate_email, '${entry.key}: ${entry.value}'),
            const Divider(height: AppSpacing.lg),
            Text('Staff', style: theme.textTheme.titleMedium),
            if (club.staff.isEmpty) const Text('No staff listed yet.'),
            for (final member in club.staff) _line(Icons.badge_outlined, '${member.name} — ${member.role}'),
            if (club.history.isNotEmpty) ...[
              const Divider(height: AppSpacing.lg),
              Text('Season history', style: theme.textTheme.titleMedium),
              for (final season in club.history)
                _line(Icons.history, '${season.season}: P${season.played} W${season.won} D${season.drawn} L${season.lost}'),
            ],
          ],
        ),
      ),
    );
  }

  Widget _line(IconData icon, String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 18),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Text(text)),
        ]),
      );
}
