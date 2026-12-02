import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../data/content_repository.dart';
import '../models/content_item.dart';
import '../models/study_level.dart';
import '../providers/app_state.dart';
import '../services/study_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/app_background.dart';
import '../widgets/section_card.dart';

/// 家长中心：先做一道算术题验证身份，再查看周报 / 月报与内容清单说明。
/// V1 只读展示，不提供清单编辑与提醒设置。
class ParentCenterPage extends StatefulWidget {
  const ParentCenterPage({super.key});

  @override
  State<ParentCenterPage> createState() => _ParentCenterPageState();
}

class _ParentCenterPageState extends State<ParentCenterPage> {
  final TextEditingController _answerController = TextEditingController();
  final FocusNode _answerFocus = FocusNode();
  final math.Random _random = math.Random();

  late bool _unlocked;
  int _a = 0;
  int _b = 0;
  String? _error;
  bool _loading = false;
  String? _reportError;
  ReportPeriod _period = ReportPeriod.week;
  StudyReport? _report;

  @override
  void initState() {
    super.initState();
    _unlocked = context.read<AppState>().parentUnlocked;
    _newChallenge();
    if (_unlocked) _loadReport();
  }

  @override
  void dispose() {
    _answerController.dispose();
    _answerFocus.dispose();
    super.dispose();
  }

  void _newChallenge() {
    _a = 12 + _random.nextInt(18); // 12–29
    _b = 3 + _random.nextInt(7); // 3–9
    _answerController.clear();
    if (mounted) {
      setState(() => _error = null);
    }
  }

  Future<void> _verify() async {
    final int? answer = int.tryParse(_answerController.text.trim());
    if (answer == null) {
      setState(() => _error = '请输入数字答案');
      return;
    }
    if (answer != _a * _b) {
      HapticFeedback.mediumImpact();
      setState(() => _error = '答案不对，请家长本人操作');
      _answerFocus.requestFocus();
      return;
    }

    final AppState app = context.read<AppState>();
    app.unlockParent();
    HapticFeedback.lightImpact();
    setState(() {
      _unlocked = true;
      _error = null;
    });
    await _loadReport();
  }

  Future<void> _loadReport() async {
    setState(() {
      _loading = true;
      _reportError = null;
    });
    try {
      final StudyReport report = await StudyService.buildReport(_period);
      if (!mounted) return;
      setState(() {
        _report = report;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _reportError = '学习数据读取失败，请稍后重试';
      });
    }
  }

  Future<void> _switchPeriod(ReportPeriod period) async {
    if (_period == period) return;
    setState(() {
      _period = period;
      _report = null;
      _reportError = null;
    });
    await _loadReport();
  }

