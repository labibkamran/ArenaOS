// Broadcast-style scoreboard: team names, live score and a status pill, exposed to Appium as "live-score"
import 'package:flutter/material.dart';

import '../../theme/appTheme.dart';

class LiveScoreboard extends StatelessWidget {
  const LiveScoreboard({
    super.key,
    required this.homeName,
    required this.awayName,
    required this.scoreText,
    required this.statusText,
    required this.isLive,
  });

  final String homeName;
  final String awayName;
  final String scoreText;
  final String statusText;
  final bool isLive;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.night,
        borderRadius: BorderRadius.circular(AppSpacing.radius),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: isLive ? AppColors.danger : AppColors.steel,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              statusText,
              style: text.labelMedium?.copyWith(
                color: AppColors.onGlass,
                fontWeight: FontWeight.w800,
                letterSpacing: 1,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: Text(
                  homeName,
                  textAlign: TextAlign.center,
                  style: text.titleMedium?.copyWith(color: AppColors.onGlass),
                ),
              ),
              Semantics(
                identifier: 'live-score',
                label: 'Score $scoreText',
                liveRegion: true,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  child: Text(
                    scoreText,
                    style: text.displaySmall?.copyWith(
                      color: AppColors.onGlass,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  awayName,
                  textAlign: TextAlign.center,
                  style: text.titleMedium?.copyWith(color: AppColors.onGlass),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
