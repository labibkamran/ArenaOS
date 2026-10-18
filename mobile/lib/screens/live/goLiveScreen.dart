// Go Live: camera preview, one-tap WebRTC broadcast with live timer, camera flip, and stream key management for OBS/FFmpeg
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../../components/layout/appTopBar.dart';
import '../../components/layout/auroraCanvas.dart';
import '../../components/shared/sectionCard.dart';
import '../../state/appScope.dart';
import '../../state/live/broadcastController.dart';
import '../../theme/appTheme.dart';

class GoLiveScreen extends StatefulWidget {
  const GoLiveScreen({super.key, this.contextLabel});

  final String? contextLabel;

  @override
  State<GoLiveScreen> createState() => _GoLiveScreenState();
}

class _GoLiveScreenState extends State<GoLiveScreen> {
  BroadcastController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller ??= BroadcastController(AppScope.of(context).live)..open();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  String _clock(Duration value) => '${value.inMinutes.toString().padLeft(2, '0')}:${(value.inSeconds % 60).toString().padLeft(2, '0')}';

  Future<void> _confirmRevoke(BroadcastController controller) async {
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.lg),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Revoke your stream key?', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: AppSpacing.sm),
          const Text('Any app or OBS setup using this key is cut off within two seconds. You can issue a new key afterwards.'),
          const SizedBox(height: AppSpacing.md),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger, minimumSize: const Size.fromHeight(AppSpacing.minTouch)),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Revoke key'),
          ),
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep key')),
        ]),
      ),
    );
    if (confirmed == true) await controller.revokeKey();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller!;
    final text = Theme.of(context).textTheme;
    return Semantics(
      identifier: 'go-live-screen',
      child: Scaffold(
        appBar: AppTopBar(title: widget.contextLabel == null ? 'Go Live' : 'Go Live · ${widget.contextLabel}'),
        body: AuroraCanvas(
          child: ListenableBuilder(
            listenable: controller,
            builder: (context, _) => ListView(padding: const EdgeInsets.symmetric(vertical: AppSpacing.md), children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: AspectRatio(
                  aspectRatio: 9 / 12,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppSpacing.radius),
                    child: Stack(fit: StackFit.expand, children: [
                      ColoredBox(
                        color: AppColors.night,
                        child: RTCVideoView(controller.preview, mirror: controller.frontCamera, objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover),
                      ),
                      Positioned(
                        left: AppSpacing.md,
                        top: AppSpacing.md,
                        child: Semantics(
                          identifier: 'broadcast-status',
                          liveRegion: true,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(color: controller.isLive ? AppColors.danger : AppColors.steel, borderRadius: BorderRadius.circular(999)),
                            child: Text(
                              controller.isLive ? 'LIVE ${_clock(controller.elapsed)}' : controller.state == BroadcastState.starting ? 'CONNECTING' : 'PREVIEW',
                              style: text.labelMedium?.copyWith(color: AppColors.onGlass, fontWeight: FontWeight.w800, letterSpacing: 1),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        right: AppSpacing.sm,
                        top: AppSpacing.sm,
                        child: IconButton.filledTonal(tooltip: 'Switch camera', onPressed: controller.flipCamera, icon: const Icon(Icons.cameraswitch_rounded)),
                      ),
                    ]),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: Semantics(
                  identifier: 'go-live-button',
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: controller.isLive ? AppColors.night : AppColors.danger,
                      minimumSize: const Size.fromHeight(56),
                    ),
                    onPressed: controller.state == BroadcastState.starting ? null : (controller.isLive ? controller.stop : controller.goLive),
                    icon: Icon(controller.isLive ? Icons.stop_circle_outlined : Icons.sensors_rounded),
                    label: Text(controller.isLive ? 'End broadcast' : controller.state == BroadcastState.starting ? 'Connecting…' : 'Go live', style: const TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ),
              ),
              if (controller.message != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, 0),
                  child: Text(controller.message!, style: text.bodySmall?.copyWith(color: AppColors.inkSoft)),
                ),
              const SizedBox(height: AppSpacing.sm),
              SectionCard(
                title: 'Stream key',
                subtitle: 'Use it in OBS or FFmpeg instead of the phone camera. Keep it private.',
                leading: const Icon(Icons.key_rounded),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.md),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    SelectableText(
                      controller.key == null ? 'No key yet' : controller.key!.isActive ? controller.key!.rtmpUrl ?? controller.key!.streamKey : 'Revoked — issue a new key to stream',
                      style: text.bodyMedium?.copyWith(fontFamily: 'monospace', color: AppColors.ink),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(spacing: AppSpacing.sm, runSpacing: AppSpacing.sm, children: [
                      OutlinedButton.icon(
                        onPressed: controller.key?.rtmpUrl == null ? null : () => Clipboard.setData(ClipboardData(text: controller.key!.rtmpUrl!)),
                        icon: const Icon(Icons.copy_rounded),
                        label: const Text('Copy RTMP URL'),
                      ),
                      OutlinedButton.icon(onPressed: controller.busy ? null : controller.rotateKey, icon: const Icon(Icons.autorenew_rounded), label: const Text('Rotate')),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
                        onPressed: controller.busy || !(controller.key?.isActive ?? false) ? null : () => _confirmRevoke(controller),
                        icon: const Icon(Icons.block_rounded),
                        label: const Text('Revoke'),
                      ),
                    ]),
                  ]),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
