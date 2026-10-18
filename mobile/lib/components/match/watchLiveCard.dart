// Prominent entry from match detail into Match Live (video + moderated chat); primary for live matches, secondary otherwise
import 'package:flutter/material.dart';

import '../../theme/appTheme.dart';

class WatchLiveCard extends StatelessWidget {
  const WatchLiveCard({super.key, required this.isLive, required this.onOpen});

  final bool isLive;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      child: Semantics(
        identifier: 'watch-live-card',
        button: true,
        child: Material(
          color: isLive ? AppColors.danger : AppColors.night,
          borderRadius: BorderRadius.circular(AppSpacing.radius),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppSpacing.radius),
            onTap: onOpen,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(children: [
                const Icon(Icons.live_tv_rounded, color: AppColors.onGlass, size: 32),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(isLive ? 'Watch live & chat' : 'Match video & chat',
                        style: text.titleMedium?.copyWith(color: AppColors.onGlass, fontWeight: FontWeight.w800)),
                    Text(isLive ? 'Live video, real-time score and the fan chat' : 'Replays, the score and the fan chat',
                        style: text.bodySmall?.copyWith(color: AppColors.onGlassMuted)),
                  ]),
                ),
                const Icon(Icons.chevron_right, color: AppColors.onGlass),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
