// Full-bleed background photo with a steel readability scrim; falls back to a steel aurora gradient if the image is missing
import 'package:flutter/material.dart';

import '../../theme/appTheme.dart';

class PhotoBackdrop extends StatelessWidget {
  const PhotoBackdrop({super.key, required this.asset, required this.child});

  final String asset;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          asset,
          fit: BoxFit.cover,
          excludeFromSemantics: true,
          errorBuilder: (context, error, stackTrace) => const _AuroraFallback(),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0, 0.38, 0.62, 1],
              colors: [Color(0x801B2A44), Color(0x001B2A44), Color(0x1A1B2A44), Color(0x991B2A44)],
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _AuroraFallback extends StatelessWidget {
  const _AuroraFallback();

  @override
  Widget build(BuildContext context) {
    final brand = Theme.of(context).colorScheme.primary;
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2E3C55), AppColors.steel, Color(0xFF8394AE)],
        ),
      ),
      child: Stack(children: [
        Positioned(top: -80, right: -60, child: _Blob(color: brand.withValues(alpha: 0.45), size: 280)),
        Positioned(bottom: 120, left: -90, child: _Blob(color: Colors.white.withValues(alpha: 0.18), size: 320)),
      ]),
    );
  }
}

class _Blob extends StatelessWidget {
  const _Blob({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
      ),
    );
  }
}
