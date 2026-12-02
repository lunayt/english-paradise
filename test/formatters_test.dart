import 'package:english_paradise/utils/formatters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('时间格式化', () {
    test('formatClock', () {
      expect(formatClock(0), '00:00');
      expect(formatClock(9), '00:09');
      expect(formatClock(65), '01:05');
      expect(formatClock(3725), '1:02:05');
      expect(formatClock(-5), '00:00');
    });

    test('formatMinutes / formatDurationDetail', () {
      expect(formatMinutes(0), '0 分钟');
      expect(formatMinutes(30), '不到 1 分钟');
      expect(formatMinutes(125), '2 分钟');
      expect(formatDurationDetail(0), '0 秒');
      expect(formatDurationDetail(45), '45 秒');
      expect(formatDurationDetail(60), '1 分钟');
      expect(formatDurationDetail(193), '3 分 13 秒');
    });

    test('dateKey 补零', () {
      expect(dateKey(DateTime(2026, 1, 5)), '2026-01-05');
      expect(dateKey(DateTime(2026, 11, 27)), '2026-11-27');
    });

    test('周一开始的一周', () {
      // 2026-11-27 是周五。
      final DateTime week = startOfWeek(DateTime(2026, 11, 27, 15, 30));
      expect(week, DateTime(2026, 11, 23));
      expect(week.weekday, DateTime.monday);
    });

    test('weekdayShort', () {
      expect(weekdayShort(DateTime(2026, 11, 23)), '一');
      expect(weekdayShort(DateTime(2026, 11, 29)), '日');
    });

    test('friendlyDate 相对日期', () {
      final DateTime now = DateTime.now();
      expect(friendlyDate(now), '今天');
      expect(friendlyDate(now.subtract(const Duration(days: 1))), '昨天');
      expect(friendlyDate(DateTime(2020, 3, 8)), '3 月 8 日');
    });

    test('gradeText / categoryName', () {
      expect(gradeText(1), '一年级');
      expect(gradeText(5), '五年级');
      expect(gradeText(9), '一年级');
      expect(categoryName('song'), '儿歌');
      expect(categoryName('parentchild'), '亲子互动');
      expect(categoryName('unknown'), '学习');
    });

    test('secondsToChartMinutes 非零秒至少显示 1 分钟', () {
      expect(secondsToChartMinutes(0), 0);
      expect(secondsToChartMinutes(1), 1);
      expect(secondsToChartMinutes(61), 2);
    });
  });
}
