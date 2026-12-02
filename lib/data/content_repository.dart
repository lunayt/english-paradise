import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show AssetBundle, rootBundle;

import '../models/content_item.dart';
import '../models/study_level.dart';
import 'db_helper.dart';

/// 内容清单读取失败时抛出，页面可展示友好提示。
class ManifestException implements Exception {
  ManifestException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 内容仓库：内置 JSON 清单 + 家长手动添加的内容 + 本机隐藏记录。
///
/// 内置清单来自 assets，家长添加的内容存在 SQLite（custom_contents 表），
/// 被隐藏的内置内容 id 存在 SQLite（hidden_contents 表）；
/// 三者合并后对外提供同一套筛选能力。替换 assets 清单不会丢手动内容与隐藏记录。
class ContentRepository extends ChangeNotifier {
  ContentRepository();

  static const String manifestPath = 'assets/data/content_manifest.json';

  List<CategoryInfo> _categories = const <CategoryInfo>[];
  List<ContentItem> _builtInItems = const <ContentItem>[];
  List<ContentItem> _customItems = const <ContentItem>[];
  List<ContentItem> _items = const <ContentItem>[];
  final Set<String> _hiddenIds = <String>{};
  String _version = '';
  String _updatedAt = '';

  List<CategoryInfo> get categories => List.unmodifiable(_categories);
  List<ContentItem> get items => List.unmodifiable(_items);
  String get version => _version;
  String get updatedAt => _updatedAt;
  bool get isLoaded => _items.isNotEmpty;

  /// 读取并解析内置清单。bundle 参数便于单元测试注入假数据。
  Future<void> load({AssetBundle? bundle}) async {
    try {
      final String raw = await (bundle ?? rootBundle).loadString(manifestPath);
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        throw ManifestException('内容清单格式不正确（根节点不是对象）');
      }

      final List<CategoryInfo> categories = _parseCategories(
        decoded['categories'],
      );
      final List<ContentItem> items = _parseItems(decoded['items']);
      if (categories.isEmpty) {
        throw ManifestException('内容清单缺少 categories 配置');
      }

      _categories = List.unmodifiable(categories);
      _builtInItems = List.unmodifiable(items);
      _version = decoded['version']?.toString() ?? '';
      _updatedAt = decoded['updated_at']?.toString() ?? '';
      _rebuildItems();
    } on ManifestException {
      rethrow;
    } catch (error) {
      throw ManifestException('内容清单加载失败，请检查 assets/data/content_manifest.json');
    }
  }

  /// 启动时从 SQLite 读取家长添加的内容与本机隐藏记录；数据库异常时保持只有内置内容。
  Future<void> loadLocalItems() async {
    try {
      _customItems = await DbHelper.instance.queryCustomContents();
      _hiddenIds
        ..clear()
        ..addAll(await DbHelper.instance.queryHiddenContentIds());
      _rebuildItems();
      notifyListeners();
    } catch (_) {
      // 数据库不可用时 App 仍可浏览内置内容。
    }
  }

  /// 新增家长内容。已存在同一 id 时返回 false，由页面提示重复。
  Future<bool> addCustomItem(ContentItem item) async {
    if (_items.any((ContentItem existing) => existing.id == item.id)) {
      return false;
    }
    await DbHelper.instance.insertCustomContent(item);
    _customItems = <ContentItem>[item, ..._customItems];
    _rebuildItems();
    notifyListeners();
    return true;
  }

  Future<void> removeCustomItem(String id) async {
    await DbHelper.instance.deleteCustomContent(id);
    _customItems = _customItems
        .where((ContentItem item) => item.id != id)
        .toList();
    _rebuildItems();
    notifyListeners();
  }

  /// 隐藏一条内置内容：只在本机屏蔽展示，清单文件不动，可随时恢复。
  Future<void> hideBuiltInItem(String id) async {
    if (_hiddenIds.contains(id)) return;
    final bool isBuiltIn = _builtInItems.any(
      (ContentItem item) => item.id == id,
    );
    if (!isBuiltIn) return;
    await DbHelper.instance.insertHiddenContent(id);
    _hiddenIds.add(id);
    _rebuildItems();
    notifyListeners();
  }

  /// 恢复一条被隐藏的内置内容。
  Future<void> restoreBuiltInItem(String id) async {
    if (!_hiddenIds.contains(id)) return;
    await DbHelper.instance.deleteHiddenContent(id);
    _hiddenIds.remove(id);
    _rebuildItems();
    notifyListeners();
  }

