// Roster management for club managers: transfer, loan or release a player (queued and synced like all offline actions)
import 'package:flutter/material.dart';

import '../../components/layout/glassSheet.dart';

import '../../components/layout/appTopBar.dart';
import '../../components/roster/rosterActionForm.dart';
import '../../models/clubModel.dart';
import '../../state/appScope.dart';
import '../../state/club/clubController.dart';

class RosterActionScreen extends StatelessWidget {
  const RosterActionScreen({
    super.key,
    required this.controller,
    required this.member,
  });

  final ClubController controller;
  final RosterMember member;

  @override
  Widget build(BuildContext context) {
    final deps = AppScope.of(context);
    final options = controller.options;
    return Scaffold(
      appBar: AppTopBar(title: 'Manage ${member.name}'),
      body: GlassSheet(
        child: RosterActionForm(
          member: member,
          destinations: controller.destinations,
          windowText: options == null
              ? 'unknown (offline)'
              : '${options.windowOpen} to ${options.windowClose}',
          validate: controller.validate,
          onSubmit: (draft) async {
            await controller.submit(draft, deps.auth.user!.userId);
            if (!context.mounted) return;
            final online = deps.sync.isOnline;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  online
                      ? 'Roster change sent. Check the sync queue for the result.'
                      : 'Saved offline as pending. It will sync when you reconnect.',
                ),
              ),
            );
            Navigator.of(context).pop();
          },
        ),
      ),
    );
  }
}
