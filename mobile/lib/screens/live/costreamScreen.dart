// Co-Stream screen opened by arenaos://stream/{session} deep links: split-view broadcasters, host badge and unified chat
import 'package:flutter/material.dart';

import '../../components/layout/appTopBar.dart';
import '../../components/layout/auroraCanvas.dart';
import '../../components/live/chatPanel.dart';
import '../../components/live/costreamGrid.dart';
import '../../components/live/hostControls.dart';
import '../../components/shared/messageView.dart';
import '../../components/shared/sectionCard.dart';
import '../../state/appScope.dart';
import '../../state/live/costreamController.dart';
import '../../theme/appTheme.dart';
import 'goLiveScreen.dart';

class CostreamScreen extends StatefulWidget {
  const CostreamScreen({super.key, required this.sessionId});

  final String sessionId;

  @override
  State<CostreamScreen> createState() => _CostreamScreenState();
}

class _CostreamScreenState extends State<CostreamScreen> {
  CostreamController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller ??= AppScope.of(context).costreamController(widget.sessionId)
      ..load();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _confirmLeave(CostreamController controller) async {
    final broadcast = AppScope.of(context).broadcast;
    final leave = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Leave the co-stream?',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: AppSpacing.sm),
            const Text(
              'Your camera stops and you leave the split view. If you are the host, hosting passes to the next broadcaster.',
            ),
            const SizedBox(height: AppSpacing.md),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.danger,
                minimumSize: const Size.fromHeight(AppSpacing.minTouch),
              ),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Leave & end my stream'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Stay on air'),
            ),
          ],
        ),
      ),
    );
    if (leave != true || !mounted) return;
    if (broadcast.isLive) await broadcast.stop();
    await controller.leave();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller!;
    final auth = AppScope.of(context).auth;
    final signedIn = auth.isSignedIn;
    final selfId = auth.user?.playerId;
    return PopScope(
      canPop: !controller.isOnAir(selfId),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave(controller);
      },
      child: Semantics(
        identifier: 'costream-screen',
        child: Scaffold(
          appBar: const AppTopBar(title: 'Co-Stream'),
          body: AuroraCanvas(
            child: ListenableBuilder(
              listenable: Listenable.merge([controller, controller.chat]),
              builder: (context, _) {
                final session = controller.session;
                if (controller.loading && session == null) {
                  return const MessageView.loading(
                    title: 'Joining the co-stream…',
                  );
                }
                return RefreshIndicator(
                  onRefresh: controller.refresh,
                  child: ListView(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.md,
                    ),
                    children: [
                      if (session == null)
                        MessageView(
                          icon: Icons.live_tv_rounded,
                          title: 'Co-stream not live yet',
                          message: controller.error,
                          actionLabel: 'Check again',
                          onAction: controller.load,
                        )
                      else
                        SectionCard(
                          title: session.status == 'active'
                              ? 'Live co-stream'
                              : 'Co-stream ended',
                          subtitle:
                              '${session.sessionId} · Host: ${session.activeHost ?? 'none'} · ${session.participants.length} on air',
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(
                              AppSpacing.md,
                              AppSpacing.sm,
                              AppSpacing.md,
                              AppSpacing.md,
                            ),
                            child: CostreamGrid(
                              participants: session.participants,
                              activeHost: session.activeHost,
                              layout: session.layout,
                              feeds: controller.feeds,
                              muted: session.muted,
                              spotlight: session.spotlight,
                            ),
                          ),
                        ),
                      if (session != null && controller.isOnAir(selfId))
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: AppSpacing.xs,
                          ),
                          child: Semantics(
                            identifier: 'costream-broadcast',
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.danger,
                                minimumSize: const Size.fromHeight(
                                  AppSpacing.minTouch,
                                ),
                              ),
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => GoLiveScreen(
                                    contextLabel: widget.sessionId,
                                  ),
                                ),
                              ),
                              icon: const Icon(Icons.videocam_rounded),
                              label: const Text(
                                'Broadcast my camera into this co-stream',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                            ),
                          ),
                        ),
                      if (session != null && controller.isHost(selfId))
                        SectionCard(
                          title: 'Host controls',
                          subtitle: controller.notice ?? 'Only you can see these. Changes reach everyone instantly.',
                          leading: const Icon(
                            Icons.admin_panel_settings_outlined,
                          ),
                          child: HostControls(
                            session: session,
                            selfId: selfId!,
                            invitable: controller.invitable,
                            busyAction: controller.busyAction,
                            onInvite: controller.invite,
                            onModerate: controller.moderate,
                            onRetryPlayers: controller.loadPlayers,
                            playersFailed: controller.playersFailed,
                          ),
                        ),
                      SectionCard(
                        title: 'Audience chat',
                        subtitle: 'One room shared by hosts and viewers',
                        child: ChatPanel(
                          messages: controller.chat.messages,
                          canPost: signedIn,
                          sending: controller.chat.sending,
                          notice: controller.chat.notice,
                          onSend: controller.chat.send,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
