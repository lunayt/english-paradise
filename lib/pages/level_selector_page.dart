import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../data/content_repository.dart';
import '../models/study_level.dart';
import '../providers/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/app_background.dart';

/// 学习阶段选择页：启蒙 / 幼儿园 / 一至五年级。
/// 选中即写入本地偏好并返回首页。
class LevelSelectorPage extends StatelessWidget {
  const LevelSelectorPage({super.key});

  @override
  Widget build(BuildContext context) {
    final AppState app = context.watch<AppState>();
    final ContentRepository repo = context.watch<ContentRepository>();
    final Map<String, int> counts = repo.countByLevel();

    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.of(context).maybePop(),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          shape: BoxShape.circle,
                          boxShadow: AppShadows.soft,
                        ),
                        child: const Icon(
                          Icons.arrow_back_ios_new_rounded,
                          size: 17,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Text(
                      '学习阶段',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 22),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '宝贝在哪个阶段？',
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                          letterSpacing: -0.6,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        '从启蒙、幼儿园到五年级，内容会按阶段精选',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.muted,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 26),
                  physics: const BouncingScrollPhysics(),
                  children: [
                    const _SectionLabel(
                      title: '学前启蒙',
                      subtitle: '0–6 岁 · 磨耳朵、亲子共玩',
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 182,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (
                            int i = 0;
                            i < StudyLevel.preschool.length;
                            i++
                          ) ...[
                            if (i > 0) const SizedBox(width: 12),
                            Expanded(
                              child: _LevelCard(
                                level: StudyLevel.preschool[i],
                                selected:
                                    app.level.key ==
                                    StudyLevel.preschool[i].key,
                                count: counts[StudyLevel.preschool[i].key] ?? 0,
                                large: true,
                                onTap: () =>
                                    _select(context, StudyLevel.preschool[i]),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    const _SectionLabel(
                      title: '小学阶段',
                      subtitle: '一至五年级 · 课内同步与分级阅读',
                    ),
                    const SizedBox(height: 10),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 12,
                            // 固定高度，避免系统字体放大时卡片内容溢出。
                            mainAxisExtent: 168,
                          ),
                      itemCount: StudyLevel.grades.length,
                      itemBuilder: (BuildContext context, int index) {
                        final StudyLevel level = StudyLevel.grades[index];
                        return _LevelCard(
                          level: level,
                          selected: app.level.key == level.key,
                          count: counts[level.key] ?? 0,
                          onTap: () => _select(context, level),
                        );
                      },
                    ),
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.check_circle_rounded,
                          size: 14,
                          color: AppColors.muted,
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            '当前阶段：${app.level.fullLabel} · 随时可以更换',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppColors.muted,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _select(BuildContext context, StudyLevel level) async {
    HapticFeedback.mediumImpact();
    await context.read<AppState>().setLevel(level);
    if (context.mounted) Navigator.of(context).pop();
  }
}

class _LevelCard extends StatelessWidget {
  const _LevelCard({
    required this.level,
    required this.selected,
    required this.count,
    required this.onTap,
    this.large = false,
  });

  final StudyLevel level;
  final bool selected;
  final int count;
  final VoidCallback onTap;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final Color color = LevelStyle.colorOf(level.key);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        padding: EdgeInsets.all(large ? 16 : 14),
        decoration: BoxDecoration(
          gradient: selected
              ? LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [color, Color.lerp(color, Colors.black, 0.14)!],
                )
              : LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [color.withValues(alpha: 0.13), Colors.white],
                ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: selected ? color : color.withValues(alpha: 0.18),
            width: selected ? 2 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: selected ? 0.3 : 0.08),
              blurRadius: selected ? 20 : 12,
              offset: Offset(0, selected ? 10 : 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: large ? 48 : 42,
                  height: large ? 48 : 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected
                        ? Colors.white.withValues(alpha: 0.22)
                        : color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Text(
                    level.emoji,
                    style: TextStyle(fontSize: large ? 25 : 21, height: 1),
                  ),
                ),
                const Spacer(),
                if (selected)
                  Container(
                    width: 24,
                    height: 24,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.check_rounded, size: 16, color: color),
                  ),
              ],
            ),
            const Spacer(),
            Text(
              level.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: large ? 21 : 18,
                fontWeight: FontWeight.w800,
                color: selected ? Colors.white : AppColors.ink,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              level.englishName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.3,
                color: selected
                    ? Colors.white.withValues(alpha: 0.82)
                    : AppColors.muted,
              ),
            ),
            SizedBox(height: large ? 8 : 6),
            Text(
              level.description,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w500,
                color: selected
                    ? Colors.white.withValues(alpha: 0.9)
                    : AppColors.muted,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? Colors.white.withValues(alpha: 0.2)
                        : color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Text(
                    '$count 个内容',
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      color: selected ? Colors.white : color,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 10.5,
                color: AppColors.muted,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
