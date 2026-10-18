// Bottom sheet showing an entity's dynamic QR code (served as PNG by the API) so another phone can scan it
import 'package:flutter/material.dart';

import '../../theme/appTheme.dart';

Future<void> showQrShareSheet(BuildContext context, {required Uri imageUrl, required String title}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) => Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.xl),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: AppSpacing.xs),
        Text('The code stays the same even when the match moves to replay or is postponed.',
            textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.muted)),
        const SizedBox(height: AppSpacing.md),
        Semantics(
          identifier: 'qr-image',
          label: 'Match QR code',
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            child: Image.network(
              imageUrl.toString(),
              width: 240,
              height: 240,
              errorBuilder: (context, _, _) => const SizedBox(width: 240, height: 240, child: Center(child: Text('QR code unavailable offline'))),
            ),
          ),
        ),
      ]),
    ),
  );
}
