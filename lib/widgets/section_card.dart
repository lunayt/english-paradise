import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// 统一的白色圆角卡片，可选渐变背景与点击水波纹。
class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.color,
    this.gradient,
    this.onTap,
    this.onLongPress,
    this.borderRadius = 24,
    this.shadows,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Gradient? gradient;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double borderRadius;
  final List<BoxShadow>? shadows;

  @override
  Widget build(BuildContext context) {
    final BorderRadius radius = BorderRadius.circular(borderRadius);

    if (onTap == null && onLongPress == null) {
      return Container(
        padding: padding,
        decoration: BoxDecoration(
          color: gradient == null ? (color ?? AppColors.surface) : null,
          gradient: gradient,
          borderRadius: radius,
          boxShadow: shadows ?? AppShadows.card,
        ),
        child: child,
      );
    }

    // 有阴影 + 点击时，把阴影放在外层 Container，水波纹放在 Material 内，
    // 否则白色背景会把 ripple 盖住。
    return Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: shadows ?? AppShadows.card,
      ),
      child: Material(
        color: gradient == null
            ? (color ?? AppColors.surface)
            : Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(gradient: gradient, borderRadius: radius),
          child: InkWell(
            onTap: onTap,
            onLongPress: onLongPress,
            borderRadius: radius,
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}
