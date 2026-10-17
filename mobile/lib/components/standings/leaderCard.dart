// "Top of the table" gradient card: leader crest, points, record and qualification status
import 'package:flutter/material.dart';

import '../../models/standingsModel.dart';
import '../../theme/appTheme.dart';
import 'standingsTable.dart';

class LeaderCard extends StatelessWidget {
  const LeaderCard({super.key, required this.row, required this.name});

  final StandingRow row;
  final String name;

  @override
  Widget build(BuildContext context) {
    final brand = Theme.of(context).colorScheme.primary;
    final initials = name.split(RegExp(r'\s+')).where((part) => part.isNotEmpty).take(2).map((part) => part[0]).join().toUpperCase();
    return Semantics(
      container: true,
      label: 'Top of the table: $name with ${row.points} points',
      excludeSemantics: true,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppSpacing.radius),
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [AppColors.night, Color.lerp(AppColors.steel, brand, 0.55)!]),
          border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
          boxShadow: AppShadows.card,
        ),
        child: Row(children: [
          Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white, border: Border.all(color: Colors.white.withValues(alpha: 0.4), width: 4)),
            child: Text(initials, style: const TextStyle(color: AppColors.night, fontSize: 18, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Top of the table', style: TextStyle(color: AppColors.onGlassMuted, fontWeight: FontWeight.w600)),
              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text('W${row.won} · D${row.drawn} · L${row.lost} · Diff ${diffText(row.diff)}', style: const TextStyle(color: AppColors.onGlassMuted)),
            ]),
          ),
          Column(children: [
            Text('${row.points}', style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w800, height: 1)),
            const Text('points', style: TextStyle(color: AppColors.onGlassMuted)),
          ]),
        ]),
      ),
    );
  }
}
