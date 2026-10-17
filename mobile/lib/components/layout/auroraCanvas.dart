// Steel gradient canvas with soft, static colour blobs that glass cards refract (sits behind scrolling content)
import 'package:flutter/material.dart';

import '../../theme/appTheme.dart';

class AuroraCanvas extends StatelessWidget {
  const AuroraCanvas({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final brand = Theme.of(context).colorScheme.primary;
    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [AppColors.steel, Color(0xFF7586A3), Color(0xFFA9B6CA)],
              stops: [0, 0.5, 1],
            ),
          ),
        ),
        IgnorePointer(
          child: Stack(children: [
            _Blob(alignment: const Alignment(1.3, -0.35), size: 420, color: brand.withValues(alpha: 0.55)),
            const _Blob(alignment: Alignment(-1.4, 0.15), size: 460, color: Color(0x80FFFFFF)),
            const _Blob(alignment: Alignment(1.2, 0.8), size: 380, color: Color(0x66B4161B)),
            _Blob(alignment: const Alignment(-1.0, 1.2), size: 420, color: brand.withValues(alpha: 0.35)),
          ]),
        ),
        child,
      ],
    );
  }
}

class _Blob extends StatelessWidget {
  const _Blob({required this.alignment, required this.size, required this.color});

  final Alignment alignment;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
        ),
      ),
    );
  }
}
