// Split-view co-stream layout: one tile per active broadcaster in grid_2/grid_4/spotlight/solo, host tile badged
import 'package:flutter/material.dart';

import '../../state/live/videoFeedController.dart';
import '../../theme/appTheme.dart';
import 'liveVideoView.dart';

class CostreamGrid extends StatelessWidget {
  const CostreamGrid({
    super.key,
    required this.participants,
    required this.activeHost,
    required this.layout,
    this.feeds = const {},
    this.muted = const [],
    this.spotlight,
  });

  final List<String> participants;
  final String? activeHost;
  final String layout;
  final Map<String, VideoFeedController> feeds;
  final List<String> muted;
  final String? spotlight;

  @override
  Widget build(BuildContext context) {
    if (participants.isEmpty) {
      return AspectRatio(
        aspectRatio: 16 / 9,
        child: _Tile(name: 'Session ended', isHost: false, emphasis: true),
      );
    }
    final spotlight = layout == 'spotlight' || layout == 'solo';
    final columns = spotlight || participants.length == 1 ? 1 : 2;
    final lead = this.spotlight != null && participants.contains(this.spotlight) ? this.spotlight! : participants.first;
    final tiles = spotlight ? [lead] : participants;
    return Semantics(
      identifier: 'costream-grid',
      label:
          '${participants.length} broadcasters, layout ${layout.replaceAll('_', ' ')}',
      child: GridView.count(
        crossAxisCount: columns,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: AppSpacing.sm,
        crossAxisSpacing: AppSpacing.sm,
        childAspectRatio: 16 / 9,
        children: [
          for (final name in tiles)
            _Tile(name: name, isHost: name == activeHost, emphasis: spotlight, feed: feeds[name], muted: muted.contains(name)),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.name,
    required this.isHost,
    required this.emphasis,
    this.feed,
    this.muted = false,
  });

  final String name;
  final bool isHost;
  final bool emphasis;
  final VideoFeedController? feed;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.night,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        border: Border.all(
          color: isHost ? AppColors.success : Colors.transparent,
          width: 2,
        ),
      ),
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Stack(
        children: [
          Positioned.fill(child: LiveVideoView(feed: feed, offlineText: 'Not broadcasting')),
          if (muted)
            const Align(
              alignment: Alignment.topLeft,
              child: Icon(Icons.mic_off_rounded, color: AppColors.onGlass, size: 20, semanticLabel: 'Muted'),
            ),
          Align(
            alignment: Alignment.bottomLeft,
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.labelMedium?.copyWith(color: AppColors.onGlass),
            ),
          ),
          if (isHost)
            Align(
              alignment: Alignment.topRight,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.success,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'HOST',
                  style: text.labelSmall?.copyWith(
                    color: AppColors.onGlass,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
