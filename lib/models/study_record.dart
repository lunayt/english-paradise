/// 一条学习记录：对应 SQLite 表 study_records 的一行。
class StudyRecord {
  const StudyRecord({
    this.id,
    required this.contentId,
    required this.title,
    required this.category,
    required this.startedAt,
    required this.durationSec,
  });

  final int? id;
  final String contentId;
  final String title;
  final String category;
  final DateTime startedAt;
  final int durationSec;

  Map<String, Object?> toMap() {
    return {
      'content_id': contentId,
      'title': title,
      'category': category,
      'started_at': startedAt.toIso8601String(),
      'duration_sec': durationSec,
    };
  }

  factory StudyRecord.fromMap(Map<String, Object?> map) {
    return StudyRecord(
      id: map['id'] as int?,
      contentId: map['content_id'] as String? ?? '',
      title: map['title'] as String? ?? '',
      category: map['category'] as String? ?? '',
      startedAt:
          DateTime.tryParse(map['started_at'] as String? ?? '') ??
          DateTime.now(),
      durationSec: (map['duration_sec'] as num?)?.toInt() ?? 0,
    );
  }

  /// YYYY-MM-DD，用于按天聚合与明细分组。
  String get dateKey {
    final String m = startedAt.month.toString().padLeft(2, '0');
    final String d = startedAt.day.toString().padLeft(2, '0');
    return '${startedAt.year}-$m-$d';
  }
}
