// Liquid-glass surface: backdrop blur, contrast-safe tint, bright edge highlight and soft inner glow
import 'dart:ui';

import 'package:flutter/material.dart';

import '../../theme/appTheme.dart';

enum GlassTone { light, dark }

class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.tone = GlassTone.light,
    this.radius = AppSpacing.radius + 8,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
  });

  final Widget child;
  final GlassTone tone;
  final double radius;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final isLight = tone == GlassTone.light;
    final tint = isLight
        ? Colors.white.withValues(alpha: 0.82)
        : AppColors.night.withValues(alpha: 0.40);
    final shape = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: shape,
        boxShadow: const [
          BoxShadow(
            color: Color(0x33111827),
            blurRadius: 40,
            offset: Offset(0, 18),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: shape,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
          child: Stack(
            children: [
              Positioned.fill(child: ColoredBox(color: tint)),
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: shape,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        stops: const [0, 0.35, 1],
                        colors: [
                          Colors.white.withValues(alpha: isLight ? 0.55 : 0.22),
                          Colors.white.withValues(alpha: isLight ? 0 : 0.04),
                          Colors.white.withValues(alpha: isLight ? 0.12 : 0.08),
                        ],
                      ),
                      border: Border.all(
                        color: Colors.white.withValues(
                          alpha: isLight ? 0.9 : 0.34,
                        ),
                        width: 1.2,
                      ),
                    ),
                  ),
                ),
              ),
              Padding(padding: padding, child: child),
            ],
          ),
        ),
      ),
    );
  }
}
