// Top-three podium: 2nd · 1st · 3rd pedestals with crests, team names and points
import 'package:flutter/material.dart';

import '../../models/standingsModel.dart';
import '../../theme/appTheme.dart';

class Podium extends StatelessWidget {
  const Podium({super.key, required this.standings});

  final Standings standings;

  @override
  Widget build(BuildContext context) {
    final top = standings.rows.take(3).toList();
    final order = [if (top.length > 1) top[1], top[0], if (top.length > 2) top[2]];
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      padding: const EdgeInsets.fromLTRB(AppSpacing.sm, AppSpacing.lg, AppSpacing.sm, 0),
      decoration: AppGlass.card(),
      clipBehavior: Clip.antiAlias,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [for (final row in order) Expanded(child: _Step(row: row, name: standings.nameOf(row.teamId)))],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.row, required this.name});

  final StandingRow row;
  final String name;

  @override
  Widget build(BuildContext context) {
    final brand = Theme.of(context).colorScheme.primary;
    final first = row.rank == 1;
    final height = switch (row.rank) { 1 => 96.0, 2 => 72.0, _ => 56.0 };
    final initials = name.split(RegExp(r'\s+')).where((part) => part.isNotEmpty).take(2).map((part) => part[0]).join().toUpperCase();
    return Semantics(
      label: 'Position ${row.rank}: $name, ${row.points} points',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (first) Icon(Icons.emoji_events, color: const Color(0xFFB7791F), size: 26),
            Container(
              width: first ? 60 : 50,
              height: first ? 60 : 50,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
                border: Border.all(color: first ? brand : Colors.white, width: 3),
                boxShadow: AppShadows.card,
              ),
              child: Text(initials, style: TextStyle(color: AppColors.night, fontWeight: FontWeight.w800, fontSize: first ? 19 : 16)),
            ),
            const SizedBox(height: 6),
            Text(name, maxLines: 2, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w700, fontSize: 14, height: 1.2)),
            Text('${row.points} pts', style: const TextStyle(color: AppColors.inkSoft, fontWeight: FontWeight.w600)),
            const SizedBox(height: AppSpacing.sm),
            Container(
              height: height,
              width: double.infinity,
              alignment: Alignment.topCenter,
              padding: const EdgeInsets.only(top: 8),
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(AppSpacing.radiusSm)),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: first ? [brand, AppColors.night] : [AppColors.steel, AppColors.night],
                ),
              ),
              child: Text('${row.rank}', style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      ),
    );
  }
}
