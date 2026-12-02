import 'dart:convert';

import 'package:web/web.dart' as web;

import '../models/content_item.dart';
import '../models/recording.dart';
import '../models/study_record.dart';
import '../utils/formatters.dart';

/// 网页版本地数据库：结构化数据整体保存在浏览器 localStorage 的一个 JSON 里。
///
/// 为什么不用 SQLite：浏览器里没有可用的 sqflite，而这份数据量很小
/// （一条学习记录约 200 字节，Safari 单来源约 5MB，够存数年记录），
/// 音频等大文件不在这里，见 `recording_store_web.dart`（走 IndexedDB）。
///
/// 表名、字段名、排序与过滤语义都跟 `db_helper_io.dart` 对齐，
/// 上层页面与 StudyService 完全无感。
class DbHelper {
  DbHelper._();

  static final DbHelper instance = DbHelper._();

  /// 与 sqflite 版的 schema 版本对应，升级表结构时同步 +1。
  static const String _storageKey = 'english_paradise_db_v2';

  static const List<String> _listTables = <String>[
    'study_records',
    'custom_contents',
    'hidden_contents',
    'recordings',
  ];

  Map<String, dynamic>? _cache;

  // ---------------------------------------------------------------------------
  // 读写底层
  // ---------------------------------------------------------------------------

