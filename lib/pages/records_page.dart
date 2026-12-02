import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../models/study_record.dart';
import '../routes.dart';
import '../services/study_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/app_background.dart';
import '../widgets/empty_state.dart';
import '../widgets/section_card.dart';

/// 学习记录页：本周概览 + 近 7 天柱状图 + 明细列表。
/// 右上角齿轮进入家长中心（需要家长验证）。
class RecordsPage extends StatefulWidget {
  const RecordsPage({super.key});

  @override
  State<RecordsPage> createState() => _RecordsPageState();
}

class _RecordsPageState extends State<RecordsPage> {
  bool _loading = true;
  StudySummary _summary = StudySummary.empty;
  List<DailyStudy> _daily = const [];
  List<StudyRecord> _records = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final List<Object> results = await Future.wait<Object>(<Future<Object>>[
        StudyService.summaryFor(ReportPeriod.week),
        StudyService.lastSevenDays(),
        StudyService.recentRecords(limit: 200),
      ]);
      if (!mounted) return;
      setState(() {
        _summary = results[0] as StudySummary;
        _daily = results[1] as List<DailyStudy>;
        _records = results[2] as List<StudyRecord>;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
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
                child: RefreshIndicator(
                  color: AppColors.blue,
                  onRefresh: _load,
                  child: _loading
                      ? const Center(
                          child: CircularProgressIndicator(
                            color: AppColors.blue,
                            strokeWidth: 2.6,
                          ),
                        )
                      : ListView(
                          physics: const BouncingScrollPhysics(
                            parent: AlwaysScrollableScrollPhysics(),
                          ),
                          padding: const EdgeInsets.fromLTRB(20, 6, 20, 34),
                          children: [
                            _buildOverview(),
                            const SizedBox(height: 14),
                            _buildChartCard(),
                            const SizedBox(height: 22),
                            _buildDetailHeader(),
                            const SizedBox(height: 10),
                            ..._buildDetailGroups(),
                            if (_records.isEmpty) _buildEmpty(),
                          ],
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 14, 12),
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
                  '我的学习',
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                    letterSpacing: -0.3,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  '每一次打开，都算数',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.muted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: () async {
              await Navigator.of(context).pushNamed(AppRoutes.parentCenter);
              _load();
            },
            child: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: AppColors.surface,
                shape: BoxShape.circle,
                boxShadow: AppShadows.soft,
              ),
              child: const Icon(
                Icons.settings_rounded,
                size: 21,
                color: AppColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOverview() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
      decoration: BoxDecoration(
        gradient: AppColors.skyGradient,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: AppColors.blue.withValues(alpha: 0.3),
            blurRadius: 26,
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
                '本周学习',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.9),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  '周一至今天',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _OverviewStat(
                value: '${_summary.activeDays}',
                unit: '天',
                label: '学习天数',
              ),
              _OverviewDivider(),
              _OverviewStat(
                value: '${_summary.minutes}',
                unit: '分钟',
                label: '累计时长',
              ),
              _OverviewDivider(),
              _OverviewStat(
                value: '${_summary.contentCount}',
                unit: '个',
                label: '完成内容',
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                const Text('🌱', style: TextStyle(fontSize: 14)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    encouragement(_summary.totalSeconds, _summary.activeDays),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      height: 1.45,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChartCard() {
    final int maxMinutes = _daily.fold<int>(
      0,
      (int max, DailyStudy day) => math.max(max, day.minutes),
    );
    final double niceMax = maxMinutes <= 5
        ? 6
        : (maxMinutes * 1.3).ceilToDouble();

    return SectionCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppColors.orangeSoft,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.bar_chart_rounded,
                  color: AppColors.orange,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '近 7 天学习时长',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    '每天多 5 分钟，进步看得见',
                    style: TextStyle(fontSize: 10.5, color: AppColors.muted),
                  ),
                ],
              ),
              const Spacer(),
              const Text(
                '分钟',
                style: TextStyle(
                  fontSize: 10,
                  color: AppColors.muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 178,
            child: Stack(
              children: [
                BarChart(
                  BarChartData(
                    maxY: niceMax,
                    minY: 0,
                    alignment: BarChartAlignment.spaceAround,
                    barTouchData: BarTouchData(
                      enabled: true,
                      touchTooltipData: BarTouchTooltipData(
                        getTooltipColor: (BarChartGroupData group) =>
                            AppColors.ink,
                        tooltipRoundedRadius: 10,
                        getTooltipItem:
                            (
                              BarChartGroupData group,
                              int groupIndex,
                              BarChartRodData rod,
                              int rodIndex,
                            ) {
                              final DailyStudy day = _daily[group.x];
                              return BarTooltipItem(
                                '${day.date.month}/${day.date.day}  ${day.minutes} 分钟',
                                const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              );
                            },
                      ),
                    ),
                    gridData: FlGridData(
                      show: true,
                      drawVerticalLine: false,
                      horizontalInterval: niceMax / 3,
                      getDrawingHorizontalLine: (double value) =>
                          const FlLine(color: AppColors.line, strokeWidth: 1),
                    ),
                    borderData: FlBorderData(show: false),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 28,
                          interval: niceMax / 3,
                          getTitlesWidget: (double value, TitleMeta meta) {
                            if (value > niceMax - 0.1) {
                              return const SizedBox.shrink();
                            }
                            return Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: Text(
                                value.round().toString(),
                                style: const TextStyle(
                                  fontSize: 9.5,
                                  color: AppColors.muted,
                                  fontWeight: FontWeight.w600,
                                ),
                                textAlign: TextAlign.right,
                              ),
                            );
                          },
                        ),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 26,
                          getTitlesWidget: (double value, TitleMeta meta) {
                            final int index = value.toInt();
                            if (index < 0 || index >= _daily.length) {
                              return const SizedBox.shrink();
                            }
                            final DailyStudy day = _daily[index];
                            final bool isToday = index == _daily.length - 1;
                            return Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Column(
                                children: [
                                  Text(
                                    weekdayShort(day.date),
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: isToday
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                      color: isToday
                                          ? AppColors.orange
                                          : AppColors.muted,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${day.date.day}',
                                    style: TextStyle(
                                      fontSize: 8,
                                      color: isToday
                                          ? AppColors.orange.withValues(
                                              alpha: 0.8,
                                            )
                                          : AppColors.muted.withValues(
                                              alpha: 0.7,
                                            ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    barGroups: List<BarChartGroupData>.generate(_daily.length, (
                      int index,
                    ) {
                      final DailyStudy day = _daily[index];
                      final bool isToday = index == _daily.length - 1;
                      return BarChartGroupData(
                        x: index,
                        barRods: [
                          BarChartRodData(
                            toY: day.minutes.toDouble(),
                            width: 16,
                            borderRadius: BorderRadius.circular(7),
                            gradient: LinearGradient(
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                              colors: isToday
                                  ? const [Color(0xFFFFB067), AppColors.orange]
                                  : const [Color(0xFFBFE0FF), AppColors.blue],
                            ),
                            backDrawRodData: BackgroundBarChartRodData(
                              show: true,
                              toY: niceMax,
                              color: AppColors.line.withValues(alpha: 0.55),
                            ),
                          ),
                        ],
                      );
                    }),
                  ),
                ),
                if (maxMinutes == 0)
                  const Center(
                    child: Text(
                      '这一周还没有学习记录\n点开一个内容，柱子就长出来啦',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.6,
                        color: AppColors.muted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailHeader() {
    return Row(
      children: [
        const Text(
          '学习明细',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(width: 8),
        if (_records.isNotEmpty)
          Text(
            '最近 ${_records.length} 条',
            style: const TextStyle(
              fontSize: 10.5,
              color: AppColors.muted,
              fontWeight: FontWeight.w500,
            ),
          ),
      ],
    );
  }

  List<Widget> _buildDetailGroups() {
    if (_records.isEmpty) return const [];
    final Map<String, List<StudyRecord>> grouped =
        <String, List<StudyRecord>>{};
    for (final StudyRecord record in _records) {
      grouped.putIfAbsent(record.dateKey, () => <StudyRecord>[]).add(record);
    }

    final List<Widget> widgets = <Widget>[];
    for (final MapEntry<String, List<StudyRecord>> entry in grouped.entries) {
      final List<StudyRecord> records = entry.value;
      final DateTime date = records.first.startedAt;
      final int totalSeconds = records.fold<int>(
        0,
        (int sum, StudyRecord record) => sum + record.durationSec,
      );
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 6, left: 2),
          child: Row(
            children: [
              Text(
                friendlyDate(date),
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '周${weekdayShort(date)}',
                style: const TextStyle(fontSize: 10.5, color: AppColors.muted),
              ),
              const Spacer(),
              Text(
                formatMinutes(totalSeconds),
                style: const TextStyle(
                  fontSize: 10.5,
                  color: AppColors.muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      );
      widgets.add(
        SectionCard(
          padding: EdgeInsets.zero,
          borderRadius: 20,
          child: Column(
            children: [
              for (int i = 0; i < records.length; i++) ...[
                if (i > 0) const Divider(height: 1, indent: 60, endIndent: 14),
                _RecordTile(record: records[i]),
              ],
            ],
          ),
        ),
      );
      widgets.add(const SizedBox(height: 10));
    }
    return widgets;
  }

  Widget _buildEmpty() {
    return EmptyState(
      emoji: '🌙',
      accent: AppColors.blue,
      title: '还没有学习记录',
      hint: '去首页挑一首儿歌或一集动画，回来就能看到学习脚印啦',
      action: OutlinedButton(
        onPressed: () => Navigator.of(context).maybePop(),
        child: const Text('去首页逛逛'),
      ),
    );
  }
}

class _OverviewStat extends StatelessWidget {
  const _OverviewStat({
    required this.value,
    required this.unit,
    required this.label,
  });

  final String value;
  final String unit;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                value,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  height: 1,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 3, left: 2),
                child: Text(
                  unit,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.8),
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.75),
              fontSize: 10.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _OverviewDivider extends StatelessWidget {
  const _OverviewDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 34,
      margin: const EdgeInsets.symmetric(horizontal: 10),
      color: Colors.white.withValues(alpha: 0.2),
    );
  }
}

class _RecordTile extends StatelessWidget {
  const _RecordTile({required this.record});

  final StudyRecord record;

  @override
  Widget build(BuildContext context) {
    final CategoryStyle style = CategoryStyle.of(record.category);
    final String time =
        '${record.startedAt.hour.toString().padLeft(2, '0')}:'
        '${record.startedAt.minute.toString().padLeft(2, '0')}';

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: style.softColor,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(style.icon, size: 18, color: style.color),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  record.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    height: 1.35,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${categoryName(record.category)} · $time',
                  style: const TextStyle(
                    fontSize: 10,
                    color: AppColors.muted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: style.softColor,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              formatDurationDetail(record.durationSec),
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                color: style.color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
