import 'dart:convert';

import 'package:english_paradise/services/bilibili_metadata.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('BilibiliMetadataService', () {
    test('解析标题 / 封面 / 分P / 规范链接', () async {
      final MockClient client = MockClient((http.Request request) async {
        expect(request.url.host, 'api.bilibili.com');
        expect(request.url.queryParameters['bvid'], 'BV18S421A7Hx');
        final String body = jsonEncode(<String, Object?>{
          'code': 0,
          'message': '0',
          'data': <String, Object?>{
            'title': '  蓝色小考拉  Penelope  ',
            'pic': 'http://i0.hdslb.com/bfs/archive/test.jpg',
            'duration': 300,
            'videos': 54,
          },
        });
        return http.Response.bytes(
          utf8.encode(body),
          200,
          headers: <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      });

      final meta = await BilibiliMetadataService(
        client: client,
      ).fetch('https://www.bilibili.com/video/BV18S421A7Hx');

      expect(meta.bvid, 'BV18S421A7Hx');
      expect(meta.title, '蓝色小考拉 Penelope');
      expect(meta.cover, 'https://i0.hdslb.com/bfs/archive/test.jpg');
      expect(meta.duration, 300);
      expect(meta.episodes, 54);
      expect(meta.canonicalUrl, 'https://www.bilibili.com/video/BV18S421A7Hx');
    });

    test('B 站返回错误码时给出中文提示', () async {
      final MockClient client = MockClient((http.Request request) async {
        final String body = jsonEncode(<String, Object?>{
          'code': -404,
          'message': '啥都木有',
        });
        return http.Response.bytes(utf8.encode(body), 200);
      });

      await expectLater(
        BilibiliMetadataService(
          client: client,
        ).fetch('https://www.bilibili.com/video/BV18S421A7Hx'),
        throwsA(isA<BilibiliMetaException>()),
      );
    });
  });
}
