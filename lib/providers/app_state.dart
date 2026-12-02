import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/content_repository.dart';
import '../models/study_level.dart';
import '../services/study_service.dart';

/// 全局状态：当前学习阶段、昵称、今日学习数据、连续打卡、家长模式解锁状态。
/// 通过 provider 注入，页面只读或调用方法，不直接碰 SharedPreferences。
class AppState extends ChangeNotifier {
  AppState(this.repository);

  final ContentRepository repository;

  static const String _kLevel = 'current_level';
  static const String _kLegacyGrade = 'current_grade';
  static const String _kChildName = 'child_name';

  /// 每日目标 20 分钟，首页进度环使用（不是强制限制）。
  static const int dailyGoalMinutes = 20;

  // 默认进入幼儿园阶段；旧版本保存过年级的用户会在 init() 中自动迁移。
  StudyLevel _level = StudyLevel.kindergarten;
  String _childName = '小小英语家';
  int _streakDays = 0;
  int _todaySeconds = 0;
  int _weekSeconds = 0;
  bool _parentUnlocked = false;
  bool _statsLoading = false;

  StudyLevel get level => _level;

  /// 兼容旧代码：年级阶段返回 1–5，学前阶段返回 null。
  int? get grade => _level.grade;
  String get childName => _childName;
  int get streakDays => _streakDays;
  int get todaySeconds => _todaySeconds;
  int get weekSeconds => _weekSeconds;

  /// 家长验证只在本次运行有效，App 重启后需要重新验证，避免孩子误入。
  bool get parentUnlocked => _parentUnlocked;
  bool get statsLoading => _statsLoading;

  int get todayMinutes => _todaySeconds ~/ 60;

  /// 0–1 的今日目标进度。
  double get dailyProgress {
    final double target = dailyGoalMinutes * 60;
    if (target <= 0) return 0;
    return (_todaySeconds / target).clamp(0.0, 1.0);
  }

  /// 读取本地偏好并刷新一次统计。数据库异常时保持 0，不影响 App 启动。
  Future<void> init() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final StudyLevel? savedLevel = StudyLevel.byKey(prefs.getString(_kLevel));
      final int? legacyGrade = prefs.getInt(_kLegacyGrade);
      _level =
          savedLevel ??
          (legacyGrade != null
              ? StudyLevel.fromGrade(legacyGrade)
              : StudyLevel.kindergarten);
      _childName = prefs.getString(_kChildName) ?? '小小英语家';
    } catch (_) {
      // 偏好读取失败时使用默认值，App 仍可离线使用。
    }
    await refreshStats(notify: false);
    notifyListeners();
  }

  Future<void> setLevel(StudyLevel level) async {
    if (level.key == _level.key) return;
    _level = level;
    notifyListeners();
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kLevel, level.key);
    } catch (_) {
      // 忽略持久化失败，当前会话内仍生效。
    }
  }

  Future<void> setChildName(String name) async {
    final String trimmed = name.trim();
    if (trimmed.isEmpty || trimmed == _childName) return;
    _childName = trimmed;
    notifyListeners();
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kChildName, trimmed);
    } catch (_) {
      // 忽略持久化失败。
    }
  }

  /// 重新计算今日 / 本周 / 连续打卡。页面返回首页时可主动调用。
  Future<void> refreshStats({bool notify = true}) async {
    _statsLoading = true;
    if (notify) notifyListeners();
    try {
      final List<int> values = await Future.wait<int>(<Future<int>>[
        StudyService.todaySeconds(),
        StudyService.weekSeconds(),
        StudyService.streakDays(),
      ]);
      _todaySeconds = values[0];
      _weekSeconds = values[1];
      _streakDays = values[2];
    } catch (_) {
      // 数据读取失败时保留上一次的值，避免首页闪 0。
    } finally {
      _statsLoading = false;
      if (notify) notifyListeners();
    }
  }

  void unlockParent() {
    if (_parentUnlocked) return;
    _parentUnlocked = true;
    notifyListeners();
  }

  void lockParent() {
    if (!_parentUnlocked) return;
    _parentUnlocked = false;
    notifyListeners();
  }
}
