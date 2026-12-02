import 'dart:convert';

import 'package:english_paradise/data/content_repository.dart';
import 'package:english_paradise/models/content_item.dart';
import 'package:english_paradise/models/study_level.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// 用内存里的 JSON 冒充 assets 清单，避免测试依赖真实资源打包。
class _FakeBundle extends CachingAssetBundle {
  _FakeBundle(this.json);

  final String json;

  @override
  Future<ByteData> load(String key) async {
    if (key != ContentRepository.manifestPath) {
      throw FlutterError('asset not found: $key');
    }
    final Uint8List bytes = Uint8List.fromList(utf8.encode(json));
    return ByteData.view(bytes.buffer);
  }
}

const String _manifestJson = '''
{
  "version": "test-1.0",
  "updated_at": "2026-11-27",
  "categories": [
    {"key": "song", "name": "儿歌", "icon": "music_note"},
    {"key": "animation", "name": "动画", "icon": "movie"},
    {"key": "parentchild", "name": "亲子互动", "icon": "family_restroom"}
  ],
  "items": [
    {"id": "s1", "title": "ABC Song", "category": "song", "grades": [1, 2], "stages": ["kindergarten"], "url": "https://b23.tv/a", "duration": 72},
    {"id": "s2", "title": "Hello Song", "category": "song", "grades": [1], "stages": ["enlightenment", "kindergarten"], "url": "https://b23.tv/b", "episodes": 12},
    {"id": "a1", "title": "Peppa 小猪佩奇", "category": "animation", "grades": [2, 3], "stages": ["kindergarten"], "url": "https://b23.tv/c"},
    {"id": "pc1", "title": "亲子跟读", "category": "parentchild", "grades": [1], "stages": ["enlightenment", "kindergarten"], "url": "https://b23.tv/d", "task": "跟读 3 句", "sentences": ["Hello!", "Good morning!"]},
    {"id": "bad1", "title": "没有链接的内容", "category": "song", "grades": [1], "url": ""},
    {"id": "s1", "title": "重复 id 应被跳过", "category": "song", "grades": [1], "url": "https://b23.tv/e"}
  ]
}
''';

