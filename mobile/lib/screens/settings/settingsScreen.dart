// Settings: change the backend server address (emulator vs phone LAN IP) and sign out
import 'package:flutter/material.dart';

import '../../components/layout/glassSheet.dart';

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
      setState(
        () => _message = 'Enter an address like http://192.168.1.20:8080',
      );
      return;
    }
    await deps.auth.updateServerUrl(value);
    await deps.sync.checkConnection();
    setState(
      () => _message = deps.sync.isOnline
          ? 'Saved. The server is reachable.'
          : 'Saved, but the server is not reachable yet.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Server settings')),
      body: GlassSheet(
        child: ListView(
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
            PrimaryButton(
              label: 'Save address',
              icon: Icons.save,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}
