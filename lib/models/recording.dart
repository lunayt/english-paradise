/// 亲子跟读录音：对应 SQLite 表 recordings 的一行。
/// 录音文件本身保存在 App 私有目录，数据库只存路径。
class RecordingItem {
  const RecordingItem({
    this.id,
    required this.taskId,
    required this.filePath,
    required this.createdAt,
  });

  final int? id;
  final String taskId;
  final String filePath;
  final DateTime createdAt;

  Map<String, Object?> toMap() {
    return {
      'task_id': taskId,
      'file_path': filePath,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory RecordingItem.fromMap(Map<String, Object?> map) {
    return RecordingItem(
      id: map['id'] as int?,
      taskId: map['task_id'] as String? ?? '',
      filePath: map['file_path'] as String? ?? '',
      createdAt:
          DateTime.tryParse(map['created_at'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}
