// "Your club" glass card for club-linked users: crest, table position and points, next match and role-specific shortcuts
import 'package:flutter/material.dart';

import '../../models/matchModel.dart';
import '../../theme/appTheme.dart';
import 'matchCard.dart';

class ClubShortcut {
  const ClubShortcut(this.label, this.icon, this.onTap);

  final String label;
  final IconData icon;
  final VoidCallback onTap;
}

class YourClubCard extends StatelessWidget {
  const YourClubCard({
    super.key,
    required this.clubName,
    required this.position,
    required this.points,
    required this.nextMatch,
    required this.clubId,
    required this.onShowOurMatches,
    required this.shortcuts,
  });

  final String clubName;
  final int? position;
  final int? points;
  final MatchSummary? nextMatch;
  final String clubId;
  final VoidCallback onShowOurMatches;
  final List<ClubShortcut> shortcuts;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final brand = Theme.of(context).colorScheme.primary;
    final initials = clubName.split(RegExp(r'\s+')).where((part) => part.isNotEmpty).take(2).map((part) => part[0]).join().toUpperCase();
    final next = nextMatch;
    final opponent = next == null ? null : (next.home.teamId == clubId ? next.away.name : next.home.name);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: AppGlass.card(),
      child: Theme(
        data: AppGlass.content(Theme.of(context)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Container(
              width: 52,
              height: 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.night, border: Border.all(color: brand, width: 3)),
              child: Text(initials, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 17)),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Your club', style: textTheme.labelMedium?.copyWith(color: AppColors.inkSoft, fontWeight: FontWeight.w700)),
                Text(clubName, maxLines: 1, overflow: TextOverflow.ellipsis, style: textTheme.titleMedium?.copyWith(color: AppColors.ink, fontWeight: FontWeight.w800)),
              ]),
            ),
            if (position != null)
              Column(children: [
                Text('#$position', style: textTheme.headlineSmall?.copyWith(color: AppColors.ink, fontWeight: FontWeight.w800)),
                Text('${points ?? 0} pts', style: textTheme.bodySmall?.copyWith(color: AppColors.inkSoft)),
              ]),
          ]),
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              border: Border.all(color: Colors.white),
            ),
            child: Row(children: [
              const Icon(Icons.event, color: AppColors.ink),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  next == null ? 'No upcoming match scheduled' : 'Next: vs $opponent · ${formatKickoff(next.scheduledAt)}',
                  style: textTheme.bodyMedium?.copyWith(color: AppColors.ink, fontWeight: FontWeight.w600),
                ),
              ),
            ]),
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(spacing: AppSpacing.sm, runSpacing: AppSpacing.sm, children: [
            OutlinedButton.icon(onPressed: onShowOurMatches, icon: const Icon(Icons.filter_list, size: 18), label: const Text('Show only our matches')),
            for (final shortcut in shortcuts)
              OutlinedButton.icon(onPressed: shortcut.onTap, icon: Icon(shortcut.icon, size: 18), label: Text(shortcut.label)),
          ]),
        ]),
      ),
    );
  }
}
