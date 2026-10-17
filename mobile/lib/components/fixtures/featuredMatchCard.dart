// Featured match card: steel-to-brand gradient with team crests, centered date and frosted time or live score pill
import 'package:flutter/material.dart';

import '../../models/matchModel.dart';
import '../../theme/appTheme.dart';

class FeaturedMatchCard extends StatelessWidget {
  const FeaturedMatchCard({super.key, required this.match, required this.onTap});

  final MatchSummary match;
  final VoidCallback onTap;

  static const _weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
  static const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  @override
  Widget build(BuildContext context) {
    final brand = Theme.of(context).colorScheme.primary;
    final time = match.scheduledAt;
    final live = match.isLive;
    final centerPill = live
        ? '${match.home.score} – ${match.away.score}'
        : time == null
            ? 'TBC'
            : '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
    return Semantics(
      button: true,
      label: '${live ? 'Live now' : 'Next match'}: ${match.home.name} versus ${match.away.name}, $centerPill. Open match',
      excludeSemantics: true,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppSpacing.radius),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.night, Color.lerp(AppColors.steel, brand, 0.55)!],
          ),
          boxShadow: AppShadows.card,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppSpacing.radius),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                children: [
                  Row(children: [
                    _Tag(text: live ? 'Live now' : 'Next match', live: live),
                    const Spacer(),
                    const Text('Open match', style: TextStyle(color: AppColors.onGlassMuted, fontWeight: FontWeight.w600)),
                    const Icon(Icons.chevron_right, color: AppColors.onGlassMuted),
                  ]),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: _Crest(name: match.home.name)),
                      Column(children: [
                        Text(
                          time == null ? 'Date TBC' : '${time.day} ${_months[time.month - 1]}',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16),
                        ),
                        if (time != null)
                          Text(_weekdays[time.weekday - 1], style: const TextStyle(color: AppColors.onGlassMuted, fontSize: 13)),
                        const SizedBox(height: AppSpacing.sm),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
                          ),
                          child: Text(centerPill, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                        ),
                      ]),
                      Expanded(child: _Crest(name: match.away.name)),
                    ],
                  ),
                  if (match.venue != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      const Icon(Icons.place_outlined, size: 16, color: AppColors.onGlassMuted),
                      const SizedBox(width: 4),
                      Flexible(child: Text(match.venue!, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.onGlassMuted))),
                    ]),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Crest extends StatelessWidget {
  const _Crest({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final initials = name.split(RegExp(r'\s+')).where((part) => part.isNotEmpty).take(2).map((part) => part[0]).join().toUpperCase();
    return Column(children: [
      Container(
        width: 52,
        height: 52,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white,
          border: Border.all(color: Colors.white.withValues(alpha: 0.5), width: 3),
        ),
        child: Text(initials, style: const TextStyle(color: AppColors.night, fontWeight: FontWeight.w800, fontSize: 17)),
      ),
      const SizedBox(height: AppSpacing.sm),
      Text(name, textAlign: TextAlign.center, maxLines: 2, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
    ]);
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text, required this.live});

  final String text;
  final bool live;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: live ? AppColors.danger : Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(live ? Icons.sensors : Icons.event, size: 14, color: Colors.white),
        const SizedBox(width: 4),
        Text(text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
      ]),
    );
  }
}
