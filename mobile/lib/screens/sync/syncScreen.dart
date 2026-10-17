// Sync queue: connection status, pending actions, per-action results with reasons, manual sync and clear
import 'package:flutter/material.dart';

import '../../components/layout/glassSheet.dart';

import '../../components/shared/messageView.dart';
import '../../components/shared/noticeBanner.dart';
import '../../components/shared/primaryButton.dart';
import '../../components/sync/queuedActionTile.dart';
import '../../models/syncModel.dart';
import '../../state/appScope.dart';
import '../../state/shared/errorText.dart';
import '../../state/sync/syncController.dart';
import '../../theme/appTheme.dart';

class SyncScreen extends StatelessWidget {
  const SyncScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final sync = AppScope.of(context).sync;
    return Scaffold(
      appBar: AppBar(title: const Text('Sync queue')),
      body: GlassSheet(
        child: ListenableBuilder(
          listenable: sync,
          builder: (context, _) {
            final statusText = switch (sync.status) {
              ConnectionStatus.online => 'Online — changes sync automatically.',
              ConnectionStatus.offline => 'Offline — changes are saved on this device and sync when you reconnect.',
              ConnectionStatus.syncing => 'Syncing your queued changes…',
            };
            return ListView(
              padding: const EdgeInsets.only(bottom: AppSpacing.lg),
              children: [
                NoticeBanner(
                  message: statusText,
                  kind: sync.isOnline ? NoticeKind.success : NoticeKind.info,
                ),
                if (sync.lastSyncMessage != null)
                  NoticeBanner(message: sync.lastSyncMessage!),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: PrimaryButton(
                    label: sync.pending.isEmpty
                        ? 'Nothing to sync'
                        : 'Sync ${sync.pending.length} pending now',
                    icon: Icons.sync,
                    isBusy: sync.status == ConnectionStatus.syncing,
                    onPressed: sync.pending.isEmpty ? null : sync.syncNow,
                  ),
                ),
                if (sync.actions.isEmpty)
                  const MessageView(
                    icon: Icons.done_all,
                    title: 'Queue is empty',
                    message: 'Scoring and roster changes appear here until they sync.',
                  ),
                for (final action in sync.actions.reversed)
                  QueuedActionTile(
                    action: action,
                    reason: action.status == ActionStatus.rejected
                        ? describeCode(action.errorCode)
                        : null,
                  ),
                if (sync.finished.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: OutlinedButton.icon(
                      onPressed: sync.clearFinished,
                      icon: const Icon(Icons.clear_all),
                      label: const Text('Clear finished actions'),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
