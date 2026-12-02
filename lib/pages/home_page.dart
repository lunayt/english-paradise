import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../data/content_repository.dart';
import '../models/content_item.dart';
import '../providers/app_state.dart';
import '../routes.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/app_background.dart';
import '../widgets/progress_ring.dart';
import '../widgets/section_card.dart';

/// 首页：年级、打卡、五大模块入口、我的学习。
/// 视觉上是整套 App 的「门面」，因此配色和留白比其他页面更宽松。
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  @override
  Widget build(BuildContext context) {
    final AppState app = context.watch<AppState>();
    final ContentRepository repo = context.watch<ContentRepository>();
    final List<CategoryInfo> categories = repo.categories;
    final Map<String, int> counts = repo.countByCategory();
    final DateTime now = DateTime.now();

    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          bottom: false,
          child: RefreshIndicator(
            color: AppColors.orange,
            onRefresh: () => app.refreshStats(),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 36),
              children: [
                _buildHeader(context, app, now),
                const SizedBox(height: 14),
                _buildLevelBar(context, app),
                const SizedBox(height: 16),
                _buildTodayCard(context, app),
                const SizedBox(height: 26),
                _buildSectionTitle(
                  '五大乐园',
                  subtitle: '按${app.level.label}精选 · 点开就能看',
                ),
                const SizedBox(height: 12),
                _buildModules(context, categories, counts),
                const SizedBox(height: 26),
                _buildStudyEntry(context, app),
                const SizedBox(height: 16),
                _buildParentTip(),
                const SizedBox(height: 18),
                const Center(
                  child: Text(
                    '🔒 学习数据只保存在本机 · 无需登录',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.muted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, AppState app, DateTime now) {
    return Row(
      children: [
        GestureDetector(
          onTap: () => _showRenameDialog(context, app),
          child: Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              gradient: AppColors.sunshineGradient,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppColors.orange.withValues(alpha: 0.32),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: const Text('🦊', style: TextStyle(fontSize: 28)),
          ),
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${greetingFor(now)}，',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  Flexible(
                    child: Text(
                      app.childName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  const SizedBox(width: 5),
                  const Icon(
                    Icons.edit_rounded,
                    size: 13,
                    color: AppColors.muted,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        _StreakPill(days: app.streakDays),
      ],
    );
  }

  Widget _buildLevelBar(BuildContext context, AppState app) {
    return SectionCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      borderRadius: 18,
      shadows: AppShadows.soft,
      onTap: () async {
        await Navigator.of(context).pushNamed(AppRoutes.levelSelector);
        if (context.mounted) await context.read<AppState>().refreshStats();
      },
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: LevelStyle.softOf(app.level.key),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              LevelStyle.iconOf(app.level.key),
              size: 19,
              color: LevelStyle.colorOf(app.level.key),
            ),
          ),
          const SizedBox(width: 10),
          const Text(
            '当前阶段',
            style: TextStyle(
              fontSize: 12.5,
              color: AppColors.muted,
              fontWeight: FontWeight.w600,
            ),
          ),
          const Spacer(),
          Text(
            app.level.label,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(width: 4),
          const Icon(
            Icons.keyboard_arrow_right_rounded,
            size: 20,
            color: AppColors.muted,
          ),
        ],
      ),
    );
  }

  Widget _buildTodayCard(BuildContext context, AppState app) {
    final bool started = app.todaySeconds > 0;
    final int percent = (app.dailyProgress * 100).round();

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 16, 18),
      decoration: BoxDecoration(
        gradient: AppColors.warmGradient,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: AppColors.orange.withValues(alpha: 0.34),
            blurRadius: 28,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      '今日学习',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 6),
                    if (!started)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          '待开始',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      started ? '${app.todayMinutes}' : '0',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 38,
                        height: 1,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1,
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.only(bottom: 5, left: 4),
                      child: Text(
                        '分钟',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  started
                      ? '目标 ${AppState.dailyGoalMinutes} 分钟 · 连续 ${app.streakDays} 天'
                      : '从一首儿歌开始，点亮今天的英语时间',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          ProgressRing(
            value: app.dailyProgress,
            size: 88,
            strokeWidth: 9,
            colors: const [Color(0xFFFFFFFF), Color(0xFFFFE2B8)],
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$percent%',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                  ),
                ),
                Text(
                  '今日目标',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.75),
                    fontSize: 8.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title, {String? subtitle}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
            letterSpacing: -0.2,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AppColors.muted,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildModules(
    BuildContext context,
    List<CategoryInfo> categories,
    Map<String, int> counts,
  ) {
    if (categories.isEmpty) {
      return const SectionCard(
        child: Text('内容清单为空，请检查 assets/data/content_manifest.json'),
      );
    }

    final List<CategoryInfo> topRow = categories.take(3).toList();
    final List<CategoryInfo> bottomRow = categories.skip(3).take(3).toList();

    return Column(
      children: [
        SizedBox(
          height: 138,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (int i = 0; i < topRow.length; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: _MiniModuleCard(
                    category: topRow[i],
                    count: counts[topRow[i].key] ?? 0,
                    onTap: () => _openCategory(context, topRow[i]),
                  ),
                ),
              ],
              // 少于 3 个频道时用占位保持布局不拉伸。
              for (int i = topRow.length; i < 3; i++) ...[
                const SizedBox(width: 10),
                const Expanded(child: SizedBox()),
              ],
            ],
          ),
        ),
        if (bottomRow.isNotEmpty) ...[
          const SizedBox(height: 10),
          for (int i = 0; i < bottomRow.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            _WideModuleCard(
              category: bottomRow[i],
              count: counts[bottomRow[i].key] ?? 0,
              onTap: () => _openCategory(context, bottomRow[i]),
            ),
          ],
        ],
      ],
    );
  }

  Future<void> _openCategory(
    BuildContext context,
    CategoryInfo category,
  ) async {
    if (category.key == 'parentchild') {
      await Navigator.of(context).pushNamed(AppRoutes.parentKids);
    } else {
      await Navigator.of(
        context,
      ).pushNamed(AppRoutes.category, arguments: category);
    }
    if (context.mounted) {
      await context.read<AppState>().refreshStats();
    }
  }

  Widget _buildStudyEntry(BuildContext context, AppState app) {
    return SectionCard(
      padding: const EdgeInsets.all(16),
      borderRadius: 22,
      onTap: () async {
        await Navigator.of(context).pushNamed(AppRoutes.records);
        if (context.mounted) await context.read<AppState>().refreshStats();
      },
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              gradient: AppColors.skyGradient,
              borderRadius: BorderRadius.circular(15),
            ),
            child: const Icon(
              Icons.insights_rounded,
              color: Colors.white,
              size: 25,
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '我的学习',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  app.weekSeconds > 0
                      ? '本周已学 ${formatMinutes(app.weekSeconds)} · 看看这 7 天'
                      : '还没有学习记录，去创造第一条吧',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.muted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.chevron_right_rounded,
            color: AppColors.muted,
            size: 22,
          ),
        ],
      ),
    );
  }

  Widget _buildParentTip() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.yellowSoft.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFFFE9AE)),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('💡', style: TextStyle(fontSize: 16)),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              '小提示：每天 20 分钟，比周末一次学 2 小时更有效。',
              style: TextStyle(
                fontSize: 12,
                height: 1.5,
                color: Color(0xFF8A6A1F),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showRenameDialog(BuildContext context, AppState app) async {
    final TextEditingController controller = TextEditingController(
      text: app.childName,
    );
    final String? name = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: const Text(
            '给宝贝起个昵称',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
          ),
          content: TextField(
            controller: controller,
            autofocus: true,
            maxLength: 10,
            textInputAction: TextInputAction.done,
            decoration: const InputDecoration(
              hintText: '例如：朵朵',
              counterText: '',
            ),
            onSubmitted: (String value) =>
                Navigator.of(dialogContext).pop(value),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('取消'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size(88, 42),
                backgroundColor: AppColors.orange,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(controller.text),
              child: const Text('保存'),
            ),
          ],
        );
      },
    );
    controller.dispose();
    if (name != null && name.trim().isNotEmpty) {
      await app.setChildName(name);
      HapticFeedback.lightImpact();
    }
  }
}

