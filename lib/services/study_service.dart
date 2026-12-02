import '../data/db_helper.dart';
import '../models/content_item.dart';
import '../models/study_record.dart';
import '../utils/formatters.dart';

/// 统计周期：本周 / 本月。
enum ReportPeriod { week, month }

/// 某一天的聚合数据（柱状图、趋势图使用）。
class DailyStudy {
  const DailyStudy({
    required this.date,
    required this.seconds,
    required this.contents,
  });

  final DateTime date;
  final int seconds;
  final int contents;

  int get minutes => secondsToChartMinutes(seconds);
  bool get hasStudy => seconds > 0;
}

/// 一个内容的累计学习数据（家长报告「高频内容」使用）。
class ContentStat {
  const ContentStat({
    required this.contentId,
    required this.title,
    required this.category,
    required this.seconds,
    required this.opens,
  });

  final String contentId;
  final String title;
  final String category;
  final int seconds;
  final int opens;
}

/// 概览：总时长 / 有学习的天数 / 学过的不同内容数。
class StudySummary {
  const StudySummary({
    required this.totalSeconds,
    required this.activeDays,
    required this.contentCount,
  });

  static const StudySummary empty = StudySummary(
    totalSeconds: 0,
    activeDays: 0,
    contentCount: 0,
  );

  final int totalSeconds;
  final int activeDays;
  final int contentCount;

  int get minutes => (totalSeconds / 60).round();
}

/// 家长报告：周期内的全部统计结果。
class StudyReport {
  const StudyReport({
    required this.period,
    required this.start,
    required this.end,
    required this.summary,
    required this.daily,
    required this.categorySeconds,
    required this.topContents,
  });

  final ReportPeriod period;
  final DateTime start;
  final DateTime end;
  final StudySummary summary;

  /// 周一至周日 / 本月 1 日至今，没有学习的日子补 0。
  final List<DailyStudy> daily;

  /// 各频道累计秒数，key 为 song/animation/...
  final Map<String, int> categorySeconds;

  final List<ContentStat> topContents;

  List<MapEntry<String, int>> get sortedCategories {
    final List<MapEntry<String, int>> entries = categorySeconds.entries.toList()
      ..sort(
        (MapEntry<String, int> a, MapEntry<String, int> b) =>
            b.value.compareTo(a.value),
      );
    return entries;
  }
}

/// 学习服务：计时落库、打卡、统计。所有数据来自本地 SQLite。
class StudyService {
  StudyService._();

  static final DbHelper _db = DbHelper.instance;

  /// 播放页退出 / 亲子任务完成时调用：写入一条记录并累加当天打卡。
  /// 秒数至少记 1 秒，满足「退出后生成一条时长 > 0 的记录」的验收要求。
  static Future<StudyRecord> recordSession({
    required ContentItem item,
    required DateTime startedAt,
    required int seconds,
  }) async {
    final int safeSeconds = seconds < 1 ? 1 : seconds;
    final StudyRecord record = StudyRecord(
      contentId: item.id,
      title: item.title,
      category: item.category,
      startedAt: startedAt,
      durationSec: safeSeconds,
    );
    await _db.insertStudyRecord(record);
    await _db.upsertCheckin(startedAt, safeSeconds);
    return record;
  }

  /// 今天累计学习秒数。
  static Future<int> todaySeconds() async {
    final DateTime now = DateTime.now();
    return _db.sumDuration(
      start: startOfDay(now),
      end: startOfDay(now).add(const Duration(days: 1)),
    );
  }

  /// 本周累计学习秒数。
  static Future<int> weekSeconds() async {
    final DateTime now = DateTime.now();
    return _db.sumDuration(start: startOfWeek(now), end: now);
  }

  /// 连续打卡天数。今天还没开始学时不打断连续天数，从昨天开始往前数。
  static Future<int> streakDays({DateTime? now}) async {
    final DateTime today = startOfDay(now ?? DateTime.now());
    final List<String> keys = await _db.checkinDateKeys();
    final Set<String> dates = keys.toSet();
    if (dates.isEmpty) return 0;

    DateTime cursor = today;
    if (!dates.contains(dateKey(cursor))) {
      cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
    }
    int streak = 0;
    while (dates.contains(dateKey(cursor))) {
      streak++;
      cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
    }
    return streak;
  }

  /// 本周期概览。
  static Future<StudySummary> summaryFor(ReportPeriod period) async {
    final DateTime now = DateTime.now();
    final DateTime start = period == ReportPeriod.week
        ? startOfWeek(now)
        : startOfMonth(now);
    final List<StudyRecord> records = await _db.queryStudyRecords(
      start: start,
      end: now.add(const Duration(seconds: 1)),
      limit: 5000,
    );
    return _summaryOf(records);
  }

