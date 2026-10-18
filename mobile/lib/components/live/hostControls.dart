// Host-only co-stream controls: invite a player and per-broadcaster mute, spotlight and kick, with in-progress state
import 'package:flutter/material.dart';

import '../../models/liveModel.dart';
import '../../theme/appTheme.dart';

class HostControls extends StatefulWidget {
  const HostControls({
    super.key,
    required this.session,
    required this.selfId,
    required this.invitable,
    required this.busyAction,
    required this.onInvite,
    required this.onModerate,
    required this.onRetryPlayers,
    this.playersFailed = false,
  });

  final CostreamSession session;
  final String selfId;
  final List<PlayerSummary> invitable;
  final String? busyAction;
  final void Function(PlayerSummary player) onInvite;
  final void Function(String action, String playerId) onModerate;
  final VoidCallback onRetryPlayers;
  final bool playersFailed;

  @override
  State<HostControls> createState() => _HostControlsState();
}

class _HostControlsState extends State<HostControls> {
  final Set<String> _invited = {};

  @override
  void didUpdateWidget(covariant HostControls oldWidget) {
    super.didUpdateWidget(oldWidget);
    _invited.removeAll(widget.session.participants);
  }

  Future<void> _confirmKick(String playerId) async {
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.lg),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Remove $playerId from the stream?', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: AppSpacing.sm),
          const Text('Their video leaves the split view straight away. You can invite them again later.'),
          const SizedBox(height: AppSpacing.md),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger, minimumSize: const Size.fromHeight(AppSpacing.minTouch)),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove from stream'),
          ),
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        ]),
      ),
    );
    if (confirmed == true) widget.onModerate('kick', playerId);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final full = widget.session.participants.length >= 4;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final playerId in widget.session.participants)
          Semantics(
            identifier: 'host-row-$playerId',
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(playerId == widget.selfId ? '$playerId (you)' : playerId, style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink)),
              subtitle: Text(
                [if (widget.session.activeHost == playerId) 'Host', if (widget.session.spotlight == playerId) 'Spotlight', if (widget.session.muted.contains(playerId)) 'Muted'].join(' · '),
                style: text.bodySmall?.copyWith(color: AppColors.muted),
              ),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                  tooltip: widget.session.muted.contains(playerId) ? 'Unmute $playerId' : 'Mute $playerId',
                  onPressed: widget.busyAction != null ? null : () => widget.onModerate(widget.session.muted.contains(playerId) ? 'unmute' : 'mute', playerId),
                  icon: Icon(widget.session.muted.contains(playerId) ? Icons.mic_off_rounded : Icons.mic_rounded),
                ),
                IconButton(
                  tooltip: 'Spotlight $playerId',
                  onPressed: widget.busyAction != null ? null : () => widget.onModerate('spotlight', playerId),
                  icon: Icon(widget.session.spotlight == playerId ? Icons.star_rounded : Icons.star_outline_rounded),
                ),
                if (playerId != widget.selfId)
                  IconButton(
                    tooltip: 'Remove $playerId',
                    color: AppColors.danger,
                    onPressed: widget.busyAction != null ? null : () => _confirmKick(playerId),
                    icon: const Icon(Icons.person_remove_rounded),
                  ),
              ]),
            ),
          ),
        const Divider(height: AppSpacing.lg),
        Text(full ? 'The split view is full (4 of 4).' : 'Invite a squad member — they join from the banner on their phone', style: text.labelLarge?.copyWith(color: AppColors.inkSoft)),
        if (!full && widget.invitable.isEmpty)
          Row(children: [
            Expanded(child: Text(widget.playersFailed ? 'Could not load the squad.' : 'Loading squad…', style: text.bodySmall?.copyWith(color: AppColors.muted))),
            TextButton(onPressed: widget.onRetryPlayers, child: const Text('Retry')),
          ]),
        if (!full)
          for (final player in widget.invitable)
            Semantics(
              identifier: 'invite-${player.playerId}',
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(player.name, style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink)),
                subtitle: Text(player.clubName, style: text.bodySmall?.copyWith(color: AppColors.muted)),
                trailing: _invited.contains(player.playerId)
                    ? const Chip(avatar: Icon(Icons.check_rounded, size: 18, color: AppColors.success), label: Text('Invited'))
                    : FilledButton.tonal(
                        style: FilledButton.styleFrom(minimumSize: const Size(AppSpacing.minTouch, AppSpacing.minTouch)),
                        onPressed: widget.busyAction != null
                            ? null
                            : () {
                                setState(() => _invited.add(player.playerId));
                                widget.onInvite(player);
                              },
                        child: const Text('Invite'),
                      ),
              ),
            ),
      ]),
    );
  }
}