class _StreakPill extends StatelessWidget {
  const _StreakPill({required this.days});

  final int days;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(30),
        boxShadow: AppShadows.soft,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('🔥', style: TextStyle(fontSize: 14)),
          const SizedBox(width: 4),
          Text(
            '$days 天',
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniModuleCard extends StatelessWidget {
  const _MiniModuleCard({
    required this.category,
    required this.count,
    required this.onTap,
  });

  final CategoryInfo category;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final CategoryStyle style = CategoryStyle.of(category.key);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [style.softColor, Colors.white],
            ),
            borderRadius: BorderRadius.circular(24),
            boxShadow: AppShadows.card,
            border: Border.all(color: style.color.withValues(alpha: 0.10)),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: AppShadows.soft,
                      ),
                      child: Icon(style.icon, color: style.color, size: 23),
                    ),
                    const Spacer(),
                    Text(
                      '$count',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: style.color.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                Text(
                  category.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  style.slogan,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    height: 1.3,
                    fontWeight: FontWeight.w500,
                    color: AppColors.muted.withValues(alpha: 0.95),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WideModuleCard extends StatelessWidget {
  const _WideModuleCard({
    required this.category,
    required this.count,
    required this.onTap,
  });

  final CategoryInfo category;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final CategoryStyle style = CategoryStyle.of(category.key);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Ink(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(22),
            boxShadow: AppShadows.card,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [style.softColor, Colors.white],
                    ),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: style.color.withValues(alpha: 0.16),
                    ),
                  ),
                  child: Icon(style.icon, color: style.color, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            category.name,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            style.englishName,
                            style: const TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${style.slogan} · $count 个内容',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.muted,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.muted,
                  size: 22,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
