import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// 页面统一背景：暖米色渐层 + 两个柔和的色块，让空白处不显得单调。
class AppBackground extends StatelessWidget {
  const AppBackground({super.key, required this.child, this.showBlobs = true});

  final Widget child;
  final bool showBlobs;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFF7EC), AppColors.bg, Color(0xFFF6FAFF)],
          stops: [0, 0.45, 1],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (showBlobs) ...[
            Positioned(
              top: -110,
              right: -80,
              child: _Blob(color: AppColors.orange, size: 260),
            ),
            Positioned(
              top: 120,
              left: -120,
              child: _Blob(color: AppColors.blue, size: 240),
            ),
          ],
          child,
        ],
      ),
    );
  }
}

class _Blob extends StatelessWidget {
  const _Blob({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              color.withValues(alpha: 0.16),
              color.withValues(alpha: 0.0),
            ],
          ),
        ),
      ),
    );
  }
}
