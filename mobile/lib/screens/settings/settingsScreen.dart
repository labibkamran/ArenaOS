// Settings: change the backend server address (emulator vs phone LAN IP) and sign out
import 'package:flutter/material.dart';

import '../../components/shared/noticeBanner.dart';
import '../../components/shared/primaryButton.dart';
import '../../state/appScope.dart';
import '../../theme/appTheme.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  TextEditingController? _url;
  String? _message;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _url ??= TextEditingController(text: AppScope.of(context).auth.serverUrl);
  }

  @override
  void dispose() {
    _url?.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final deps = AppScope.of(context);
    final value = _url!.text.trim();
    if (!RegExp(r'^https?://[^\s/]+').hasMatch(value)) {
      setState(() => _message = 'Enter an address like http://192.168.1.20:8080');
      return;
    }
    await deps.auth.updateServerUrl(value);
    await deps.sync.checkConnection();
    setState(() => _message = deps.sync.isOnline ? 'Saved. The server is reachable.' : 'Saved, but the server is not reachable yet.');
  }

  @override
  Widget build(BuildContext context) {
    final auth = AppScope.of(context).auth;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          TextField(
            controller: _url,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'Server address',
              helperText: 'Emulator: http://10.0.2.2:8080 · Phone: http://<laptop LAN IP>:8080',
            ),
          ),
          if (_message != null) NoticeBanner(message: _message!),
          const SizedBox(height: AppSpacing.md),
          PrimaryButton(label: 'Save address', icon: Icons.save, onPressed: _save),
          if (auth.isSignedIn) ...[
            const SizedBox(height: AppSpacing.lg),
            Text('Signed in as ${auth.user!.displayName} (${auth.user!.roleLabel})'),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              icon: const Icon(Icons.logout),
              label: const Text('Sign out'),
              onPressed: () async {
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Sign out?'),
                    content: const Text('Queued offline actions stay on this device and sync after you sign in again.'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
                      FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sign out')),
                    ],
                  ),
                );
                if (confirmed != true || !context.mounted) return;
                await auth.signOut();
                if (context.mounted) Navigator.of(context).popUntil((route) => route.isFirst);
              },
            ),
          ],
        ],
      ),
    );
  }
}
