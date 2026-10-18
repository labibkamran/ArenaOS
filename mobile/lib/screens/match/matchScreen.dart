// Match detail: live scoreboard, pinned product, organizer scoring entry with corrections, and event timeline
import 'package:flutter/material.dart';

import '../../components/layout/appTopBar.dart';
import '../../components/match/eventTimeline.dart';
import '../../components/match/pinnedProductCard.dart';
import '../../components/layout/auroraCanvas.dart';
import '../../components/match/matchHero.dart';
import '../../components/shared/sectionCard.dart';
import '../../components/match/scoringPanel.dart';
import '../../components/match/watchLiveCard.dart';
import '../../components/shared/messageView.dart';
import '../../components/shared/noticeBanner.dart';
import '../../models/matchModel.dart';
import '../../state/appScope.dart';
import '../../state/match/matchController.dart';
import '../../theme/appTheme.dart';
import '../live/liveMatchScreen.dart';
import '../store/productScreen.dart';

class MatchScreen extends StatefulWidget {
  const MatchScreen({super.key, required this.matchId});

  final String matchId;

  @override
  State<MatchScreen> createState() => _MatchScreenState();
}

class _MatchScreenState extends State<MatchScreen> {
  MatchController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller ??= AppScope.of(context).matchController(widget.matchId)..load();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _confirmEnd(MatchController controller) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('End the match?'),
        content: const Text('The result will count in the standings. You can still correct individual events later.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('End match')),
        ],
      ),
    );
    if (confirmed == true) await controller.endMatch();
  }

  Future<void> _confirmCorrection(MatchController controller, MatchEvent event) async {
    final reason = TextEditingController(text: 'Disallowed by referee');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Correct event #${event.sequence}?'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('A correction is added to the log; the original event is kept for the audit trail.'),
          const SizedBox(height: AppSpacing.md),
          TextField(controller: reason, decoration: const InputDecoration(labelText: 'Reason')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Add correction')),
        ],
      ),
    );
    if (confirmed == true) await controller.correctEvent(event, reason.text.trim().isEmpty ? 'Correction' : reason.text.trim());
  }

  Future<void> _statusAction(MatchController controller, String type) async {
    final isReschedule = type == 'match_reschedule';
    final input = TextEditingController(text: isReschedule ? '' : 'Weather');
    String? error;
    final label = type.replaceFirst('match_', '');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(isReschedule ? 'Reschedule match' : '${label[0].toUpperCase()}${label.substring(1)} match?'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(isReschedule
                ? 'Enter the new kick-off in your local time. Clashes with other fixtures are checked by the server.'
                : 'Fans and the standings will see this status immediately.'),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: input,
              keyboardType: isReschedule ? TextInputType.datetime : TextInputType.text,
              decoration: InputDecoration(
                labelText: isReschedule ? 'New kick-off' : 'Reason',
                helperText: isReschedule ? 'Format YYYY-MM-DD HH:MM' : null,
                errorText: error,
              ),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Back')),
            FilledButton(
              onPressed: () {
                final problem = isReschedule ? controller.validateKickoff(input.text) : (input.text.trim().isEmpty ? 'Add a reason' : null);
                if (problem != null) {
                  setDialogState(() => error = problem);
                  return;
                }
                Navigator.pop(context, true);
              },
              child: const Text('Confirm'),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true) {
      if (isReschedule) {
        await controller.reschedule(input.text);
      } else {
        await controller.changeStatus(type, input.text.trim());
      }
      _showQueued('Match status update sent.');
    }
  }

  void _showQueued(String text) {
    final online = AppScope.of(context).sync.isOnline;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(online ? text : '$text Saved offline — it will sync when you reconnect.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller!;
    return Scaffold(
      appBar: AppTopBar(
        title: 'Match',
        actions: [
          Semantics(
            identifier: 'watch-live',
            child: TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: AppColors.ink),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => LiveMatchScreen(matchId: widget.matchId))),
              icon: const Icon(Icons.live_tv_rounded),
              label: const Text('Watch live'),
            ),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final detail = controller.detail;
          if (detail == null) {
            return controller.isLoading
                ? const MessageView.loading(title: 'Loading match…')
                : MessageView(icon: Icons.wifi_off, title: 'Match unavailable', message: controller.errorMessage, actionLabel: 'Retry', onAction: controller.load);
          }
          final summary = detail.summary;
          final pending = controller.pendingForMatch;
          return AuroraCanvas(
            child: RefreshIndicator(
              onRefresh: controller.load,
              child: ListView(
                padding: const EdgeInsets.only(bottom: AppSpacing.xl),
                children: [
                  MatchHero(match: summary, isLiveConnected: controller.isLive),
                  WatchLiveCard(
                    isLive: summary.isLive,
                    onOpen: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => LiveMatchScreen(matchId: widget.matchId))),
                  ),
                  if (controller.fromCache) const NoticeBanner(message: 'You are offline. Showing the last saved score.'),
                  if (pending.isNotEmpty)
                    NoticeBanner(message: '${pending.length} scoring change(s) pending. They sync when you are back online.'),
                  if (detail.pinnedProduct != null)
                    PinnedProductCard(
                      product: detail.pinnedProduct!,
                      onShop: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => ProductScreen(productId: detail.pinnedProduct!.productId)),
                      ),
                    ),
                  if (detail.canScore)
                    SectionCard(
                      title: 'Scoring entry',
                      subtitle: 'Changes sync instantly, or queue while offline.',
                      leading: const Icon(Icons.edit_note),
                      child: ScoringPanel(
                        status: summary.status,
                        homeName: summary.home.name,
                        awayName: summary.away.name,
                        eventTypes: detail.scoringEventTypes,
                        onStart: () async {
                          await controller.startMatch();
                          _showQueued('Kick-off recorded.');
                        },
                        onEnd: () => _confirmEnd(controller),
                        onStatusAction: (type) => _statusAction(controller, type),
                        onScore: (isHome, type) async {
                          await controller.recordScore(isHome ? summary.home.teamId : summary.away.teamId, type);
                          _showQueued('${type.replaceAll('_', ' ')} recorded for ${isHome ? summary.home.name : summary.away.name}.');
                        },
                      ),
                    ),
                  SectionCard(
                    title: 'Timeline',
                    subtitle: detail.events.isEmpty ? 'Nothing has happened yet.' : 'Newest first. Corrections keep the original event.',
                    leading: const Icon(Icons.timeline),
                    child: EventTimeline(
                      events: detail.events,
                      teamName: controller.teamName,
                      canCorrect: detail.canScore,
                      onCorrect: (event) => _confirmCorrection(controller, event),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
