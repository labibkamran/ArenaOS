// Receipt view after payment with a button to save the server-generated PDF
import 'package:flutter/material.dart';

import '../../components/layout/glassSheet.dart';

import '../../components/layout/appTopBar.dart';
import '../../components/shared/appToast.dart';
import '../../components/shared/noticeBanner.dart';
import '../../components/shared/primaryButton.dart';
import '../../components/store/receiptDetails.dart';
import '../../models/productModel.dart';
import '../../state/appScope.dart';
import '../../theme/appTheme.dart';

class ReceiptScreen extends StatefulWidget {
  const ReceiptScreen({super.key, required this.receipt});

  final OrderReceipt receipt;

  @override
  State<ReceiptScreen> createState() => _ReceiptScreenState();
}

class _ReceiptScreenState extends State<ReceiptScreen> {
  String? _savedPath;
  bool _saving = false;

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final path = await AppScope.of(context).store.saveReceipt(widget.receipt);
      if (!mounted) return;
      setState(() => _savedPath = path);
      showAppToast(
        context,
        icon: Icons.picture_as_pdf,
        iconColor: const Color(0xFF4ADE80),
        title: 'Receipt saved',
        message: path.contains('/Download/') ? 'Download › NaSCon › ${path.split('/').last}' : 'App storage › ${path.split('/').last}',
      );
    } catch (_) {
      if (!mounted) return;
      showAppToast(
        context,
        icon: Icons.error_outline,
        iconColor: const Color(0xFFFCA5A5),
        title: 'Could not save the receipt',
        message: 'Check storage space and try again.',
        actionLabel: 'Retry',
        onAction: _save,
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppTopBar(title: 'Receipt'),
      body: GlassSheet(
        child: ListView(
          padding: const EdgeInsets.only(bottom: AppSpacing.lg),
          children: [
            Semantics(
              liveRegion: true,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.lg, AppSpacing.md, AppSpacing.sm),
                child: Column(children: [
                  Container(
                    width: 84,
                    height: 84,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(colors: [Color(0xFF22C55E), AppColors.success], begin: Alignment.topLeft, end: Alignment.bottomRight),
                      boxShadow: [BoxShadow(color: AppColors.success.withValues(alpha: 0.35), blurRadius: 24, offset: const Offset(0, 8))],
                    ),
                    child: const Icon(Icons.check_rounded, color: Colors.white, size: 52),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Payment successful',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, color: AppColors.ink),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Thank you for your order. Your signed receipt is below.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.inkSoft),
                  ),
                ]),
              ),
            ),
            ReceiptDetails(receipt: widget.receipt),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: PrimaryButton(
                label: 'Download PDF receipt',
                icon: Icons.download,
                isBusy: _saving,
                onPressed: _save,
              ),
            ),
            if (_savedPath != null)
              NoticeBanner(
                message: _savedPath!.contains('/Download/')
                    ? 'Saved to Internal storage › Download › NaSCon › ${_savedPath!.split('/').last}. Open it from the Files app.'
                    : 'Saved to app storage (Android/data › files) as ${_savedPath!.split('/').last}.',
                kind: NoticeKind.success,
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Back to store'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
