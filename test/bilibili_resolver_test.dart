import 'package:english_paradise/services/bilibili_resolver.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('BV 号提取', () {
    test('从完整视频链接提取', () {
      expect(
        BilibiliResolver.extractBvid(
          'https://www.bilibili.com/video/BV18S421A7Hx/?spm_id_from=333',
        ),
        'BV18S421A7Hx',
      );
    });

    test('从播放器链接提取', () {
      expect(
        BilibiliResolver.extractBvid(
          'https://player.bilibili.com/player.html?bvid=BV18S421A7Hx&page=1',
        ),
        'BV18S421A7Hx',
      );
    });

    test('没有 BV 号时返回 null', () {
      expect(BilibiliResolver.extractBvid('https://b23.tv/TNBe0K7'), isNull);
      expect(BilibiliResolver.extractBvid(''), isNull);
    });
  });

  group('播放器地址拼装', () {
    test('PRD 示例地址', () {
      expect(
        BilibiliResolver.buildEmbedUrl('BV18S421A7Hx'),
        'https://player.bilibili.com/player.html'
        '?bvid=BV18S421A7Hx&page=1&high_quality=1&autoplay=0'
        '&danmaku=0&as_wide=1&hideCoverInfo=true',
      );
    });

    test('page 参数生效且非法值回落为 1', () {
      expect(
        BilibiliResolver.buildEmbedUrl('BV18S421A7Hx', page: 3),
        contains('page=3'),
      );
      expect(
        BilibiliResolver.buildEmbedUrl('BV18S421A7Hx', page: 0),
        contains('page=1'),
      );
    });
  });

  group('短链解析', () {
    test('跟随 302 重定向并解析出 BV 号', () async {
      final MockClient client = MockClient((http.Request request) async {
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

      final ResolvedVideo video = await BilibiliResolver(
        client: client,
      ).resolve('https://b23.tv/TNBe0K7');

      expect(video.bvid, 'BV1yW411b7jB');
      expect(video.page, 2);
      expect(video.embedUrl, contains('page=2'));
      expect(video.sourceUrl, 'https://b23.tv/TNBe0K7');
    });

    test('重定向后地址里没有 BV 号时，从页面 HTML 兜底提取', () async {
      final MockClient client = MockClient((http.Request request) async {
        if (request.url.host == 'b23.tv') {
          return http.Response(
            '',
            302,
            headers: <String, String>{
              'location': 'https://www.bilibili.com/video/abc',
            },
          );
        }
        return http.Response(
          '<html><head><link rel="canonical" href="//www.bilibili.com/video/BV18S421A7Hx"></head></html>',
          200,
        );
      });

      final ResolvedVideo video = await BilibiliResolver(
        client: client,
      ).resolve('https://b23.tv/TNBe0K7');
      expect(video.bvid, 'BV18S421A7Hx');
    });

    test('非 B 站链接直接报友好错误', () async {
      await expectLater(
        BilibiliResolver().resolve('https://example.com/video/1'),
        throwsA(isA<ResolveException>()),
      );
    });

    test('空链接报友好错误', () async {
      await expectLater(
        BilibiliResolver().resolve('  '),
        throwsA(isA<ResolveException>()),
      );
    });

    test('完整 BV 地址无需请求网络', () async {
      final MockClient client = MockClient((http.Request request) async {
        fail('不应发起网络请求');
      });
      final ResolvedVideo video = await BilibiliResolver(
        client: client,
      ).resolve('https://www.bilibili.com/video/BV18S421A7Hx?p=5');
      expect(video.page, 5);
      expect(video.embedUrl, contains('bvid=BV18S421A7Hx'));
    });
  });
}