void main() {
  group('ContentRepository', () {
    late ContentRepository repository;

    setUp(() async {
      repository = ContentRepository();
      await repository.load(bundle: _FakeBundle(_manifestJson));
    });

    test('加载清单并跳过非法 / 重复条目', () {
      expect(repository.items.length, 4);
      expect(repository.categories.length, 3);
      expect(repository.version, 'test-1.0');
      expect(repository.byId('a1')?.title, 'Peppa 小猪佩奇');
    });

    test('频道 + 学习阶段筛选（启蒙 / 幼儿园 / 年级）', () {
      expect(repository.filter(category: 'song').length, 2);
      expect(
        repository
            .filter(category: 'song', level: StudyLevel.fromGrade(1))
            .length,
        2,
      );
      expect(
        repository
            .filter(category: 'song', level: StudyLevel.fromGrade(3))
            .length,
        0,
      );
      expect(
        repository
            .filter(category: 'animation', level: StudyLevel.fromGrade(3))
            .length,
        1,
      );
      expect(
        repository
            .filter(category: 'song', level: StudyLevel.kindergarten)
            .length,
        2,
      );
      expect(
        repository
            .filter(category: 'song', level: StudyLevel.enlightenment)
            .length,
        1,
      );
      expect(
        repository
            .filter(category: 'animation', level: StudyLevel.kindergarten)
            .length,
        1,
      );
    });

    test('名称模糊搜索忽略大小写', () {
      expect(repository.filter(category: 'song', query: 'abc').length, 1);
      expect(repository.filter(category: 'song', query: 'HELLO').length, 1);
      expect(repository.filter(category: 'song', query: '不存在').length, 0);
      expect(repository.filter(category: 'song', query: '  ').length, 2);
    });

    test('组合筛选：频道 + 阶段 + 关键词', () {
      expect(
        repository
            .filter(
              category: 'song',
              level: StudyLevel.kindergarten,
              query: 'hello',
            )
            .length,
        1,
      );
    });

    test('按阶段 / 频道统计数量', () {
      final Map<String, int> byLevel = repository.countByLevel();
      expect(byLevel[StudyLevel.enlightenment.key], 2);
      expect(byLevel[StudyLevel.kindergarten.key], 4);
      expect(byLevel[StudyLevel.grade1.key], 3);
      expect(byLevel[StudyLevel.grade2.key], 2);
      expect(byLevel[StudyLevel.grade3.key], 1);
      expect(byLevel[StudyLevel.grade5.key], 0);

      final Map<String, int> byCategory = repository.countByCategory();
      expect(byCategory['song'], 2);
      expect(byCategory['animation'], 1);
      expect(byCategory['parentchild'], 1);
      expect(byCategory['textbook'], 0);
    });

    test('今日亲子任务来自 parentchild 且带 task', () {
      final ContentItem? task = repository.dailyTask(
        now: DateTime(2026, 11, 27),
      );
      expect(task, isNotNull);
      expect(task!.category, 'parentchild');
      expect(task.task, isNotNull);
      expect(task.sentences, isNotEmpty);
    });

    test('隐藏内置内容后从列表与统计中消失，恢复后回来', () {
      // 通过测试钩子注入隐藏集合，避免单元测试依赖 sqflite。
      repository.debugSetHiddenIds(<String>{'a1'});
      expect(repository.isHidden('a1'), isTrue);
      expect(repository.hiddenCount, 1);
      expect(repository.items.length, 3);
      expect(repository.byId('a1'), isNull);
      expect(repository.byCategory('animation'), isEmpty);
      expect(repository.countByCategory()['animation'], 0);
      expect(
        repository.countByLevel()[StudyLevel.grade3.key],
        0,
        reason: 'grade3 只有这条动画内容，隐藏后应为 0',
      );
      // 管理面板仍然能看到这条内置内容，供恢复使用。
      final List<ContentItem> builtIn = repository.builtInByCategory(
        'animation',
      );
      expect(builtIn.length, 1);
      expect(builtIn.first.id, 'a1');

      repository.debugSetHiddenIds(<String>{});
      expect(repository.isHidden('a1'), isFalse);
      expect(repository.byId('a1')?.title, 'Peppa 小猪佩奇');
      expect(repository.countByCategory()['animation'], 1);
    });

    test('隐藏亲子任务后 dailyTask 不再轮换到它', () {
      expect(repository.dailyTask(now: DateTime(2026, 11, 27)), isNotNull);
      repository.debugSetHiddenIds(<String>{'pc1'});
      expect(repository.parentChildItems, isEmpty);
      expect(repository.dailyTask(now: DateTime(2026, 11, 27)), isNull);
    });

    test('清单缺少 categories 时抛出友好异常', () async {
      final ContentRepository broken = ContentRepository();
      await expectLater(
        broken.load(bundle: _FakeBundle('{"items": []}')),
        throwsA(isA<ManifestException>()),
      );
    });

    test('非法 JSON 抛出 ManifestException', () async {
      final ContentRepository broken = ContentRepository();
      await expectLater(
        broken.load(bundle: _FakeBundle('{not json')),
        throwsA(isA<ManifestException>()),
      );
    });
  });

  group('ContentItem', () {
    test('时长 / 集数标签', () {
      const ContentItem item = ContentItem(
        id: 'x',
        title: 't',
        category: 'song',
        grades: [1],
        url: 'u',
        duration: 72,
      );
      expect(item.durationLabel, '1 分钟');
      expect(item.gradeLabel, '1 年级');
    });

    test('多 P 内容优先显示集数', () {
      const ContentItem item = ContentItem(
        id: 'x',
        title: 't',
        category: 'animation',
        grades: [1, 2, 3],
        url: 'u',
        duration: 9000,
        episodes: 54,
      );
      expect(item.durationLabel, '54 集');
      expect(item.gradeLabel, '1-3 年级');
    });

    test('非连续年级标签', () {
      const ContentItem item = ContentItem(
        id: 'x',
        title: 't',
        category: 'song',
        grades: [1, 3],
        url: 'u',
      );
      expect(item.gradeLabel, '1、3 年级');
    });

    test('学前阶段匹配与徽标', () {
      const ContentItem item = ContentItem(
        id: 'x',
        title: 't',
        category: 'song',
        grades: [1, 2],
        stages: ['kindergarten'],
        url: 'u',
      );
      expect(item.matchesLevel(StudyLevel.kindergarten), isTrue);
      expect(item.matchesLevel(StudyLevel.enlightenment), isFalse);
      expect(item.matchesLevel(StudyLevel.fromGrade(2)), isTrue);
      expect(item.matchesLevel(null), isTrue);
      expect(item.levelBadgeLabel, '幼儿园');
      expect(item.primaryLevel.key, StudyLevel.kindergarten.key);
    });

    test('兼容字符串形式的字段', () {
      final ContentItem item = ContentItem.fromJson(<String, dynamic>{
        'id': 'x',
        'title': 't',
        'category': 'song',
        'grades': <dynamic>['1', 2, 9],
        'url': 'https://b23.tv/x',
        'cover': '',
        'duration': '120',
        'stages': <dynamic>['kindergarten', 'unknown_stage'],
        'tags': <dynamic>['a', ''],
      });
      expect(item.stages, <String>['kindergarten']);
      expect(item.grades, <int>[1, 2]);
      expect(item.duration, 120);
      expect(item.cover, isNull);
      expect(item.durationLabel, '2 分钟');
    });
  });
}
