// Profile tab: who is signed in (name, role, organisation), sync queue and server shortcuts, and a separated sign-out
import 'package:flutter/material.dart';

import '../../components/layout/auroraCanvas.dart';
import '../../components/live/creatorStudioCard.dart';
import '../../components/shared/appToast.dart';
import '../../components/shared/profileHeader.dart';
import '../../components/shared/sectionCard.dart';

import '../../state/appScope.dart';
import '../../state/shared/errorText.dart';
import '../../theme/appTheme.dart';
import '../live/costreamScreen.dart';
import '../live/goLiveScreen.dart';
import '../settings/settingsScreen.dart';
import '../sync/syncScreen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _signOut(BuildContext context) async {
    final auth = AppScope.of(context).auth;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text(
          'Queued offline changes stay on this phone and sync after you sign in again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Stay signed in'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
    if (confirmed == true) await auth.signOut();
  }

  Future<void> _startCostream(BuildContext context) async {
    try {
      final session = await AppScope.of(context).live.startCostream();
      if (!context.mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => CostreamScreen(sessionId: session.sessionId)));
    } catch (error) {
      if (context.mounted) {
        showAppToast(context, icon: Icons.error_outline, iconColor: AppColors.onGlassError, title: 'Could not start the co-stream', message: describeError(error));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final deps = AppScope.of(context);
    final user = deps.auth.user!;
    final tenant = deps.auth.home?.tenant?.name ?? 'Your organisation';
    return AuroraCanvas(
      child: ListView(
        padding: const EdgeInsets.only(bottom: AppSpacing.xl),
        children: [
          ProfileHeader(
            name: user.displayName,
            subtitle: user.email,
            chips: [(Icons.verified_user_outlined, user.roleLabel), (Icons.apartment, tenant)],
          ),
          if (user.playerId != null)
            ListenableBuilder(
              listenable: deps.broadcast,
              builder: (context, _) => CreatorStudioCard(
                isLive: deps.broadcast.isLive,
                onGoLive: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const GoLiveScreen())),
                onStartCostream: () => _startCostream(context),
              ),
            ),
          ListenableBuilder(
            listenable: deps.sync,
            builder: (context, _) => SectionCard(
              title: 'This phone',
              subtitle: 'Offline changes and the server this app talks to.',
              leading: const Icon(Icons.phone_android),
              child: Column(children: [
                ListTile(
                  leading: const Icon(Icons.sync, color: AppColors.ink),
                  title: const Text('Sync queue', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
                  subtitle: Text(
                    deps.sync.pending.isEmpty ? 'Everything is synced' : '${deps.sync.pending.length} change(s) waiting to sync',
                    style: const TextStyle(color: AppColors.inkSoft),
                  ),
                  trailing: const Icon(Icons.chevron_right, color: AppColors.ink),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SyncScreen())),
                ),
                const Divider(height: 1, indent: AppSpacing.md, endIndent: AppSpacing.md),
                ListTile(
                  leading: const Icon(Icons.dns_outlined, color: AppColors.ink),
                  title: const Text('Server address', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
                  subtitle: Text(deps.auth.serverUrl, style: const TextStyle(color: AppColors.inkSoft)),
                  trailing: const Icon(Icons.chevron_right, color: AppColors.ink),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
                ),
                const SizedBox(height: AppSpacing.sm),
              ]),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.danger,
                backgroundColor: Colors.white.withValues(alpha: 0.85),
                side: const BorderSide(color: AppColors.danger, width: 1.5),
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: () => _signOut(context),
              icon: const Icon(Icons.logout),
              label: const Text('Sign out', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }
}
