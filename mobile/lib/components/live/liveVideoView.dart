// Video surface for a live feed with connecting/offline overlays; an optional overlay widget sits on top (e.g. scoreboard)
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../../state/live/videoFeedController.dart';
import '../../theme/appTheme.dart';

class LiveVideoView extends StatelessWidget {
  const LiveVideoView({super.key, required this.feed, this.label, this.mirror = false, this.offlineText = 'Waiting for the broadcast'});

  final VideoFeedController? feed;
  final String? label;
  final bool mirror;
  final String offlineText;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final feed = this.feed;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      child: ColoredBox(
        color: AppColors.night,
        child: feed == null
            ? _Placeholder(text: offlineText, icon: Icons.videocam_off_rounded)
            : ListenableBuilder(
                listenable: feed,
                builder: (context, _) => Stack(fit: StackFit.expand, children: [
                  if (feed.state == FeedState.live)
                    Semantics(
                      identifier: 'live-video',
                      label: label == null ? 'Live video' : 'Live video of $label',
                      child: RTCVideoView(feed.renderer, mirror: mirror, objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover),
                    )
                  else
                    _Placeholder(
                      text: feed.state == FeedState.connecting ? 'Connecting…' : offlineText,
                      icon: feed.state == FeedState.connecting ? Icons.wifi_tethering_rounded : Icons.videocam_off_rounded,
                    ),
                  if (label != null)
                    Positioned(
                      left: AppSpacing.sm,
                      bottom: AppSpacing.sm,
                      child: Text(label!, style: text.labelMedium?.copyWith(color: AppColors.onGlass, shadows: const [Shadow(blurRadius: 4)])),
                    ),
                ]),
              ),
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.text, required this.icon});

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: AppColors.onGlassMuted, size: 32),
        const SizedBox(height: AppSpacing.xs),
        Text(text, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.onGlassMuted)),
      ]),
    );
  }
}
