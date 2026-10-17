// Bento stat tile: small label with icon, large bold number and an optional mini visual underneath
import 'package:flutter/material.dart';

import '../../theme/appTheme.dart';

class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.label, required this.value, required this.icon, this.caption, this.visual});

  final String label;
  final String value;
  final IconData icon;
  final String? caption;
  final Widget? visual;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      container: true,
      label: '$label: $value${caption == null ? '' : ', $caption'}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(AppSpacing.radius), boxShadow: AppShadows.card),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(child: Text(label, style: textTheme.titleSmall)),
              Icon(icon, size: 20, color: AppColors.ink),
            ]),
            const SizedBox(height: AppSpacing.sm),
            Text(value, style: textTheme.displaySmall?.copyWith(fontSize: 34, height: 1)),
            if (caption != null) ...[
              const SizedBox(height: 4),
              Text(caption!, maxLines: 1, overflow: TextOverflow.ellipsis, style: textTheme.bodySmall),
            ],
            if (visual != null) ...[const SizedBox(height: AppSpacing.sm), visual!],
          ],
        ),
      ),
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
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        height: 10,
        child: Stack(children: [
          const Positioned.fill(child: ColoredBox(color: AppColors.cardMuted)),
          FractionallySizedBox(widthFactor: fraction.clamp(0, 1), child: ColoredBox(color: color)),
        ]),
      ),
    );
  }
}

class MiniBars extends StatelessWidget {
  const MiniBars({super.key, required this.values, required this.color});

  final List<num> values;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final peak = values.fold<num>(1, (max, value) => value > max ? value : max);
    return SizedBox(
      height: 28,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final value in values)
            Expanded(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 1.5),
                height: 4 + 24 * (value / peak),
                decoration: BoxDecoration(color: color.withValues(alpha: 0.85), borderRadius: BorderRadius.circular(2)),
              ),
            ),
        ],
      ),
    );
  }
}
