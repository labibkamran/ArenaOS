// Inline banner for cached-data notices, errors and successes (icon + text, never colour alone)
import 'package:flutter/material.dart';

import '../../theme/appTheme.dart';

enum NoticeKind { info, error, success }

class NoticeBanner extends StatelessWidget {
  const NoticeBanner({
    super.key,
    required this.message,
    this.kind = NoticeKind.info,
    this.margin = const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
  });

  final String message;
  final NoticeKind kind;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (IconData icon, Color background, Color foreground) = switch (kind) {
      NoticeKind.info => (Icons.cloud_off, scheme.secondaryContainer, scheme.onSecondaryContainer),
      NoticeKind.error => (Icons.error_outline, scheme.errorContainer, scheme.onErrorContainer),
      NoticeKind.success => (Icons.check_circle_outline, scheme.tertiaryContainer, scheme.onTertiaryContainer),
    };
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        margin: margin,
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(AppSpacing.radiusSm)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: foreground),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: Text(message, style: TextStyle(color: foreground))),
          ],
        ),
      ),
    );
  }
}
