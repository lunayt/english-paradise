import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/content_item.dart';
import '../models/recording.dart';
import '../models/study_record.dart';
import '../utils/formatters.dart';

/// 本地 SQLite 封装（Android / iOS / 桌面）：学习记录、按天打卡、
/// 家长添加的内容、亲子录音四张表。
/// 表结构与 PRD 7.2 保持一致，数据库只存在设备本地，不上传任何数据。
///
/// 网页版走 `db_helper_web.dart`，对外 API 与本文件完全一致。
class DbHelper {
  DbHelper._();

  static final DbHelper instance = DbHelper._();

  static const String _dbName = 'english_paradise.db';
  static const int _dbVersion = 3;

  Database? _db;

  Future<Database> get database async {
    final Database? cached = _db;
    if (cached != null) return cached;
    final Database opened = await _open();
    _db = opened;
    return opened;
  }

  /// 家长手动添加的内容。与内置清单分开存，替换 assets 清单不会丢。
  static Future<void> _createCustomContentTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS custom_contents (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        category TEXT NOT NULL,
        url TEXT NOT NULL,
        cover TEXT,
        duration INTEGER,
        episodes INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL
      )
    ''');
  }

  /// 被隐藏的内置内容 id。只在本机屏蔽展示，内置清单文件不动，可随时恢复。
  static Future<void> _createHiddenContentTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS hidden_contents (
        content_id TEXT PRIMARY KEY,
        created_at TEXT NOT NULL
      )
    ''');
  }

  Future<Database> _open() async {
    final String path = p.join(await getDatabasesPath(), _dbName);
    return openDatabase(
      path,
      version: _dbVersion,
      onCreate: (Database db, int version) async {
        await db.execute('''
          CREATE TABLE study_records (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            content_id TEXT NOT NULL,
            title TEXT NOT NULL,
            category TEXT NOT NULL,
            started_at TEXT NOT NULL,
            duration_sec INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await db.execute('''
          CREATE TABLE checkins (
            date TEXT PRIMARY KEY,
            total_sec INTEGER NOT NULL DEFAULT 0,
            contents INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await db.execute('''
          CREATE TABLE recordings (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            task_id TEXT NOT NULL,
            file_path TEXT NOT NULL,
            created_at TEXT NOT NULL
          )
        ''');
        // 按时间倒序查询明细是高频操作，加索引避免数据量变大后卡顿。
        await db.execute(
          'CREATE INDEX idx_study_records_started_at ON study_records(started_at)',
        );
        await _createCustomContentTable(db);
        await _createHiddenContentTable(db);
      },
      onUpgrade: (Database db, int oldVersion, int newVersion) async {
        if (oldVersion < 2) {
          await _createCustomContentTable(db);
        }
        if (oldVersion < 3) {
          await _createHiddenContentTable(db);
        }
      },
    );
  }

  // ---------------------------------------------------------------------------
  // 学习记录
  // ---------------------------------------------------------------------------

  Future<int> insertStudyRecord(StudyRecord record) async {
    final Database db = await database;
    return db.insert('study_records', record.toMap());
  }

  /// 查询明细，可选时间区间（左闭右开）。默认按开始时间倒序。
  Future<List<StudyRecord>> queryStudyRecords({
    DateTime? start,
    DateTime? end,
    int limit = 300,
  }) async {
    final Database db = await database;
    final List<String> conditions = <String>[];
    final List<Object?> args = <Object?>[];
    if (start != null) {
      conditions.add('started_at >= ?');
      args.add(start.toIso8601String());
    }
    if (end != null) {
      conditions.add('started_at < ?');
      args.add(end.toIso8601String());
    }

    final List<Map<String, Object?>> rows = await db.query(
      'study_records',
      where: conditions.isEmpty ? null : conditions.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'started_at DESC',
      limit: limit,
    );
    return rows.map(StudyRecord.fromMap).toList();
  }

  /// 区间内累计学习秒数。
  Future<int> sumDuration({DateTime? start, DateTime? end}) async {
    final Database db = await database;
    final List<String> conditions = <String>[];
    final List<Object?> args = <Object?>[];
    if (start != null) {
      conditions.add('started_at >= ?');
      args.add(start.toIso8601String());
    }
    if (end != null) {
      conditions.add('started_at < ?');
      args.add(end.toIso8601String());
    }
    final String where = conditions.isEmpty
        ? ''
        : 'WHERE ${conditions.join(' AND ')}';
    final List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT COALESCE(SUM(duration_sec), 0) AS total FROM study_records $where',
      args,
    );
    return (rows.first['total'] as num?)?.toInt() ?? 0;
  }

  /// 区间内学习过的不同内容数量（同一视频看两次只算 1 个）。
  Future<int> countDistinctContents({DateTime? start, DateTime? end}) async {
    final Database db = await database;
    final List<String> conditions = <String>[];
    final List<Object?> args = <Object?>[];
    if (start != null) {
      conditions.add('started_at >= ?');
      args.add(start.toIso8601String());
    }
    if (end != null) {
      conditions.add('started_at < ?');
      args.add(end.toIso8601String());
    }
    final String where = conditions.isEmpty
        ? ''
        : 'WHERE ${conditions.join(' AND ')}';
    final List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT COUNT(DISTINCT content_id) AS total FROM study_records $where',
      args,
    );
    return (rows.first['total'] as num?)?.toInt() ?? 0;
  }

  // ---------------------------------------------------------------------------
  // 打卡（按天聚合）
  // ---------------------------------------------------------------------------

  /// 学习结束时累加当天的时长与内容次数。
  Future<void> upsertCheckin(DateTime day, int seconds) async {
    final Database db = await database;
    final String key = dateKey(day);
    final List<Map<String, Object?>> rows = await db.query(
      'checkins',
      where: 'date = ?',
      whereArgs: <Object?>[key],
      limit: 1,
    );
    if (rows.isEmpty) {
      await db.insert('checkins', <String, Object?>{
        'date': key,
        'total_sec': seconds,
        'contents': 1,
      });
    } else {
      await db.rawUpdate(
        'UPDATE checkins SET total_sec = total_sec + ?, contents = contents + 1 WHERE date = ?',
        <Object?>[seconds, key],
      );
    }
  }

  /// 有学习记录的日期（倒序），用于计算连续打卡天数。
  Future<List<String>> checkinDateKeys({int limit = 400}) async {
    final Database db = await database;
    final List<Map<String, Object?>> rows = await db.query(
      'checkins',
      columns: <String>['date'],
      where: 'total_sec > 0',
      orderBy: 'date DESC',
      limit: limit,
    );
    return rows
        .map((Map<String, Object?> row) => row['date'] as String? ?? '')
        .where((String date) => date.isNotEmpty)
        .toList();
  }

  // ---------------------------------------------------------------------------
  // 家长添加的内容
  // ---------------------------------------------------------------------------

  Future<void> insertCustomContent(ContentItem item) async {
    final Database db = await database;
    await db.insert('custom_contents', <String, Object?>{
      'id': item.id,
      'title': item.title,
      'category': item.category,
      'url': item.url,
      'cover': item.cover,
      'duration': item.duration,
      'episodes': item.episodes,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<List<ContentItem>> queryCustomContents() async {
    final Database db = await database;
    final List<Map<String, Object?>> rows = await db.query(
      'custom_contents',
      orderBy: 'created_at DESC',
    );
    return rows.map((Map<String, Object?> row) {
      final String category = row['category'] as String? ?? '';
      return ContentItem(
        id: row['id'] as String? ?? '',
        title: row['title'] as String? ?? '',
        category: category,
        grades: const <int>[],
        stages: const <String>[],
        url: row['url'] as String? ?? '',
        cover: row['cover'] as String?,
        duration: (row['duration'] as num?)?.toInt(),
        episodes: (row['episodes'] as num?)?.toInt() ?? 1,
        tags: const <String>[],
        task: category == 'parentchild'
            ? '和孩子一起看这集，跟读 3 句并录音'
            : null,
      );
    }).where((ContentItem item) => item.id.isNotEmpty).toList();
  }

  Future<void> deleteCustomContent(String id) async {
    final Database db = await database;
    await db.delete(
      'custom_contents',
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }

  // ---------------------------------------------------------------------------
  // 内置内容的隐藏 / 恢复
  // ---------------------------------------------------------------------------

  Future<Set<String>> queryHiddenContentIds() async {
    final Database db = await database;
    final List<Map<String, Object?>> rows = await db.query(
      'hidden_contents',
      columns: <String>['content_id'],
    );
    return rows
        .map((Map<String, Object?> row) => row['content_id'] as String? ?? '')
        .where((String id) => id.isNotEmpty)
        .toSet();
  }

  Future<void> insertHiddenContent(String id) async {
    final Database db = await database;
    await db.insert('hidden_contents', <String, Object?>{
      'content_id': id,
      'created_at': DateTime.now().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteHiddenContent(String id) async {
    final Database db = await database;
    await db.delete(
      'hidden_contents',
      where: 'content_id = ?',
      whereArgs: <Object?>[id],
    );
  }

  Future<int> deleteAllHiddenContents() async {
    final Database db = await database;
    return db.delete('hidden_contents');
  }

  // ---------------------------------------------------------------------------
  // 亲子录音
  // ---------------------------------------------------------------------------

  Future<int> insertRecording(RecordingItem recording) async {
    final Database db = await database;
    return db.insert('recordings', recording.toMap());
  }

  Future<List<RecordingItem>> queryRecordings({int limit = 20}) async {
    final Database db = await database;
    final List<Map<String, Object?>> rows = await db.query(
      'recordings',
      orderBy: 'created_at DESC',
      limit: limit,
    );
    return rows.map(RecordingItem.fromMap).toList();
  }

  Future<void> deleteRecording(int id) async {
    final Database db = await database;
    await db.delete('recordings', where: 'id = ?', whereArgs: <Object?>[id]);
  }
}
