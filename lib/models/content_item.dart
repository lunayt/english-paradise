import 'study_level.dart';

/// 内容清单里的一个条目：儿歌 / 动画 / 绘本 / 教材 / 亲子任务。
///
/// 字段与 assets/data/content_manifest.json 一一对应，新增字段全部做了容错，
/// 这样家长替换清单时即使少写可选字段也不会让 App 崩溃。
class ContentItem {
  const ContentItem({
    required this.id,
    required this.title,
    required this.category,
    required this.grades,
    required this.url,
    this.stages = const [],
    this.cover,
    this.duration,
    this.episodes = 1,
    this.tags = const [],
    this.task,
    this.sentences = const [],
  });

  final String id;
  final String title;

  /// song / animation / picturebook / textbook / parentchild
  final String category;

  /// 适用年级，1–5，可同时属于多个年级
  final List<int> grades;

  /// 适用学前阶段：`enlightenment`（启蒙）/ `kindergarten`（幼儿园）。
  /// 与 grades 可以同时存在，例如一条佩奇既适合幼儿园也适合 1–3 年级。
  final List<String> stages;

  /// B 站短链或完整链接
  final String url;

  /// 封面图，空字符串视为没有封面
  final String? cover;

  /// 时长（秒），多 P 合集为总时长，仅用于展示
  final int? duration;

  /// 集数 / 分 P 数，>1 时卡片展示为「N 集」
  final int episodes;

  final List<String> tags;

  /// 亲子互动任务说明（仅 parentchild 频道使用）
  final String? task;

  /// 亲子跟读示范句子（可选）
  final List<String> sentences;

  factory ContentItem.fromJson(Map<String, dynamic> json) {
    return ContentItem(
      id: _asString(json['id']),
      title: _asString(json['title']),
      category: _asString(json['category']),
      grades: _asIntList(json['grades']),
      stages: _asStageList(json['stages']),
      url: _asString(json['url']),
      cover: _asNullableString(json['cover']),
      duration: _asNullableInt(json['duration']),
      episodes: _asNullableInt(json['episodes']) ?? 1,
      tags: _asStringList(json['tags']),
      task: _asNullableString(json['task']),
      sentences: _asStringList(json['sentences']),
    );
  }

  /// 是否适用于指定年级；传 null 表示「全部年级」。
  bool matchesGrade(int? grade) => grade == null || grades.contains(grade);

  /// 标题模糊搜索，忽略大小写与首尾空格。
  bool matchesQuery(String query) {
    final String q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return title.toLowerCase().contains(q);
  }

  /// 卡片上的时长 / 集数短标签。
  String get durationLabel {
    if (episodes > 1) return '$episodes 集';
    final int seconds = duration ?? 0;
    if (seconds <= 0) return '短片';
    if (seconds < 60) return '$seconds 秒';
    final int minutes = (seconds / 60).round();
    return '$minutes 分钟';
  }

  /// 年级标签，如「1-3 年级」。
  String get gradeLabel {
    if (grades.isEmpty) return '全年级';
    final List<int> sorted = [...grades]..sort();
    if (sorted.length == 1) return '${sorted.first} 年级';
    final bool continuous = List<int>.generate(
      sorted.last - sorted.first + 1,
      (int i) => sorted.first + i,
    ).every(sorted.contains);
    if (continuous) return '${sorted.first}-${sorted.last} 年级';
    return '${sorted.map((int g) => '$g').join('、')} 年级';
  }

  /// 是否适用于某个学习阶段；传 null 表示「全部阶段」。
  /// 年级阶段同时兼容旧的 `grades` 字段与新的 `stages: ["grade2"]`。
  bool matchesLevel(StudyLevel? level) {
    if (level == null) return true;
    // 家长手动添加的内容没有标注阶段，默认对所有阶段可见。
    if (grades.isEmpty && stages.isEmpty) return true;
    if (level.grade != null) {
      return grades.contains(level.grade) || stages.contains(level.key);
    }
    return stages.contains(level.key);
  }

  /// 卡片徽标优先展示的学前阶段 / 年级。
  StudyLevel get primaryLevel {
    if (stages.contains(StudyLevel.enlightenmentKey)) {
      return StudyLevel.enlightenment;
    }
    if (stages.contains(StudyLevel.kindergartenKey)) {
      return StudyLevel.kindergarten;
    }
    final StudyLevel? gradeLevel = StudyLevel.fromGrades(grades);
    if (gradeLevel != null) return gradeLevel;
    for (final String key in stages) {
      final StudyLevel? level = StudyLevel.byKey(key);
      if (level != null) return level;
    }
    return StudyLevel.kindergarten;
  }

  /// 卡片上的阶段短标签：启蒙 / 幼儿园 / 1-3 年级。
  String get levelBadgeLabel {
    final bool hasEnlightenment = stages.contains(StudyLevel.enlightenmentKey);
    final bool hasKindergarten = stages.contains(StudyLevel.kindergartenKey);
    if (hasEnlightenment && hasKindergarten) return '启蒙/幼儿园';
    if (hasEnlightenment) return '启蒙';
    if (hasKindergarten) return '幼儿园';
    if (grades.isNotEmpty) return gradeLabel;
    for (final String key in stages) {
      final StudyLevel? level = StudyLevel.byKey(key);
      if (level != null) return level.label;
    }
    return '全阶段';
  }

  /// 清单缺字段时仍能构造出可点击的条目（防止整页崩溃）。
  bool get isPlayable => url.trim().isNotEmpty;

  /// 是否为家长通过「新增」按钮添加的内容。
  bool get isCustom => id.startsWith('custom_');

  static String _asString(Object? value) => value?.toString().trim() ?? '';

  static String? _asNullableString(Object? value) {
    final String text = _asString(value);
    return text.isEmpty ? null : text;
  }

  static int? _asNullableInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '');
  }

  static List<int> _asIntList(Object? value) {
    if (value is! List) return const [];
    return value
        .map((Object? e) => _asNullableInt(e))
        .whereType<int>()
        .where((int g) => g >= 1 && g <= 5)
        .toList();
  }

  static List<String> _asStringList(Object? value) {
    if (value is! List) return const [];
    return value
        .map((Object? e) => e?.toString().trim() ?? '')
        .where((String e) => e.isNotEmpty)
        .toList();
  }

  /// 只保留已知阶段 key，清单写错时静默忽略，不让 App 崩溃。
  static List<String> _asStageList(Object? value) {
    return _asStringList(
      value,
    ).where((String key) => StudyLevel.byKey(key) != null).toList();
  }
}

/// 清单里的频道定义。
class CategoryInfo {
  const CategoryInfo({
    required this.key,
    required this.name,
    required this.icon,
  });

  final String key;
  final String name;

  /// 清单内的图标名（如 music_note），由 CategoryStyle 转成 IconData。
  final String icon;

  factory CategoryInfo.fromJson(Map<String, dynamic> json) {
    return CategoryInfo(
      key: json['key']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      icon: json['icon']?.toString() ?? '',
    );
  }
}
