// Club staff and season-history glass sections built from the club profile
import 'package:flutter/material.dart';

import '../../models/clubModel.dart';
import '../../theme/appTheme.dart';
import '../shared/sectionCard.dart';

class ClubInfoCard extends StatelessWidget {
  const ClubInfoCard({super.key, required this.club});

  final ClubProfile club;

  static const _roleIcons = {'coach': Icons.sports, 'manager': Icons.badge_outlined, 'physio': Icons.healing_outlined};

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    Widget row(IconData icon, String title, String detail) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 8),
          child: Row(children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.8), shape: BoxShape.circle, border: Border.all(color: Colors.white)),
              child: Icon(icon, size: 20, color: AppColors.ink),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: textTheme.titleSmall?.copyWith(color: AppColors.ink)),
                Text(detail, style: textTheme.bodySmall?.copyWith(color: AppColors.inkSoft)),
              ]),
            ),
          ]),
        );
    return Column(children: [
      SectionCard(
        title: 'Staff',
        subtitle: club.staff.isEmpty ? 'No staff listed yet.' : 'Coaching and support team.',
        leading: const Icon(Icons.badge_outlined),
        child: Column(children: [
          for (final member in club.staff)
            row(_roleIcons[member.role] ?? Icons.person_outline, member.name, '${member.role[0].toUpperCase()}${member.role.substring(1)}'),
          const SizedBox(height: AppSpacing.sm),
        ]),
      ),
      if (club.history.isNotEmpty)
        SectionCard(
          title: 'Season history',
          subtitle: 'Played, won, drawn and lost by season.',
          leading: const Icon(Icons.history),
          child: Column(children: [
            for (final season in club.history)
              row(Icons.emoji_events_outlined, 'Season ${season.season}', 'P${season.played} · W${season.won} · D${season.drawn} · L${season.lost}'),
            const SizedBox(height: AppSpacing.sm),
          ]),
        ),
    ]);
  }
}
