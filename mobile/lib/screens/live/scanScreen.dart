// QR scanner: reads ArenaOS short links (/q/{code}) or arenaos:// links, resolves them on the server and opens the right screen
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../components/layout/appTopBar.dart';
import '../../models/liveModel.dart';
import '../../state/appScope.dart';
import '../../state/shared/errorText.dart';
import '../../theme/appTheme.dart';
import 'costreamScreen.dart';
import 'liveMatchScreen.dart';

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  final _scanner = MobileScannerController(formats: const [BarcodeFormat.qrCode]);
  bool _resolving = false;
  String? _message;

  @override
  void dispose() {
    _scanner.dispose();
    super.dispose();
  }

  Future<DeepLinkTarget?> _resolve(String raw) async {
    final direct = DeepLinkTarget.parse(raw);
    if (direct != null) return direct;
    final code = RegExp(r'/q/([A-Za-z0-9_.-]+)$').firstMatch(raw)?.group(1);
    if (code == null) return null;
    final scan = await AppScope.of(context).live.scan(code);
    return DeepLinkTarget.parse('arenaos://entity/${scan['entity_id']}');
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    final raw = capture.barcodes.firstOrNull?.rawValue;
    if (raw == null || _resolving) return;
    setState(() {
      _resolving = true;
      _message = 'Opening…';
    });
    try {
      final target = await _resolve(raw);
      if (!mounted) return;
      final Widget? screen = switch (target?.kind) {
        LinkKind.match => LiveMatchScreen(matchId: target!.id),
        LinkKind.costream => CostreamScreen(sessionId: target!.id),
        _ => null,
      };
      if (screen == null) {
        setState(() => _message = target == null ? 'This is not a ArenaOS code.' : 'Player and club pages open on the web player for now.');
      } else {
        await Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => screen));
        return;
      }
    } catch (error) {
      if (mounted) setState(() => _message = describeError(error));
    }
    if (mounted) setState(() => _resolving = false);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      identifier: 'scan-screen',
      child: Scaffold(
        backgroundColor: AppColors.night,
        appBar: AppTopBar(
          title: 'Scan QR code',
          actions: [IconButton(tooltip: 'Toggle torch', onPressed: _scanner.toggleTorch, icon: const Icon(Icons.flashlight_on_outlined))],
        ),
        body: Stack(fit: StackFit.expand, children: [
          MobileScanner(
            controller: _scanner,
            onDetect: _onDetect,
            errorBuilder: (context, error) => Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Text('Camera unavailable. Allow camera access for ArenaOS in Android settings.',
                    textAlign: TextAlign.center, style: text.bodyLarge?.copyWith(color: AppColors.onGlass)),
              ),
            ),
          ),
          Center(
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(border: Border.all(color: AppColors.onGlass, width: 3), borderRadius: BorderRadius.circular(AppSpacing.radius)),
            ),
          ),
          Positioned(
            left: AppSpacing.md,
            right: AppSpacing.md,
            bottom: AppSpacing.xl,
            child: Semantics(
              liveRegion: true,
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(color: AppColors.night.withValues(alpha: 0.85), borderRadius: BorderRadius.circular(AppSpacing.radius)),
                child: Text(_message ?? 'Point at a match poster or co-stream QR code.', textAlign: TextAlign.center, style: text.bodyMedium?.copyWith(color: AppColors.onGlass)),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