  /// 恢复全部被隐藏的内置内容。
  Future<void> restoreAllBuiltInItems() async {
    if (_hiddenIds.isEmpty) return;
    await DbHelper.instance.deleteAllHiddenContents();
    _hiddenIds.clear();
    _rebuildItems();
    notifyListeners();
  }

  /// 本机已隐藏的内置内容 id（管理面板判断「隐藏 / 恢复」用）。
  Set<String> get hiddenIds => Set<String>.unmodifiable(_hiddenIds);

  bool isHidden(String id) => _hiddenIds.contains(id);

  int get hiddenCount => _hiddenIds.length;

  /// 某频道下的全部内置内容（含已隐藏的），管理面板专用。
  List<ContentItem> builtInByCategory(String category) {
    return _builtInItems
        .where((ContentItem item) => item.category == category)
        .toList();
  }

  /// 测试用：直接注入隐藏集合，避免单元测试依赖 sqflite。
  @visibleForTesting
  void debugSetHiddenIds(Set<String> ids) {
    _hiddenIds
      ..clear()
      ..addAll(ids);
    _rebuildItems();
  }

  void _rebuildItems() {
    // 家长新加的内容排在最前面，方便刚添加完就能看到；
    // 被隐藏的内置内容不进入列表，但 id 保留在 hidden_contents 里可恢复。
    _items = List.unmodifiable(<ContentItem>[
      ..._customItems,
      ..._builtInItems.where(
        (ContentItem item) => !_hiddenIds.contains(item.id),
      ),
    ]);
  }

  List<CategoryInfo> _parseCategories(Object? value) {
    if (value is! List) return const [];
    return value
        .whereType<Map<String, dynamic>>()
        .map(CategoryInfo.fromJson)
        .where((CategoryInfo c) => c.key.isNotEmpty && c.name.isNotEmpty)
        .toList();
  }

  List<ContentItem> _parseItems(Object? value) {
    if (value is! List) return const [];
    final Set<String> ids = <String>{};
    final List<ContentItem> result = [];
    for (final Object? raw in value) {
      if (raw is! Map<String, dynamic>) continue;
      final ContentItem item = ContentItem.fromJson(raw);
      // 缺少必要字段的条目直接跳过，避免列表里出现点不开的空卡片。
      if (item.id.isEmpty || item.title.isEmpty || item.url.isEmpty) continue;
      if (!ids.add(item.id)) continue;
      result.add(item);
    }
    return result;
  }

  /// 按频道取全部内容。
  List<ContentItem> byCategory(String categoryKey) {
    return _items
        .where((ContentItem item) => item.category == categoryKey)
        .toList();
  }

  /// 频道 + 学习阶段 + 名称三条件筛选；level 传 null 表示全部阶段。
  List<ContentItem> filter({
    required String category,
    StudyLevel? level,
    String query = '',
  }) {
    return _items
        .where((ContentItem item) => item.category == category)
        .where((ContentItem item) => item.matchesLevel(level))
        .where((ContentItem item) => item.matchesQuery(query))
        .toList();
  }

  /// 亲子互动频道的内容（今日任务从这些条目里轮换）。
  List<ContentItem> get parentChildItems => byCategory(
    'parentchild',
  ).where((ContentItem i) => i.task != null).toList();

  /// 按自然日轮换今日亲子任务，同一天内保持不变。
  ContentItem? dailyTask({DateTime? now}) {
    final List<ContentItem> tasks = parentChildItems;
    if (tasks.isEmpty) return null;
    final DateTime time = now ?? DateTime.now();
    final int dayIndex = time.difference(DateTime(time.year)).inDays;
    return tasks[dayIndex % tasks.length];
  }

  ContentItem? byId(String id) {
    for (final ContentItem item in _items) {
      if (item.id == id) return item;
    }
    return null;
  }

  /// 每个频道的内容数量，家长中心展示清单概况时使用。
  Map<String, int> countByCategory() {
    final Map<String, int> counts = <String, int>{
      for (final CategoryInfo c in _categories) c.key: 0,
    };
    for (final ContentItem item in _items) {
      counts[item.category] = (counts[item.category] ?? 0) + 1;
    }
    return counts;
  }

  /// 各学习阶段的内容数量，用于阶段选择页展示「N 个内容」。
  /// 同一条内容可以同时计入多个阶段（例如佩奇适合幼儿园和 1–3 年级）。
  Map<String, int> countByLevel() {
    final Map<String, int> counts = <String, int>{
      for (final StudyLevel level in StudyLevel.all) level.key: 0,
    };
    for (final StudyLevel level in StudyLevel.all) {
      counts[level.key] = _items
          .where((ContentItem item) => item.matchesLevel(level))
          .length;
    }
    return counts;
  }
}