  void _lock() {
    context.read<AppState>().lockParent();
    setState(() {
      _unlocked = false;
      _report = null;
    });
    _newChallenge();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AppBackground(
        showBlobs: false,
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _buildHeader(),
              Expanded(
                child: _unlocked ? _buildUnlockedBody() : _buildLockedBody(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 14, 10),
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
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '家长中心',
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                    letterSpacing: -0.3,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  '看清进度，安心陪伴',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.muted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          if (_unlocked)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.purpleSoft,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.lock_open_rounded,
                    size: 12,
                    color: AppColors.purple,
                  ),
                  SizedBox(width: 4),
                  Text(
                    '已验证',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: AppColors.purple,
                    ),
                  ),
                ],
              ),
            ),
          if (_unlocked)
            IconButton(
              onPressed: _lock,
              tooltip: '退出家长模式',
              icon: const Icon(Icons.lock_outline_rounded, size: 20),
            ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 未验证：算术题
  // ---------------------------------------------------------------------------

  Widget _buildLockedBody() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 10, 24, 30),
      children: [
        const SizedBox(height: 10),
        Center(
          child: Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              color: AppColors.purpleSoft,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppColors.purple.withValues(alpha: 0.15),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: const Icon(
              Icons.lock_rounded,
              size: 38,
              color: AppColors.purple,
            ),
          ),
        ),
        const SizedBox(height: 18),
        const Text(
          '家长验证',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          '这里会记录孩子的学习数据，\n请家长完成一道小题后再进入',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12.5, height: 1.6, color: AppColors.muted),
        ),
        const SizedBox(height: 22),
        SectionCard(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
          child: Column(
            children: [
              const Text(
                '请计算',
                style: TextStyle(
                  fontSize: 11,
                  color: AppColors.muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                '$_a × $_b = ?',
                style: const TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 18),
              TextField(
                controller: _answerController,
                focusNode: _answerFocus,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                maxLength: 4,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
                decoration: InputDecoration(
                  counterText: '',
                  hintText: '输入答案',
                  hintStyle: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: AppColors.muted,
                  ),
                  fillColor: AppColors.bg,
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(
                      color: _error == null
                          ? AppColors.line
                          : const Color(0xFFE5484D),
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(
                      color: _error == null
                          ? AppColors.purple
                          : const Color(0xFFE5484D),
                      width: 1.6,
                    ),
                  ),
                ),
                onSubmitted: (_) => _verify(),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Color(0xFFE5484D),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _verify,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.purple,
                    minimumSize: const Size(0, 50),
                  ),
                  child: const Text('进入家长中心'),
                ),
              ),
              const SizedBox(height: 6),
              TextButton(
                onPressed: _newChallenge,
                child: const Text(
                  '换一道题',
                  style: TextStyle(color: AppColors.muted, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.info_outline_rounded, size: 13, color: AppColors.muted),
            SizedBox(width: 5),
            Flexible(
              child: Text(
                '验证状态仅在本次打开 App 期间有效',
                style: TextStyle(fontSize: 10.5, color: AppColors.muted),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 已验证：报告
  // ---------------------------------------------------------------------------

  Widget _buildUnlockedBody() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
          child: _buildPeriodSwitch(),
        ),
        Expanded(
          child: RefreshIndicator(
            color: AppColors.purple,
            onRefresh: _loadReport,
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(
                      strokeWidth: 2.6,
                      color: AppColors.purple,
                    ),
                  )
                : _report == null
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _reportError ?? '学习数据读取失败',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.muted,
                          ),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: _loadReport,
                          child: const Text('重新加载'),
                        ),
                      ],
                    ),
                  )
                : ListView(
                    physics: const BouncingScrollPhysics(
                      parent: AlwaysScrollableScrollPhysics(),
                    ),
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 34),
                    children: [
                      _buildSummaryCard(_report!),
                      const SizedBox(height: 14),
                      _buildCategoryCard(_report!),
                      const SizedBox(height: 14),
                      _buildTopContentsCard(_report!),
                      const SizedBox(height: 14),
                      _buildTrendCard(_report!),
                      const SizedBox(height: 22),
                      _buildManifestCard(),
                      const SizedBox(height: 14),
                      _buildReminderCard(),
                      const SizedBox(height: 18),
                      Center(
                        child: TextButton(
                          onPressed: _lock,
                          child: const Text(
                            '退出家长模式',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.muted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildPeriodSwitch() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: AppShadows.soft,
      ),
      child: Row(
        children: [
          _periodTab('本周报告', ReportPeriod.week),
          _periodTab('本月报告', ReportPeriod.month),
        ],
      ),
    );
  }

  Widget _periodTab(String label, ReportPeriod period) {
    final bool active = _period == period;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _switchPeriod(period),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: active ? AppColors.purple : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: active ? FontWeight.w800 : FontWeight.w600,
              color: active ? Colors.white : AppColors.muted,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryCard(StudyReport report) {
    final String range =
        '${report.start.month}月${report.start.day}日 - ${report.end.month}月${report.end.day}日';
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        gradient: AppColors.grapeGradient,
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: AppColors.purple.withValues(alpha: 0.28),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                report.period == ReportPeriod.week ? '本周学习报告' : '本月学习报告',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.92),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  range,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${report.summary.minutes}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 42,
                  height: 1,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1,
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(left: 4, bottom: 5),
                child: Text(
                  '分钟',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${report.summary.activeDays} 天有学习',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${report.summary.contentCount} 个内容',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.8),
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              encouragement(
                report.summary.totalSeconds,
                report.summary.activeDays,
              ),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10.5,
                height: 1.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryCard(StudyReport report) {
    final AppState app = context.watch<AppState>();
    final List<CategoryInfo> categories = app.repository.categories;
    final int total = report.summary.totalSeconds;
    final List<MapEntry<CategoryInfo, int>> rows =
        categories
            .map(
              (CategoryInfo c) => MapEntry<CategoryInfo, int>(
                c,
                report.categorySeconds[c.key] ?? 0,
              ),
            )
            .toList()
          ..sort(
            (MapEntry<CategoryInfo, int> a, MapEntry<CategoryInfo, int> b) =>
                b.value.compareTo(a.value),
          );

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardTitle('各频道学习占比', '按累计时长统计'),
          const SizedBox(height: 14),
          if (total == 0)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Text(
                '这个周期还没有学习记录。\n和孩子一起打开一个内容，报告就会生动起来。',
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.6,
                  color: AppColors.muted,
                ),
              ),
            )
          else
            for (final MapEntry<CategoryInfo, int> row in rows)
              _ChannelRow(
                category: row.key,
                seconds: row.value,
                totalSeconds: total,
              ),
        ],
      ),
    );
  }

  Widget _buildTopContentsCard(StudyReport report) {
    final List<ContentStat> top = report.topContents;
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardTitle('高频内容', '孩子最爱打开的内容'),
          const SizedBox(height: 12),
          if (top.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                '还没有学习记录，暂无高频内容。',
                style: TextStyle(fontSize: 11.5, color: AppColors.muted),
              ),
            )
          else
            for (int i = 0; i < top.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: i == 0 ? AppColors.yellowSoft : AppColors.bg,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${i + 1}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: i == 0
                              ? const Color(0xFFC98A00)
                              : AppColors.muted,
                        ),
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            top[i].title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${categoryName(top[i].category)} · 打开 ${top[i].opens} 次',
                            style: const TextStyle(
                              fontSize: 9.5,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      formatMinutes(top[i].seconds),
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  Widget _buildTrendCard(StudyReport report) {
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardTitle(
            '学习趋势',
            report.period == ReportPeriod.week ? '本周每日时长' : '本月每日时长',
          ),
          const SizedBox(height: 16),
          _MiniTrend(
            daily: report.daily,
            compact: report.period == ReportPeriod.month,
          ),
        ],
      ),
    );
  }

  Widget _buildManifestCard() {
    final AppState app = context.watch<AppState>();
    final Map<String, int> counts = app.repository.countByCategory();
    final Map<String, int> levelCounts = app.repository.countByLevel();
    final ContentRepository repo = app.repository;

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppColors.blueSoft,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.description_rounded,
                  size: 19,
                  color: AppColors.blue,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '内容清单',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'V1 只读 · 替换文件后重新打包即可更新',
                      style: TextStyle(fontSize: 10, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => _showManifestHelp(context),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.blue,
                  minimumSize: const Size(40, 34),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                child: const Text('格式说明', style: TextStyle(fontSize: 11)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.bg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.line),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.folder_open_rounded,
                  size: 15,
                  color: AppColors.muted,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    ContentRepository.manifestPath,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontFamily: 'monospace',
                      color: AppColors.ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: () {
                    Clipboard.setData(
                      const ClipboardData(text: ContentRepository.manifestPath),
                    );
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(const SnackBar(content: Text('清单路径已复制')));
                  },
                  child: const Icon(
                    Icons.copy_rounded,
                    size: 15,
                    color: AppColors.muted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _infoChip('版本 ${repo.version.isEmpty ? '1.0' : repo.version}'),
              _infoChip('${repo.items.length} 个内容'),
              if (repo.hiddenCount > 0)
                _infoChip('本机隐藏 ${repo.hiddenCount} 条'),
              if (repo.updatedAt.isNotEmpty) _infoChip('更新 ${repo.updatedAt}'),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final CategoryInfo category in repo.categories)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: CategoryStyle.of(category.key).softColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${category.name} ${counts[category.key] ?? 0}',
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      color: CategoryStyle.of(category.key).color,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final StudyLevel level in StudyLevel.all)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: LevelStyle.softOf(level.key),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${level.label} ${levelCounts[level.key] ?? 0}',
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      color: LevelStyle.colorOf(level.key),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            repo.hiddenCount > 0
                ? '清单里的链接由家长提供，App 不做内容审核；隐藏的内容只在本机生效，'
                      '可在对应频道的管理面板中恢复。'
                : '清单里的链接由家长提供，App 不做内容审核；替换后请重新执行打包命令。',
            style: const TextStyle(
              fontSize: 9.5,
              height: 1.5,
              color: AppColors.muted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReminderCard() {
    return SectionCard(
      padding: const EdgeInsets.fromLTRB(16, 6, 10, 6),
      borderRadius: 20,
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: AppColors.line.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Icon(
              Icons.notifications_none_rounded,
              size: 19,
              color: AppColors.muted,
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      '学习提醒',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.muted,
                      ),
                    ),
                    SizedBox(width: 6),
                    _V2Tag(),
                  ],
                ),
                SizedBox(height: 2),
                Text(
                  'V2 开放：到点提醒孩子学英语',
                  style: TextStyle(fontSize: 9.5, color: AppColors.muted),
                ),
              ],
            ),
          ),
          Switch(
            value: false,
            onChanged: null,
            activeThumbColor: AppColors.purple,
          ),
        ],
      ),
    );
  }

  Widget _cardTitle(String title, String subtitle) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 9.5, color: AppColors.muted),
          ),
        ),
      ],
    );
  }

  Widget _infoChip(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.line.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.w600,
          color: AppColors.muted,
        ),
      ),
    );
  }

  Future<void> _showManifestHelp(BuildContext context) {
    const String example = '''{
  "version": "1.0",
  "categories": [
    {"key": "song", "name": "儿歌", "icon": "music_note"}
  ],
  "items": [
    {
      "id": "anim_001",
      "title": "蓝色小考拉 Penelope",
      "category": "animation",
      "grades": [1, 2, 3],
      "url": "https://b23.tv/TNBe0K7",
      "cover": "",
      "duration": 300,
      "tags": ["英语启蒙"]
    }
  ]
}''';

    return showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text(
          '内容清单格式',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '把清单放到 assets/data/content_manifest.json，重新打包即可生效。\n'
                  'category 可选：song / animation / picturebook / textbook / parentchild；'
                  'grades 填 1–5；url 支持 B 站短链或完整链接。',
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.6,
                    color: AppColors.muted,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF7F5F0),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const SelectableText(
                    example,
                    style: TextStyle(
                      fontSize: 9.5,
                      height: 1.5,
                      fontFamily: 'monospace',
                      color: AppColors.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            style: FilledButton.styleFrom(backgroundColor: AppColors.purple),
            child: const Text('知道了'),
          ),
        ],
      ),
    );
  }
}

