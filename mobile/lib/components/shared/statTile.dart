// Glass bento stat tile: label with icon, large bold number, caption and a fixed-height visual slot so tiles align
import 'package:flutter/material.dart';

import '../../theme/appTheme.dart';

class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.label, required this.value, required this.icon, required this.caption, required this.visual});

  final String label;
  final String value;
  final IconData icon;
  final String caption;
  final Widget visual;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      container: true,
      label: '$label: $value, $caption',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: AppGlass.card(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(child: Text(label, style: textTheme.titleSmall?.copyWith(color: AppColors.ink))),
              Icon(icon, size: 20, color: AppColors.ink),
            ]),
            const SizedBox(height: AppSpacing.sm),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value, maxLines: 1, style: textTheme.displaySmall?.copyWith(fontSize: 34, height: 1, color: AppColors.ink)),
            ),
            const SizedBox(height: 4),
            Text(caption, maxLines: 1, overflow: TextOverflow.ellipsis, style: textTheme.bodySmall?.copyWith(color: AppColors.inkSoft)),
            const Spacer(),
            const SizedBox(height: AppSpacing.sm),
            SizedBox(height: 14, child: visual),
          ],
        ),
      ),
    );
  }
}

class StatGrid extends StatelessWidget {
  const StatGrid({super.key, required this.tiles});

  final List<StatTile> tiles;

  @override
  Widget build(BuildContext context) {
    Widget pair(int first) => SizedBox(
          height: 168,
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: tiles[first]),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: tiles[first + 1]),
          ]),
        );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      child: Column(children: [
        for (var i = 0; i + 1 < tiles.length; i += 2) ...[if (i > 0) const SizedBox(height: AppSpacing.sm), pair(i)],
      ]),
    );
  }
}

class StripedProgress extends StatelessWidget {
  const StripedProgress({super.key, required this.fraction, required this.color});

  final double fraction;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(7),
      child: Stack(children: [
        Positioned.fill(child: ColoredBox(color: color.withValues(alpha: 0.16))),
        FractionallySizedBox(widthFactor: fraction.clamp(0, 1), heightFactor: 1, child: ColoredBox(color: color)),
      ]),
    );
  }
}

class MiniBars extends StatelessWidget {
  const MiniBars({super.key, required this.values, required this.color});

  final List<num> values;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final shown = values.length > 12 ? values.sublist(values.length - 12) : values;
    final peak = shown.fold<num>(1, (max, value) => value > max ? value : max);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final value in shown)
          Container(
            width: 8,
            margin: const EdgeInsets.only(right: 4),
            height: 3 + 11 * (value / peak),
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
          ),
      ],
    );
  }
}