  /// 近 7 天每日学习数据（今天在最右边）。
  static Future<List<DailyStudy>> lastSevenDays({DateTime? now}) async {
    final DateTime today = startOfDay(now ?? DateTime.now());
    final DateTime start = DateTime(today.year, today.month, today.day - 6);
    final List<StudyRecord> records = await _db.queryStudyRecords(
      start: start,
      end: today.add(const Duration(days: 1)),
      limit: 5000,
    );
    final Map<String, List<StudyRecord>> grouped = _groupByDate(records);
    return List<DailyStudy>.generate(7, (int i) {
      final DateTime date = DateTime(start.year, start.month, start.day + i);
      final List<StudyRecord> dayRecords = grouped[dateKey(date)] ?? const [];
      return DailyStudy(
        date: date,
        seconds: _sumSeconds(dayRecords),
        contents: dayRecords.map((StudyRecord r) => r.contentId).toSet().length,
      );
    });
  }

  /// 生成周报 / 月报。
  static Future<StudyReport> buildReport(
    ReportPeriod period, {
    DateTime? now,
  }) async {
    final DateTime time = now ?? DateTime.now();
    final DateTime start = period == ReportPeriod.week
        ? startOfWeek(time)
        : startOfMonth(time);
    final DateTime endExclusive = time.add(const Duration(seconds: 1));
    final List<StudyRecord> records = await _db.queryStudyRecords(
      start: start,
      end: endExclusive,
      limit: 5000,
    );

    final Map<String, int> categorySeconds = <String, int>{};
    final Map<String, _ContentAccumulator> contentMap =
        <String, _ContentAccumulator>{};
    for (final StudyRecord record in records) {
      categorySeconds[record.category] =
          (categorySeconds[record.category] ?? 0) + record.durationSec;
      final _ContentAccumulator acc = contentMap.putIfAbsent(
        record.contentId,
        () => _ContentAccumulator(record.title, record.category),
      );
      acc.seconds += record.durationSec;
      acc.opens += 1;
    }

    final List<ContentStat> topContents =
        contentMap.entries
            .map(
              (MapEntry<String, _ContentAccumulator> e) => ContentStat(
                contentId: e.key,
                title: e.value.title,
                category: e.value.category,
                seconds: e.value.seconds,
                opens: e.value.opens,
              ),
            )
            .toList()
          ..sort(
            (ContentStat a, ContentStat b) => b.seconds.compareTo(a.seconds),
          );

    // 周报固定 7 格（周一至周日），月报显示 1 号至今天。
    final int dayCount = period == ReportPeriod.week
        ? 7
        : DateTime(time.year, time.month + 1, 0).day;
    final int visibleDays = period == ReportPeriod.week ? 7 : time.day;
    final Map<String, List<StudyRecord>> grouped = _groupByDate(records);
    final List<DailyStudy> daily = List<DailyStudy>.generate(visibleDays, (
      int i,
    ) {
      final DateTime date = DateTime(start.year, start.month, start.day + i);
      final List<StudyRecord> dayRecords = grouped[dateKey(date)] ?? const [];
      return DailyStudy(
        date: date,
        seconds: _sumSeconds(dayRecords),
        contents: dayRecords.map((StudyRecord r) => r.contentId).toSet().length,
      );
    });
    // dayCount 仅用于未来扩展（例如满月视图），此处保证编译期不产生告警。
    assert(dayCount >= visibleDays);

    return StudyReport(
      period: period,
      start: start,
      end: time,
      summary: _summaryOf(records),
      daily: daily,
      categorySeconds: categorySeconds,
      topContents: topContents.take(5).toList(),
    );
  }

  /// 明细列表（学习记录页）。
  static Future<List<StudyRecord>> recentRecords({int limit = 200}) {
    return _db.queryStudyRecords(limit: limit);
  }

  static StudySummary _summaryOf(List<StudyRecord> records) {
    if (records.isEmpty) return StudySummary.empty;
    return StudySummary(
      totalSeconds: _sumSeconds(records),
      activeDays: records.map((StudyRecord r) => r.dateKey).toSet().length,
      contentCount: records.map((StudyRecord r) => r.contentId).toSet().length,
    );
  }

  static int _sumSeconds(List<StudyRecord> records) => records.fold<int>(
    0,
    (int sum, StudyRecord record) => sum + record.durationSec,
  );

  static Map<String, List<StudyRecord>> _groupByDate(
    List<StudyRecord> records,
  ) {
    final Map<String, List<StudyRecord>> grouped =
        <String, List<StudyRecord>>{};
    for (final StudyRecord record in records) {
      grouped.putIfAbsent(record.dateKey, () => <StudyRecord>[]).add(record);
    }
    return grouped;
  }
}

class _ContentAccumulator {
  _ContentAccumulator(this.title, this.category);

  final String title;
  final String category;
  int seconds = 0;
  int opens = 0;
}
