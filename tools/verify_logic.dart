// ignore_for_file: avoid_print
// 纯 Dart 逻辑自检脚本（不依赖 flutter_tester，可在 Windows 上直接运行）：
//   dart run tools/verify_logic.dart
// 覆盖：时间格式化、学习阶段、时长标签、BV 号解析、短链真实解析、清单阶段覆盖。
import 'dart:convert';
import 'dart:io';

import 'package:english_paradise/models/content_item.dart';
import 'package:english_paradise/models/study_level.dart';
import 'package:english_paradise/services/bilibili_resolver.dart';
import 'package:english_paradise/utils/formatters.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

int _passed = 0;
int _failed = 0;

void check(String name, bool condition, [Object? detail]) {
  if (condition) {
    _passed++;
    print('  ✓ $name');
  } else {
    _failed++;
    print('  ✗ $name ${detail ?? ''}');
  }
}

void expect(String name, Object? actual, Object? expected) {
  check(name, actual == expected, 'expected=$expected actual=$actual');
}

Future<void> main() async {
  print('\n[1] 时间与文案格式化');
  expect('formatClock(0)', formatClock(0), '00:00');
  expect('formatClock(65)', formatClock(65), '01:05');
  expect('formatClock(3725)', formatClock(3725), '1:02:05');
  expect('formatMinutes(125)', formatMinutes(125), '2 分钟');
  expect('formatMinutes(30)', formatMinutes(30), '不到 1 分钟');
  expect('formatDurationDetail(193)', formatDurationDetail(193), '3 分 13 秒');
  expect('dateKey 补零', dateKey(DateTime(2026, 1, 5)), '2026-01-05');
  expect(
    'startOfWeek 周一',
    startOfWeek(DateTime(2026, 11, 27, 15)),
    DateTime(2026, 11, 23),
  );
  expect('weekdayShort 周五', weekdayShort(DateTime(2026, 11, 27)), '五');
  expect('gradeText(3)', gradeText(3), '三年级');
  expect('categoryName(parentchild)', categoryName('parentchild'), '亲子互动');

  print('\n[2] 内容条目标签与容错');
  const ContentItem item = ContentItem(
    id: 'x',
    title: 'ABC Song',
    category: 'song',
    grades: [1, 2, 3],
    stages: ['kindergarten'],
    url: 'u',
    duration: 72,
    episodes: 1,
  );
  expect('时长标签', item.durationLabel, '1 分钟');
  expect('年级标签', item.gradeLabel, '1-3 年级');
  expect('标题大小写搜索', item.matchesQuery('abc'), true);
  expect('年级匹配', item.matchesGrade(2), true);
  expect('年级不匹配', item.matchesGrade(4), false);
  expect('阶段数量', StudyLevel.all.length, 7);
  expect('阶段 key 映射', StudyLevel.byKey('kindergarten')?.label, '幼儿园');
  expect('旧年级映射', StudyLevel.fromGrade(3).label, '三年级');
  expect('幼儿园阶段匹配', item.matchesLevel(StudyLevel.kindergarten), true);
  expect('启蒙阶段不匹配', item.matchesLevel(StudyLevel.enlightenment), false);
  expect('阶段徽标', item.levelBadgeLabel, '幼儿园');
  expect('主阶段', item.primaryLevel.key, 'kindergarten');
  final ContentItem parsed = ContentItem.fromJson(<String, dynamic>{
    'id': 'y',
    'title': 't',
    'category': 'song',
    'grades': <dynamic>['1', 2, 9],
    'url': 'https://b23.tv/x',
    'duration': '120',
    'stages': <dynamic>['kindergarten', 'unknown_stage'],
    'cover': '',
  });
  expect('字符串年级转 int', parsed.grades.join(','), '1,2');
  expect('字符串时长转 int', parsed.duration, 120);
  expect('空封面转 null', parsed.cover, null);
  const ContentItem custom = ContentItem(
    id: 'custom_animation_bv18s421a7hx',
    title: '家长添加的动画',
    category: 'animation',
    grades: [],
    stages: [],
    url: 'https://www.bilibili.com/video/BV18S421A7Hx',
  );
  expect('自定义内容标记', custom.isCustom, true);
  expect('自定义内容全阶段可见', custom.matchesLevel(StudyLevel.grade5), true);
  expect('自定义内容徽标', custom.levelBadgeLabel, '全阶段');
  expect('未知阶段被忽略', parsed.stages.join(','), 'kindergarten');

  print('\n[3] BV 号与播放器地址');
  expect(
    '从完整链接提取 BV',
    BilibiliResolver.extractBvid(
      'https://www.bilibili.com/video/BV18S421A7Hx/?p=1',
    ),
    'BV18S421A7Hx',
  );
  expect(
    '从播放器地址提取 BV',
    BilibiliResolver.extractBvid(
      'https://player.bilibili.com/player.html?bvid=BV18S421A7Hx&page=1',
    ),
    'BV18S421A7Hx',
  );
  expect(
    '短链无 BV',
    BilibiliResolver.extractBvid('https://b23.tv/TNBe0K7'),
    null,
  );
  expect(
    '播放器地址拼装',
    BilibiliResolver.buildEmbedUrl('BV18S421A7Hx'),
    'https://player.bilibili.com/player.html?bvid=BV18S421A7Hx&page=1&high_quality=1&autoplay=0&danmaku=0&as_wide=1&hideCoverInfo=true',
  );

  print('\n[4] 短链重定向（Mock）');
  final MockClient mock = MockClient((http.Request request) async {
    if (request.url.host == 'b23.tv') {
      return http.Response(
        '',
        302,
        headers: <String, String>{
          'location': 'https://www.bilibili.com/video/BV1yW411b7jB/?p=2',
        },
      );
    }
    return http.Response('<html></html>', 200);
  });
  final ResolvedVideo mocked = await BilibiliResolver(
    client: mock,
  ).resolve('https://b23.tv/TNBe0K7');
  expect('Mock 解析 BVID', mocked.bvid, 'BV1yW411b7jB');
  expect('Mock 解析 page', mocked.page, 2);
  check('Mock 播放器地址含 page=2', mocked.embedUrl.contains('page=2'));

  print('\n[5] 真实短链解析（需要联网）');
  try {
    final ResolvedVideo real = await BilibiliResolver()
        .resolve('https://b23.tv/TNBe0K7')
        .timeout(const Duration(seconds: 30));
    print('    BVID = ${real.bvid}');
    print('    embed = ${real.embedUrl}');
    check('解析出 PRD 期望的 BV18S421A7Hx', real.bvid == 'BV18S421A7Hx', real.bvid);
    check(
      '生成官方嵌入播放器地址',
      real.embedUrl.contains(
        'player.bilibili.com/player.html?bvid=BV18S421A7Hx',
      ),
    );
  } catch (error) {
    _failed++;
    print('  ✗ 真实短链解析失败: $error');
  }

  print('\n[6] 内容清单阶段覆盖');
  try {
    final String raw = await File(
      'assets/data/content_manifest.json',
    ).readAsString();
    final Map<String, dynamic> manifest =
        jsonDecode(raw) as Map<String, dynamic>;
    final List<ContentItem> items = (manifest['items'] as List<dynamic>)
        .whereType<Map<String, dynamic>>()
        .map(ContentItem.fromJson)
        .toList();
    check('清单至少 39 条内容', items.length >= 39, items.length);
    check('全部链接为 https', items.every((i) => i.url.startsWith('https://')));
    check(
      '每条内容都有阶段或年级',
      items.every((i) => i.stages.isNotEmpty || i.grades.isNotEmpty),
    );
    for (final StudyLevel level in StudyLevel.all) {
      final int count = items.where((i) => i.matchesLevel(level)).length;
      check('${level.label}阶段有内容（$count 条）', count > 0);
    }
  } catch (error) {
    _failed++;
    print('  ✗ 清单读取失败: $error');
  }

  print('\n结果: $_passed 通过, $_failed 失败');
  if (_failed > 0) {
    throw StateError('逻辑自检未通过');
  }
}
