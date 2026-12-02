/// 全 App 共用的时间格式化与小工具，避免页面里各写一套。
library;

/// 一天的最开始（本地时区）。
DateTime startOfDay(DateTime time) => DateTime(time.year, time.month, time.day);

/// 本周一 00:00（周一为一周的第一天，符合国内习惯）。
DateTime startOfWeek(DateTime time) {
  final DateTime day = startOfDay(time);
  return day.subtract(Duration(days: day.weekday - 1));
}

/// 本月 1 日 00:00。
DateTime startOfMonth(DateTime time) => DateTime(time.year, time.month);

/// YYYY-MM-DD，作为 checkins 主键、SQLite 日期分组键。
String dateKey(DateTime time) {
  final String m = time.month.toString().padLeft(2, '0');
  final String d = time.day.toString().padLeft(2, '0');
  return '${time.year}-$m-$d';
}

/// 把秒数格式化为「12 分钟」；不足 1 分钟但大于 0 时显示「不到 1 分钟」。
String formatMinutes(int seconds) {
  if (seconds <= 0) return '0 分钟';
  if (seconds < 60) return '不到 1 分钟';
  return '${(seconds / 60).floor()} 分钟';
}

/// 把秒数格式化为「5 分 12 秒」，用于明细列表。
String formatDurationDetail(int seconds) {
  if (seconds <= 0) return '0 秒';
  final int m = seconds ~/ 60;
  final int s = seconds % 60;
  if (m == 0) return '$s 秒';
  if (s == 0) return '$m 分钟';
  return '$m 分 $s 秒';
}

/// 计时器文本：MM:SS，超过 1 小时显示 HH:MM:SS。
String formatClock(int seconds) {
  final int safe = seconds < 0 ? 0 : seconds;
  final int h = safe ~/ 3600;
  final int m = (safe % 3600) ~/ 60;
  final int s = safe % 60;
  final String mm = m.toString().padLeft(2, '0');
  final String ss = s.toString().padLeft(2, '0');
  if (h > 0) return '$h:$mm:$ss';
  return '$mm:$ss';
}

/// 7 天图表用的短标签：周一 → 一。
String weekdayShort(DateTime time) {
  const List<String> labels = ['一', '二', '三', '四', '五', '六', '日'];
  return labels[(time.weekday - 1).clamp(0, 6)];
}

/// 明细列表的日期标题：今天 / 昨天 / 11月27日。
String friendlyDate(DateTime time) {
  final DateTime today = startOfDay(DateTime.now());
  final DateTime day = startOfDay(time);
  final int diff = today.difference(day).inDays;
  if (diff == 0) return '今天';
  if (diff == 1) return '昨天';
  if (diff == 2) return '前天';
  return '${time.month} 月 ${time.day} 日';
}

/// 按小时给出问候语，首页顶部使用。
String greetingFor(DateTime time) {
  final int hour = time.hour;
  if (hour < 6) return '夜深啦';
  if (hour < 12) return '早上好';
  if (hour < 14) return '中午好';
  if (hour < 18) return '下午好';
  return '晚上好';
}

/// 年级中文名：1 → 一年级。
String gradeText(int grade) {
  const List<String> names = ['一', '二', '三', '四', '五'];
  if (grade < 1 || grade > 5) return '一年级';
  return '${names[grade - 1]}年级';
}

/// 学习记录里的频道中文名。
String categoryName(String key) {
  switch (key) {
    case 'song':
      return '儿歌';
    case 'animation':
      return '动画';
    case 'picturebook':
      return '绘本';
    case 'textbook':
      return '教材';
    case 'parentchild':
      return '亲子互动';
    default:
      return '学习';
  }
}

/// 把秒数换算成「分钟数」，最少 1 分钟，用于柱状图展示。
int secondsToChartMinutes(int seconds) => (seconds / 60).ceil();

/// 根据每天分钟数给出鼓励语，家长报告里使用。
String encouragement(int totalSeconds, int activeDays) {
  if (totalSeconds <= 0) return '新的一周，从打开第一个英文故事开始吧。';
  if (activeDays >= 5) return '太棒了！这周几乎每天都在学英语。';
  if (activeDays >= 3) return '节奏不错，继续保持每天一点点。';
  return '已经开始了，明天再多 5 分钟就更好啦。';
}
