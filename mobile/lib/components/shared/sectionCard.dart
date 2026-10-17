// White soft-UI section card with a title, short subtitle and optional leading marker above its content
import 'package:flutter/material.dart';

import '../../theme/appTheme.dart';

class SectionCard extends StatelessWidget {
  const SectionCard({super.key, required this.title, required this.subtitle, required this.child, this.leading});

  final String title;
  final String subtitle;
  final Widget child;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(AppSpacing.radius), boxShadow: AppShadows.card),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, AppSpacing.xs),
            child: Row(children: [
              if (leading != null) ...[leading!, const SizedBox(width: AppSpacing.sm)],
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Semantics(header: true, child: Text(title, style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
                  Text(subtitle, style: textTheme.bodySmall),
                ]),
              ),
            ]),
          ),
          child,
        ],
      ),
    );
  }
}
