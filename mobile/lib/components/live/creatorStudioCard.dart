// Player-only creator shortcuts on Profile: go live with the phone camera or start a co-stream as host (with busy state)
import 'package:flutter/material.dart';

import '../../theme/appTheme.dart';
import '../shared/sectionCard.dart';

class CreatorStudioCard extends StatefulWidget {
  const CreatorStudioCard({super.key, required this.onGoLive, required this.onStartCostream, this.isLive = false});

  final VoidCallback onGoLive;
  final Future<void> Function() onStartCostream;
  final bool isLive;

  @override
  State<CreatorStudioCard> createState() => _CreatorStudioCardState();
}

class _CreatorStudioCardState extends State<CreatorStudioCard> {
  bool _starting = false;

  Future<void> _start() async {
    setState(() => _starting = true);
    try {
      await widget.onStartCostream();
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: 'Creator studio',
      subtitle: 'Broadcast to fans or host a co-stream with up to three squad mates.',
      leading: const Icon(Icons.sensors_rounded),
      child: Column(children: [
        Semantics(
          identifier: 'creator-go-live',
          child: ListTile(
            leading: const Icon(Icons.videocam_rounded, color: AppColors.danger),
            title: Text(widget.isLive ? 'You are live' : 'Go live', style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
            subtitle: Text(widget.isLive ? 'Broadcasting now. Tap to manage or end.' : 'Phone camera, or a stream key for OBS',
                style: TextStyle(color: widget.isLive ? AppColors.danger : AppColors.inkSoft)),
            trailing: const Icon(Icons.chevron_right, color: AppColors.ink),
            onTap: widget.onGoLive,
          ),
        ),
        const Divider(height: 1, indent: AppSpacing.md, endIndent: AppSpacing.md),
        Semantics(
          identifier: 'creator-start-costream',
          child: ListTile(
            leading: const Icon(Icons.grid_view_rounded, color: AppColors.steel),
            title: const Text('Start a co-stream', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
            subtitle: const Text('You host; invite players into a split view', style: TextStyle(color: AppColors.inkSoft)),
            trailing: _starting
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.chevron_right, color: AppColors.ink),
            onTap: _starting ? null : _start,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
      ]),
    );
  }
}
