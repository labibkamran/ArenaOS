// Aurora backdrop with one large glass sheet that holds a detail or form screen's content
import 'package:flutter/material.dart';

import '../../theme/appTheme.dart';
import 'auroraCanvas.dart';

class GlassSheet extends StatelessWidget {
  const GlassSheet({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AuroraCanvas(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Container(
          decoration: AppGlass.card(radius: AppSpacing.radius + 4),
          clipBehavior: Clip.antiAlias,
          child: Theme(data: AppGlass.content(Theme.of(context)), child: child),
        ),
      ),
    );
  }
}
