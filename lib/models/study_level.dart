import 'dart:math' as math;

/// 学习阶段类型：学前启蒙 / 幼儿园 / 小学年级。
enum StudyLevelKind { enlightenment, kindergarten, grade }

/// 一个学习阶段：启蒙、幼儿园、一年级 … 五年级。
///
/// 内容清单里用 [key] 标识（`enlightenment` / `kindergarten` / `grade1`…），
/// 旧清单的 `grades: [1,2,3]` 仍然兼容，会被映射成对应年级。
class StudyLevel {
  const StudyLevel({
    required this.key,
    required this.label,
    required this.fullLabel,
    required this.englishName,
    required this.description,
    required this.kind,
    required this.emoji,
    this.grade,
  });

  /// 清单中使用的稳定 key。
  final String key;

  /// 简短展示名：启蒙 / 幼儿园 / 一年级。
  final String label;

  /// 完整名称：启蒙阶段 / 幼儿园阶段 / 一年级。
  final String fullLabel;

  final String englishName;

  /// 给孩子家长看的年龄/定位说明。
  final String description;

  final StudyLevelKind kind;
  final String emoji;

  /// 小学年级 1–5；学前阶段为 null。
  final int? grade;

  bool get isPreschool => kind != StudyLevelKind.grade;
  bool get isGrade => kind == StudyLevelKind.grade;

  static const String enlightenmentKey = 'enlightenment';
  static const String kindergartenKey = 'kindergarten';

  static const StudyLevel enlightenment = StudyLevel(
    key: enlightenmentKey,
    label: '启蒙',
    fullLabel: '启蒙阶段',
    englishName: 'Enlightenment',
    description: '0–3 岁 · 磨耳朵、亲子共听',
    kind: StudyLevelKind.enlightenment,
    emoji: '🌱',
  );

  static const StudyLevel kindergarten = StudyLevel(
    key: kindergartenKey,
    label: '幼儿园',
    fullLabel: '幼儿园阶段',
    englishName: 'Kindergarten',
    description: '3–6 岁 · 儿歌动画、兴趣启蒙',
    kind: StudyLevelKind.kindergarten,
    emoji: '🧸',
  );

  static const StudyLevel grade1 = StudyLevel(
    key: 'grade1',
    label: '一年级',
    fullLabel: '一年级',
    englishName: 'Grade 1',
    description: '启蒙衔接 · 听说先行',
    kind: StudyLevelKind.grade,
    grade: 1,
    emoji: '1️⃣',
  );

  static const StudyLevel grade2 = StudyLevel(
    key: 'grade2',
    label: '二年级',
    fullLabel: '二年级',
    englishName: 'Grade 2',
    description: '自然拼读 · 简单句型',
    kind: StudyLevelKind.grade,
    grade: 2,
    emoji: '2️⃣',
  );

  static const StudyLevel grade3 = StudyLevel(
    key: 'grade3',
    label: '三年级',
    fullLabel: '三年级',
    englishName: 'Grade 3',
    description: '课内同步 · 阅读起步',
    kind: StudyLevelKind.grade,
    grade: 3,
    emoji: '3️⃣',
  );

  static const StudyLevel grade4 = StudyLevel(
    key: 'grade4',
    label: '四年级',
    fullLabel: '四年级',
    englishName: 'Grade 4',
    description: '句型积累 · 分级阅读',
    kind: StudyLevelKind.grade,
    grade: 4,
    emoji: '4️⃣',
  );

  static const StudyLevel grade5 = StudyLevel(
    key: 'grade5',
    label: '五年级',
    fullLabel: '五年级',
    englishName: 'Grade 5',
    description: '进阶阅读 · 综合提升',
    kind: StudyLevelKind.grade,
    grade: 5,
    emoji: '5️⃣',
  );

  static const List<StudyLevel> preschool = <StudyLevel>[
    enlightenment,
    kindergarten,
  ];

  static const List<StudyLevel> grades = <StudyLevel>[
    grade1,
    grade2,
    grade3,
    grade4,
    grade5,
  ];

  static const List<StudyLevel> all = <StudyLevel>[
    enlightenment,
    kindergarten,
    grade1,
    grade2,
    grade3,
    grade4,
    grade5,
  ];

  /// 通过 key 查找阶段；未知 key 返回 null。
  static StudyLevel? byKey(String? key) {
    if (key == null || key.isEmpty) return null;
    for (final StudyLevel level in all) {
      if (level.key == key) return level;
    }
    return null;
  }

  /// 旧数据（grades: 1–5）映射到年级阶段。
  static StudyLevel fromGrade(int grade) {
    final int safe = grade.clamp(1, 5);
    return grades[safe - 1];
  }

  /// 清单 stages 字段的合法 key 集合。
  static Set<String> get validKeys => <String>{
    for (final StudyLevel level in all) level.key,
  };

  /// 取一组年级里最小的年级阶段，用于卡片上的阶段徽标。
  static StudyLevel? fromGrades(List<int> grades) {
    if (grades.isEmpty) return null;
    final int minGrade = grades.reduce(math.min);
    return fromGrade(minGrade);
  }
}
