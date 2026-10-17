// Receipt view after payment with a button to save the server-generated PDF
import 'package:flutter/material.dart';

import '../../components/layout/glassSheet.dart';

import '../../components/layout/appTopBar.dart';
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
    final path = await AppScope.of(context).store.saveReceipt(widget.receipt);
    if (!mounted) return;
    setState(() {
      _savedPath = path;
      _saving = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppTopBar(title: 'Receipt'),
      body: GlassSheet(
        child: ListView(
          padding: const EdgeInsets.only(bottom: AppSpacing.lg),
          children: [
            const NoticeBanner(
              message: 'Payment successful. Thank you for your order!',
              kind: NoticeKind.success,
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
                message: 'Saved to $_savedPath',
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
