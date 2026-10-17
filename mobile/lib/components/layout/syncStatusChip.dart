// Always-visible connection badge: glossy status dot with a text label and pending count; tapping opens the sync queue
import 'package:flutter/material.dart';

import '../../state/sync/syncController.dart';
import '../../theme/appTheme.dart';

class StatusDot extends StatelessWidget {
  const StatusDot({super.key, required this.light, required this.deep, this.size = 14});

  final Color light;
  final Color deep;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(center: const Alignment(-0.35, -0.4), radius: 0.9, colors: [light, deep]),
        boxShadow: [BoxShadow(color: deep.withValues(alpha: 0.45), blurRadius: 6, offset: const Offset(0, 1))],
      ),
      child: Align(
        alignment: const Alignment(-0.35, -0.45),
        child: Container(
          width: size * 0.32,
          height: size * 0.22,
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.7), borderRadius: BorderRadius.circular(size)),
        ),
      ),
    );
  }
}

class SyncStatusChip extends StatelessWidget {
  const SyncStatusChip({super.key, required this.status, required this.pendingCount, required this.onTap});

  final ConnectionStatus status;
  final int pendingCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (String label, Color text, Color light, Color deep) = switch (status) {
      ConnectionStatus.online => ('Online', AppColors.success, const Color(0xFF8BF25A), const Color(0xFF1C9A1C)),
      ConnectionStatus.offline => ('Offline', AppColors.danger, const Color(0xFFFF7070), const Color(0xFFB00000)),
      ConnectionStatus.syncing => ('Syncing', AppColors.warning, const Color(0xFFFFD36B), const Color(0xFFC27300)),
    };
    final spoken = pendingCount > 0 ? '$label, $pendingCount pending' : label;
    return Semantics(
      button: true,
      label: '$spoken. Open sync queue',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(right: AppSpacing.sm),
        child: Material(
          color: AppColors.card,
          shape: const StadiumBorder(),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppSpacing.minTouch - 8),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    StatusDot(light: light, deep: deep),
                    const SizedBox(width: AppSpacing.sm),
                    Text(label, style: TextStyle(color: text, fontWeight: FontWeight.w800, fontSize: 14)),
                    if (pendingCount > 0) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(color: AppColors.ink, borderRadius: BorderRadius.circular(10)),
                        child: Text('$pendingCount', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
