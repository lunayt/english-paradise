import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/study_level.dart';
import '../theme/app_theme.dart';

/// 学习阶段横滑标签：全部 / 启蒙 / 幼儿园 / 一年级 … 五年级。
/// 频道页与首页共用，选中态使用频道主色。
class LevelChips extends StatelessWidget {
  const LevelChips({
    super.key,
    required this.selected,
    required this.onChanged,
    this.accent = AppColors.orange,
    this.includeAll = true,
    this.padding = const EdgeInsets.symmetric(horizontal: 20),
  });

  /// null 表示「全部阶段」。
  final StudyLevel? selected;
  final ValueChanged<StudyLevel?> onChanged;
  final Color accent;
  final bool includeAll;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final List<Widget> chips = <Widget>[];
    if (includeAll) {
      chips.add(_chip(context, label: '全部', value: null));
    }
    for (final StudyLevel level in StudyLevel.all) {
      chips.add(_chip(context, label: level.label, value: level));
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: padding,
      child: Row(
        children: [
          for (int i = 0; i < chips.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            chips[i],
          ],
        ],
      ),
    );
  }

  Widget _chip(
    BuildContext context, {
    required String label,
    required StudyLevel? value,
  }) {
    final bool active = selected?.key == value?.key;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.selectionClick();
        onChanged(value);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(
          color: active ? accent : AppColors.surface,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: active ? accent : AppColors.line, width: 1),
          boxShadow: active
              ? [
                  BoxShadow(
                    color: accent.withValues(alpha: 0.28),
                    blurRadius: 12,
                    offset: const Offset(0, 5),
                  ),
                ]
              : AppShadows.soft,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: active ? FontWeight.w800 : FontWeight.w600,
            color: active ? Colors.white : AppColors.ink,
          ),
        ),
      ),
    );
  }
}

/// 小号学习阶段徽标，用于内容卡片元信息。
class LevelBadge extends StatelessWidget {
  const LevelBadge({
    super.key,
    required this.label,
    this.color = AppColors.orange,
    this.dense = false,
  });

  final String label;
  final Color color;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: dense ? 7 : 9,
        vertical: dense ? 2 : 4,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: dense ? 10 : 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
