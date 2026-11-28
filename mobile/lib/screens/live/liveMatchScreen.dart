// Match Live screen opened by arenaos://entity/{match} deep links: works signed out, shows live score and match chat
import 'package:flutter/material.dart';

import '../../components/layout/appTopBar.dart';
import '../../components/layout/auroraCanvas.dart';
import '../../components/live/chatPanel.dart';
import '../../components/live/liveScoreboard.dart';
import '../../components/live/liveVideoView.dart';
import '../../components/live/qrShareSheet.dart';
import '../../components/shared/messageView.dart';
import '../../components/shared/sectionCard.dart';
import '../../state/appScope.dart';
import '../../state/live/liveMatchController.dart';
import '../../theme/appTheme.dart';

class LiveMatchScreen extends StatefulWidget {
  const LiveMatchScreen({super.key, required this.matchId});

  final String matchId;

  @override
  State<LiveMatchScreen> createState() => _LiveMatchScreenState();
}

class _LiveMatchScreenState extends State<LiveMatchScreen> {
  LiveMatchController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller ??= AppScope.of(context).liveMatchController(widget.matchId)
      ..load();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  String _statusText(String status) => status == 'in_progress'
      ? 'LIVE'
      : status.replaceAll('_', ' ').toUpperCase();

  @override
  Widget build(BuildContext context) {
    final controller = _controller!;
    final signedIn = AppScope.of(context).auth.isSignedIn;
    return Semantics(
      identifier: 'match-live-screen',
      child: Scaffold(
        appBar: AppTopBar(
          title: 'Match Live',
          actions: [
            IconButton(
              tooltip: 'Share match QR code',
              icon: const Icon(Icons.qr_code_2_rounded),
              onPressed: () => showQrShareSheet(context, imageUrl: controller.qrImageUrl, title: 'Scan to watch this match'),
            ),
          ],
        ),
        body: AuroraCanvas(
          child: ListenableBuilder(
            listenable: Listenable.merge([controller, controller.chat]),
            builder: (context, _) {
              final score = controller.score;
              if (controller.loading) {
                return const MessageView.loading(title: 'Opening the match…');
              }
              if (score == null) {
                return MessageView(
                  icon: Icons.wifi_off_rounded,
                  title: 'Match unavailable',
                  message: controller.error,
                  actionLabel: 'Retry',
                  onAction: controller.load,
                );
              }
              return ListView(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.sm),
                    child: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: LiveVideoView(feed: controller.video, offlineText: 'No live video for this match yet'),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                    child: LiveScoreboard(
                      homeName: score.homeName,
                      awayName: score.awayName,
                      scoreText: score.scoreText,
                      statusText: _statusText(score.status),
                      isLive: score.isLive,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  SectionCard(
                    title: 'Live chat',
                    subtitle: signedIn
                        ? 'Messages are moderated before they appear.'
                        : 'Watching as a guest',
                    child: ChatPanel(
                      messages: controller.chat.messages,
                      canPost: signedIn,
                      sending: controller.chat.sending,
                      notice: controller.chat.notice,
                      onSend: controller.chat.send,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
