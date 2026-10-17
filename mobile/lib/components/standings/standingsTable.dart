// Phone-friendly standings rows: rank badge, team with W-D-L, played, difference, bold points, status pill and a playoff cut line
import 'package:flutter/material.dart';

import '../../models/standingsModel.dart';
import '../../theme/appTheme.dart';
import '../shared/statusLabel.dart';

StatusLabel qualificationLabel(String status) => switch (status) {
      'clinched' => const StatusLabel(text: 'Qualified', icon: Icons.verified, color: AppColors.success),
      'eliminated' => const StatusLabel(text: 'Out', icon: Icons.block, color: AppColors.danger),
      _ => const StatusLabel(text: 'In race', icon: Icons.hourglass_bottom, color: AppColors.warning),
    };

String diffText(num value) => value is int ? (value > 0 ? '+$value' : '$value') : (value > 0 ? '+${value.toStringAsFixed(3)}' : value.toStringAsFixed(3));

class StandingsTable extends StatelessWidget {
  const StandingsTable({super.key, required this.standings, this.highlightTeamId, this.onlyHighlighted = false});

  final Standings standings;
  final String? highlightTeamId;
  final bool onlyHighlighted;

  @override
  Widget build(BuildContext context) {
    final header = Theme.of(context).textTheme.labelMedium?.copyWith(color: AppColors.inkSoft, fontWeight: FontWeight.w700);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.xs),
          child: Row(children: [
            SizedBox(width: 36, child: Text('#', style: header)),
            Expanded(child: Text('Team', style: header)),
            SizedBox(width: 30, child: Tooltip(message: 'Played', child: Text('P', textAlign: TextAlign.center, style: header))),
            SizedBox(width: 50, child: Tooltip(message: 'Difference', child: Text('Diff', textAlign: TextAlign.center, style: header))),
            SizedBox(width: 40, child: Tooltip(message: 'Points', child: Text('Pts', textAlign: TextAlign.end, style: header))),
          ]),
        ),
        for (final row in standings.rows.where((row) => !onlyHighlighted || row.teamId == highlightTeamId)) ...[
          _StandingRowTile(row: row, name: standings.nameOf(row.teamId), isYou: row.teamId == highlightTeamId),
          if (!onlyHighlighted && row.rank == standings.qualificationSpots && row.rank < standings.rows.length) const _PlayoffLine(),
        ],
        const SizedBox(height: AppSpacing.sm),
      ],
    );
  }
}

class _StandingRowTile extends StatelessWidget {
  const _StandingRowTile({required this.row, required this.name, required this.isYou});

  final StandingRow row;
  final String name;
  final bool isYou;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final brand = Theme.of(context).colorScheme.primary;
    final leader = row.rank == 1;
    return Semantics(
      container: true,
      label: 'Rank ${row.rank}, $name, ${row.points} points, played ${row.played}, won ${row.won}, drawn ${row.drawn}, lost ${row.lost}, difference ${diffText(row.diff)}, ${row.status.replaceAll('_', ' ')}',
      excludeSemantics: true,
      child: Container(
        margin: isYou ? const EdgeInsets.symmetric(horizontal: AppSpacing.sm) : EdgeInsets.zero,
        padding: EdgeInsets.symmetric(horizontal: isYou ? AppSpacing.sm : AppSpacing.md, vertical: 10),
        decoration: isYou
            ? BoxDecoration(
                color: brand.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                border: Border.all(color: brand.withValues(alpha: 0.5)),
              )
            : null,
        child: Row(
          children: [
            SizedBox(
              width: 36,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: leader ? brand : const Color(0xB3FFFFFF),
                    border: Border.all(color: leader ? brand : Colors.white),
                  ),
                  child: Text('${row.rank}', style: TextStyle(fontWeight: FontWeight.w800, color: leader ? Colors.white : AppColors.ink)),
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Flexible(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: textTheme.titleSmall?.copyWith(color: AppColors.ink))),
                    if (isYou) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(color: AppColors.night, borderRadius: BorderRadius.circular(8)),
                        child: const Text('You', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                      ),
                    ],
                  ]),
                  const SizedBox(height: 4),
                  Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    Text('W${row.won} · D${row.drawn} · L${row.lost}', style: textTheme.bodySmall?.copyWith(color: AppColors.inkSoft, fontSize: 13)),
                    qualificationLabel(row.status),
                  ]),
                ],
              ),
            ),
            SizedBox(width: 30, child: Text('${row.played}', textAlign: TextAlign.center, style: textTheme.bodyMedium?.copyWith(color: AppColors.ink))),
            SizedBox(width: 50, child: Text(diffText(row.diff), textAlign: TextAlign.center, style: textTheme.bodyMedium?.copyWith(color: AppColors.ink))),
            SizedBox(
              width: 40,
              child: Text('${row.points}', textAlign: TextAlign.end, style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: AppColors.ink)),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlayoffLine extends StatelessWidget {
  const _PlayoffLine();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 2),
      child: Row(children: [
        const Expanded(child: Divider(color: AppColors.success, thickness: 1.5)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          child: Text('Playoff line', style: Theme.of(context).textTheme.labelMedium?.copyWith(color: AppColors.success, fontWeight: FontWeight.w800)),
        ),
        const Expanded(child: Divider(color: AppColors.success, thickness: 1.5)),
      ]),
    );
  }
}