class _ChannelRow extends StatelessWidget {
  const _ChannelRow({
    required this.category,
    required this.seconds,
    required this.totalSeconds,
  });

  final CategoryInfo category;
  final int seconds;
  final int totalSeconds;

  @override
  Widget build(BuildContext context) {
    final CategoryStyle style = CategoryStyle.of(category.key);
    final double ratio = totalSeconds == 0 ? 0 : seconds / totalSeconds;

    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: style.softColor,
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Icon(style.icon, size: 13, color: style.color),
              ),
              const SizedBox(width: 7),
              Text(
                category.name,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.ink,
                ),
              ),
              const Spacer(),
              Text(
                formatMinutes(seconds),
                style: const TextStyle(
                  fontSize: 10,
                  color: AppColors.muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 32,
                child: Text(
                  '${(ratio * 100).round()}%',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: style.color,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 6,
              backgroundColor: AppColors.line.withValues(alpha: 0.7),
              valueColor: AlwaysStoppedAnimation<Color>(style.color),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniTrend extends StatelessWidget {
  const _MiniTrend({required this.daily, required this.compact});

  final List<DailyStudy> daily;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (daily.isEmpty) {
      return const SizedBox(
        height: 80,
        child: Center(
          child: Text(
            '暂无趋势数据',
            style: TextStyle(fontSize: 11, color: AppColors.muted),
          ),
        ),
      );
    }
    final int maxMinutes = daily.fold<int>(
      0,
      (int max, DailyStudy day) => math.max(max, day.minutes),
    );

    return SizedBox(
      height: 110,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (int i = 0; i < daily.length; i++)
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: compact ? 1 : 3),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      daily[i].minutes > 0 ? '${daily[i].minutes}' : '',
                      style: const TextStyle(
                        fontSize: 7.5,
                        color: AppColors.muted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 400),
                      height: maxMinutes == 0
                          ? 3
                          : 4 + (daily[i].minutes / maxMinutes) * 62,
                      decoration: BoxDecoration(
                        color: daily[i].minutes == 0
                            ? AppColors.line
                            : AppColors.purple,
                        borderRadius: BorderRadius.circular(compact ? 2 : 5),
                      ),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      height: 14,
                      child: Text(
                        _labelFor(i),
                        style: const TextStyle(
                          fontSize: 7,
                          color: AppColors.muted,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  String _labelFor(int index) {
    final DailyStudy day = daily[index];
    if (!compact) return weekdayShort(day.date);
    // 月视图只标 1、5、10、15、20、25、月末，避免文字挤在一起。
    if (index == 0 || (index + 1) % 5 == 0) return '${day.date.day}';
    return '';
  }
}

class _V2Tag extends StatelessWidget {
  const _V2Tag();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.line,
        borderRadius: BorderRadius.circular(6),
      ),
      child: const Text(
        'V2 开放',
        style: TextStyle(
          fontSize: 8,
          fontWeight: FontWeight.w700,
          color: AppColors.muted,
        ),
      ),
    );
  }
}
