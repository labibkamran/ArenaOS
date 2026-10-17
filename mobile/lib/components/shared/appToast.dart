// Floating dark-glass toast with an icon, title, detail line and optional action; auto-dismisses after 4 seconds
import 'package:flutter/material.dart';

import '../../theme/appTheme.dart';

void showAppToast(
  BuildContext context, {
  required IconData icon,
  required Color iconColor,
  required String title,
  required String message,
  String? actionLabel,
  VoidCallback? onAction,
}) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Colors.transparent,
      elevation: 0,
      duration: const Duration(seconds: 4),
      padding: EdgeInsets.zero,
      margin: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.md),
      content: Semantics(
        liveRegion: true,
        child: Container(
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, 12, AppSpacing.sm, 12),
          decoration: BoxDecoration(
            color: AppColors.night.withValues(alpha: 0.94),
            borderRadius: BorderRadius.circular(AppSpacing.radius),
            border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
            boxShadow: const [BoxShadow(color: Color(0x400F172A), blurRadius: 24, offset: Offset(0, 10))],
          ),
          child: Row(children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(shape: BoxShape.circle, color: iconColor.withValues(alpha: 0.18)),
              child: Icon(icon, color: iconColor, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
                const SizedBox(height: 2),
                Text(message, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.onGlassMuted, fontSize: 14)),
              ]),
            ),
            if (actionLabel != null && onAction != null)
              TextButton(
                style: TextButton.styleFrom(foregroundColor: Colors.white, textStyle: const TextStyle(fontWeight: FontWeight.w800)),
                onPressed: () {
                  messenger.hideCurrentSnackBar();
                  onAction();
                },
                child: Text(actionLabel),
              ),
          ]),
        ),
      ),
    ),
  );
}
