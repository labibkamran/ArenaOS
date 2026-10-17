// Shared app bar that always shows the live sync status chip and opens the sync queue
import 'package:flutter/material.dart';

import '../../screens/sync/syncScreen.dart';
import '../../state/appScope.dart';
import 'syncStatusChip.dart';

class AppTopBar extends StatelessWidget implements PreferredSizeWidget {
  const AppTopBar({super.key, required this.title, this.actions = const []});

  final String title;
  final List<Widget> actions;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final sync = AppScope.of(context).sync;
    return AppBar(
      title: Text(title, overflow: TextOverflow.ellipsis),
      actions: [
        ...actions,
        ListenableBuilder(
          listenable: sync,
          builder: (context, _) => SyncStatusChip(
            status: sync.status,
            pendingCount: sync.pending.length,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SyncScreen())),
          ),
        ),
      ],
    );
  }
}
