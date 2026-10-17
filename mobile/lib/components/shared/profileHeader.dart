// Centered glass profile header: large initials avatar with brand ring, name, subtitle and small info chips
import 'package:flutter/material.dart';

import '../../theme/appTheme.dart';

class ProfileHeader extends StatelessWidget {
  const ProfileHeader({super.key, required this.name, required this.subtitle, this.chips = const []});

  final String name;
  final String subtitle;
  final List<(IconData, String)> chips;

  @override
  Widget build(BuildContext context) {
    final brand = Theme.of(context).colorScheme.primary;
    final textTheme = Theme.of(context).textTheme;
    final initials = name.trim().split(RegExp(r'\s+')).where((part) => part.isNotEmpty).take(2).map((part) => part[0]).join().toUpperCase();
    return Container(
      margin: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, AppSpacing.sm),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.lg),
      decoration: AppGlass.card(radius: AppSpacing.radius + 4),
      child: Column(children: [
        Container(
          width: 96,
          height: 96,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(colors: [brand, AppColors.night], begin: Alignment.topLeft, end: Alignment.bottomRight),
            boxShadow: AppShadows.card,
          ),
          child: Container(
            alignment: Alignment.center,
            decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
            child: Text(initials, style: const TextStyle(color: AppColors.night, fontSize: 30, fontWeight: FontWeight.w800)),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Semantics(
          header: true,
          child: Text(name, textAlign: TextAlign.center, style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, color: AppColors.ink)),
        ),
        const SizedBox(height: 2),
        Text(subtitle, textAlign: TextAlign.center, style: textTheme.bodyMedium?.copyWith(color: AppColors.inkSoft)),
        if (chips.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final (icon, label) in chips)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.75),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(icon, size: 16, color: AppColors.ink),
                    const SizedBox(width: 6),
                    Flexible(child: Text(label, style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w600))),
                  ]),
                ),
            ],
          ),
        ],
      ]),
    );
  }
}
