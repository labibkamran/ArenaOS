// Match hero: stadium photo with scrim, status tag, live-connection indicator, team crests and the big score
import 'package:flutter/material.dart';

import '../../models/matchModel.dart';
import '../../theme/appTheme.dart';
import '../fixtures/matchCard.dart';

class MatchHero extends StatelessWidget {
  const MatchHero({super.key, required this.match, required this.isLiveConnected});

  final MatchSummary match;
  final bool isLiveConnected;

  @override
  Widget build(BuildContext context) {
    final showScore = !match.isUpcoming && match.status != 'postponed' && match.status != 'cancelled';
    final center = showScore ? '${match.home.score}  –  ${match.away.score}' : 'vs';
    return Semantics(
      container: true,
      label: '${match.home.name} ${showScore ? match.home.score : ''}, ${match.away.name} ${showScore ? match.away.score : ''}, ${match.status.replaceAll('_', ' ')}',
      excludeSemantics: true,
      child: Container(
        margin: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, AppSpacing.sm),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(AppSpacing.radius + 4), boxShadow: AppShadows.card),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned.fill(
              child: Image.asset(
                'assets/images/match_bg.webp',
                fit: BoxFit.cover,
                excludeFromSemantics: true,
                errorBuilder: (context, error, stackTrace) => Image.asset(
                  'assets/images/login_bg.webp',
                  fit: BoxFit.cover,
                  alignment: const Alignment(0, -0.3),
                  excludeFromSemantics: true,
                  errorBuilder: (context, error, stackTrace) => const ColoredBox(color: AppColors.steel),
                ),
              ),
            ),
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x800F172A), Color(0xB30F172A), Color(0xE60F172A)],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                children: [
                  Row(children: [
                    _Pill(child: matchStatusLabel(match.status)),
                    const Spacer(),
                    Icon(isLiveConnected ? Icons.bolt : Icons.bolt_outlined, size: 18, color: AppColors.onGlassMuted),
                    const SizedBox(width: 2),
                    Text(isLiveConnected ? 'Live updates on' : 'Updates paused', style: const TextStyle(color: AppColors.onGlassMuted, fontSize: 13)),
                  ]),
                  const SizedBox(height: AppSpacing.lg),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: _Crest(name: match.home.name, side: 'Home')),
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(center, style: const TextStyle(color: Colors.white, fontSize: 40, fontWeight: FontWeight.w800, height: 1)),
                      ),
                      Expanded(child: _Crest(name: match.away.name, side: 'Away')),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.schedule, size: 16, color: Colors.white),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          formatKickoff(match.scheduledAt) + (match.venue == null ? '' : '  ·  ${match.venue}'),
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ]),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
      child: child,
    );
  }
}

class _Crest extends StatelessWidget {
  const _Crest({required this.name, required this.side});

  final String name;
  final String side;

  @override
  Widget build(BuildContext context) {
    final initials = name.split(RegExp(r'\s+')).where((part) => part.isNotEmpty).take(2).map((part) => part[0]).join().toUpperCase();
    return Column(children: [
      Container(
        width: 60,
        height: 60,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white,
          border: Border.all(color: Colors.white.withValues(alpha: 0.45), width: 4),
        ),
        child: Text(initials, style: const TextStyle(color: AppColors.night, fontSize: 20, fontWeight: FontWeight.w800)),
      ),
      const SizedBox(height: AppSpacing.sm),
      Text(name, textAlign: TextAlign.center, maxLines: 2, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
      Text(side, style: const TextStyle(color: AppColors.onGlassMuted, fontSize: 13)),
    ]);
  }
}
