// One queued offline action with its pending/applied/rejected state and plain-language reason
import 'package:flutter/material.dart';

import '../../models/syncModel.dart';
import '../../theme/appTheme.dart';
import '../shared/statusLabel.dart';

class QueuedActionTile extends StatelessWidget {
  const QueuedActionTile({super.key, required this.action, required this.reason});

  final QueuedAction action;
  final String? reason;

  @override
  Widget build(BuildContext context) {
    final label = switch (action.status) {
      ActionStatus.pending => const StatusLabel(text: 'Pending', icon: Icons.schedule, color: AppColors.warning),
      ActionStatus.applied => const StatusLabel(text: 'Applied', icon: Icons.check_circle, color: AppColors.success),
      ActionStatus.rejected => const StatusLabel(text: 'Rejected', icon: Icons.cancel, color: AppColors.danger),
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(child: Text(action.description, style: Theme.of(context).textTheme.titleSmall)),
              label,
            ]),
            const SizedBox(height: AppSpacing.xs),
            Text('${action.type == 'score_event' ? 'Scoring' : 'Roster'} · queued ${action.queuedAt}', style: Theme.of(context).textTheme.bodySmall),
            if (reason != null) ...[const SizedBox(height: AppSpacing.xs), Text(reason!)],
          ],
        ),
      ),
    );
  }
}
