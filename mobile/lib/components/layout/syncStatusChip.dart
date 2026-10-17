// Always-visible online/offline/syncing indicator with pending-action count; tapping opens the queue
import 'package:flutter/material.dart';

import '../../state/sync/syncController.dart';

class SyncStatusChip extends StatelessWidget {
  const SyncStatusChip({super.key, required this.status, required this.pendingCount, required this.onTap});

  final ConnectionStatus status;
  final int pendingCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (String label, IconData icon) = switch (status) {
      ConnectionStatus.online => ('Online', Icons.cloud_done),
      ConnectionStatus.offline => ('Offline', Icons.cloud_off),
      ConnectionStatus.syncing => ('Syncing', Icons.sync),
    };
    final text = pendingCount > 0 ? '$label · $pendingCount pending' : label;
    return Semantics(
      button: true,
      label: '$text. Open sync queue',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ActionChip(
          avatar: Icon(icon, size: 18),
          label: Text(text),
          onPressed: onTap,
          materialTapTargetSize: MaterialTapTargetSize.padded,
        ),
      ),
    );
  }
}