  Map<String, dynamic> _data() {
    final Map<String, dynamic>? cached = _cache;
    if (cached != null) return cached;
    Map<String, dynamic> loaded = <String, dynamic>{};
    try {
      final String? raw = web.window.localStorage.getItem(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final Object? decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) loaded = decoded;
      }
    } catch (_) {
      // 本地数据损坏时直接重建，保证 App 能正常启动。
      loaded = <String, dynamic>{};
    }
    _cache = _normalize(loaded);
    return _cache!;
  }

  /// 补齐缺失的表，避免老数据 / 手改过的数据导致空指针。
  Map<String, dynamic> _normalize(Map<String, dynamic> raw) {
    final Map<String, dynamic> data = Map<String, dynamic>.from(raw);
    for (final String table in _listTables) {
      final Object? value = data[table];
      data[table] = value is List ? value : <dynamic>[];
    }
    final Object? checkins = data['checkins'];
    data['checkins'] = checkins is Map ? checkins : <String, dynamic>{};
    final Object? seq = data['seq'];
    data['seq'] = seq is Map ? seq : <String, dynamic>{};
    return data;
  }

  /// 写回 localStorage。配额不足 / 隐私模式会抛异常，由调用方提示用户。
  void _flush() {
    web.window.localStorage.setItem(_storageKey, jsonEncode(_cache));
  }

  List<Map<String, dynamic>> _table(String name) {
    final List<dynamic> raw = _data()[name] as List<dynamic>;
    return raw.whereType<Map<String, dynamic>>().toList();
  }

  /// 取下一个自增 id，语义对齐 SQLite 的 AUTOINCREMENT。
  int _nextId(String name) {
    final Map<String, dynamic> data = _data();
    final Map<String, dynamic> seq = data['seq'] as Map<String, dynamic>;
    final int next = ((seq[name] as num?)?.toInt() ?? 0) + 1;
    seq[name] = next;
    return next;
  }

  /// 与 SQL 里 `started_at >= ?` / `started_at < ?` 等价的区间判断。
  bool _inRange(String iso, DateTime? start, DateTime? end) {
    if (start != null && iso.compareTo(start.toIso8601String()) < 0) {
      return false;
    }
    if (end != null && iso.compareTo(end.toIso8601String()) >= 0) {
      return false;
    }
    return true;
  }

  // ---------------------------------------------------------------------------
  // 学习记录
  // ---------------------------------------------------------------------------

  Future<int> insertStudyRecord(StudyRecord record) async {
    final List<Map<String, dynamic>> rows = _table('study_records');
    final int id = _nextId('study_records');
    rows.add(<String, dynamic>{'id': id, ...record.toMap()});
    _data()['study_records'] = rows;
    _flush();
    return id;
  }

  /// 查询明细，可选时间区间（左闭右开）。默认按开始时间倒序。
  Future<List<StudyRecord>> queryStudyRecords({
    DateTime? start,
    DateTime? end,
    int limit = 300,
  }) async {
    final List<Map<String, dynamic>> rows = _table('study_records')
        .where(
          (Map<String, dynamic> row) => _inRange(
            row['started_at'] as String? ?? '',
            start,
            end,
          ),
        )
        .toList()
      ..sort(
        (Map<String, dynamic> a, Map<String, dynamic> b) =>
            (b['started_at'] as String? ?? '').compareTo(
              a['started_at'] as String? ?? '',
            ),
      );
    return rows.take(limit).map(StudyRecord.fromMap).toList();
  }

  Future<int> sumDuration({DateTime? start, DateTime? end}) async {
    int total = 0;
    for (final Map<String, dynamic> row in _table('study_records')) {
      if (_inRange(row['started_at'] as String? ?? '', start, end)) {
        total += (row['duration_sec'] as num?)?.toInt() ?? 0;
      }
    }
    return total;
  }

  Future<int> countDistinctContents({DateTime? start, DateTime? end}) async {
    final Set<String> ids = <String>{};
    for (final Map<String, dynamic> row in _table('study_records')) {
      if (_inRange(row['started_at'] as String? ?? '', start, end)) {
        final String id = row['content_id'] as String? ?? '';
        if (id.isNotEmpty) ids.add(id);
      }
    }
    return ids.length;
  }

  // ---------------------------------------------------------------------------
  // 打卡（按天聚合）
  // ---------------------------------------------------------------------------

  Future<void> upsertCheckin(DateTime day, int seconds) async {
    final Map<String, dynamic> checkins =
        _data()['checkins'] as Map<String, dynamic>;
    final String key = dateKey(day);
    final Object? existing = checkins[key];
    if (existing is Map<String, dynamic>) {
      final int total = (existing['total_sec'] as num?)?.toInt() ?? 0;
      final int contents = (existing['contents'] as num?)?.toInt() ?? 0;
      existing['total_sec'] = total + seconds;
      existing['contents'] = contents + 1;
    } else {
      checkins[key] = <String, dynamic>{
        'total_sec': seconds,
        'contents': 1,
      };
    }
    _flush();
  }

  Future<List<String>> checkinDateKeys({int limit = 400}) async {
    final Map<String, dynamic> checkins =
        _data()['checkins'] as Map<String, dynamic>;
    final List<String> keys = <String>[];
    for (final MapEntry<String, dynamic> entry in checkins.entries) {
      final Object? value = entry.value;
      final int seconds = value is Map<String, dynamic>
          ? (value['total_sec'] as num?)?.toInt() ?? 0
          : 0;
      if (seconds > 0) keys.add(entry.key);
    }
    keys.sort((String a, String b) => b.compareTo(a));
    return keys.take(limit).toList();
  }

  // ---------------------------------------------------------------------------
  // 家长添加的内容
  // ---------------------------------------------------------------------------

  Future<void> insertCustomContent(ContentItem item) async {
    final List<Map<String, dynamic>> rows = _table('custom_contents')
      ..removeWhere(
        (Map<String, dynamic> row) => row['id'] == item.id,
      );
    rows.add(<String, dynamic>{
      'id': item.id,
      'title': item.title,
      'category': item.category,
      'url': item.url,
      'cover': item.cover,
      'duration': item.duration,
      'episodes': item.episodes,
      'created_at': DateTime.now().toIso8601String(),
    });
    _data()['custom_contents'] = rows;
    _flush();
  }

  Future<List<ContentItem>> queryCustomContents() async {
    final List<Map<String, dynamic>> rows = _table('custom_contents')
      ..sort(
        (Map<String, dynamic> a, Map<String, dynamic> b) =>
            (b['created_at'] as String? ?? '').compareTo(
              a['created_at'] as String? ?? '',
            ),
      );
    return rows
        .map((Map<String, dynamic> row) {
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
        })
        .where((ContentItem item) => item.id.isNotEmpty)
        .toList();
  }

  Future<void> deleteCustomContent(String id) async {
    final List<Map<String, dynamic>> rows = _table('custom_contents')
      ..removeWhere((Map<String, dynamic> row) => row['id'] == id);
    _data()['custom_contents'] = rows;
    _flush();
  }

  // ---------------------------------------------------------------------------
  // 内置内容的隐藏 / 恢复
  // ---------------------------------------------------------------------------

  Future<Set<String>> queryHiddenContentIds() async {
    return _table('hidden_contents')
        .map((Map<String, dynamic> row) => row['content_id'] as String? ?? '')
        .where((String id) => id.isNotEmpty)
        .toSet();
  }

  Future<void> insertHiddenContent(String id) async {
    final List<Map<String, dynamic>> rows = _table('hidden_contents')
      ..removeWhere(
        (Map<String, dynamic> row) => row['content_id'] == id,
      );
    rows.add(<String, dynamic>{
      'content_id': id,
      'created_at': DateTime.now().toIso8601String(),
    });
    _data()['hidden_contents'] = rows;
    _flush();
  }

  Future<void> deleteHiddenContent(String id) async {
    final List<Map<String, dynamic>> rows = _table('hidden_contents')
      ..removeWhere((Map<String, dynamic> row) => row['content_id'] == id);
    _data()['hidden_contents'] = rows;
    _flush();
  }

  Future<int> deleteAllHiddenContents() async {
    final int removed = _table('hidden_contents').length;
    _data()['hidden_contents'] = <dynamic>[];
    _flush();
    return removed;
  }

  // ---------------------------------------------------------------------------
  // 亲子录音（音频本体在 IndexedDB，这里只存元数据）
  // ---------------------------------------------------------------------------

  Future<int> insertRecording(RecordingItem recording) async {
    final List<Map<String, dynamic>> rows = _table('recordings');
    final int id = _nextId('recordings');
    rows.add(<String, dynamic>{'id': id, ...recording.toMap()});
    _data()['recordings'] = rows;
    _flush();
    return id;
  }

  Future<List<RecordingItem>> queryRecordings({int limit = 20}) async {
    final List<Map<String, dynamic>> rows = _table('recordings')
      ..sort(
        (Map<String, dynamic> a, Map<String, dynamic> b) =>
            (b['created_at'] as String? ?? '').compareTo(
              a['created_at'] as String? ?? '',
            ),
      );
    return rows.take(limit).map(RecordingItem.fromMap).toList();
  }

  Future<void> deleteRecording(int id) async {
    final List<Map<String, dynamic>> rows = _table('recordings')
      ..removeWhere((Map<String, dynamic> row) => (row['id'] as num?) == id);
    _data()['recordings'] = rows;
    _flush();
  }
}
