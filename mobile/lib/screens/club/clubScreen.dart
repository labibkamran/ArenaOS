// Club profile screen and the Club tab (own club for managers/players, club directory for others)
import 'package:flutter/material.dart';

import '../../components/club/clubInfoCard.dart';
import '../../components/club/rosterList.dart';
import '../../components/layout/appTopBar.dart';
import '../../components/shared/messageView.dart';
import '../../components/shared/noticeBanner.dart';
import '../../models/userModel.dart';
import '../../state/appScope.dart';
import '../../state/club/clubController.dart';
import '../../theme/appTheme.dart';
import '../roster/rosterActionScreen.dart';

class ClubTab extends StatelessWidget {
  const ClubTab({super.key, required this.user});

  final SessionUser user;

  @override
  Widget build(BuildContext context) {
    final clubId = user.clubId;
    if (clubId != null) return ClubProfileView(key: ValueKey(clubId), clubId: clubId);
    final clubs = AppScope.of(context).auth.home?.clubs ?? const [];
    if (clubs.isEmpty) return const MessageView(icon: Icons.groups_outlined, title: 'No clubs yet');
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      children: [
        for (final club in clubs)
          Card(
            child: ListTile(
              leading: const Icon(Icons.shield_outlined),
              title: Text(club.name),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ClubScreen(clubId: club.id))),
            ),
          ),
      ],
    );
  }
}

class ClubScreen extends StatelessWidget {
  const ClubScreen({super.key, required this.clubId});

  final String clubId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(appBar: const AppTopBar(title: 'Club profile'), body: ClubProfileView(clubId: clubId));
  }
}

class ClubProfileView extends StatefulWidget {
  const ClubProfileView({super.key, required this.clubId});

  final String clubId;

  @override
  State<ClubProfileView> createState() => _ClubProfileViewState();
}

class _ClubProfileViewState extends State<ClubProfileView> {
  ClubController? _controller;

  bool get _canManage {
    final user = AppScope.of(context).auth.user!;
    return user.role == 'super_admin' || (user.role == 'club_manager' && user.clubId == widget.clubId);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller ??= AppScope.of(context).clubController(widget.clubId)..load(withRosterOptions: _canManage);
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller!;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final club = controller.profile;
        if (club == null) {
          return controller.isLoading
              ? const MessageView.loading(title: 'Loading club…')
              : MessageView(
                  icon: Icons.wifi_off,
                  title: 'Club unavailable',
                  message: controller.errorMessage,
                  actionLabel: 'Retry',
                  onAction: () => controller.load(withRosterOptions: _canManage),
                );
        }
        return RefreshIndicator(
          onRefresh: () => controller.load(withRosterOptions: _canManage),
          child: ListView(
            padding: const EdgeInsets.only(bottom: AppSpacing.lg),
            children: [
              if (controller.fromCache) const NoticeBanner(message: 'You are offline. Showing the club profile saved on this device.'),
              ClubInfoCard(club: club),
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, 0),
                child: Text('Active roster (${club.roster.length})', style: Theme.of(context).textTheme.titleMedium),
              ),
              if (_canManage)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: AppSpacing.md),
                  child: Text('Tap the swap icon next to a player to transfer, loan or release them.'),
                ),
              RosterList(
                members: club.roster,
                canManage: _canManage,
                onManage: (member) => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => RosterActionScreen(controller: controller, member: member)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
