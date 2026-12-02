import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'bilibili_resolver.dart';

/// 拉取到的 B 站视频信息，用于「新增内容」。
class BilibiliVideoMeta {
  const BilibiliVideoMeta({
    required this.bvid,
    required this.title,
    required this.cover,
    required this.duration,
    required this.episodes,
    required this.canonicalUrl,
  });

  final String bvid;
  final String title;
  final String? cover;
  final int duration;
  final int episodes;

  /// 规范化链接（含用户粘贴时指定的分 P）。
  final String canonicalUrl;
}

class BilibiliMetaException implements Exception {
  BilibiliMetaException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 短链 → BV 号 → B 站公开 view 接口，拿标题 / 封面 / 时长 / 分P 数。
class BilibiliMetadataService {
  BilibiliMetadataService({BilibiliResolver? resolver, http.Client? client})
    : _resolver = resolver,
      _client = client;

  static const String _userAgent = BilibiliResolver.desktopUserAgent;

  final BilibiliResolver? _resolver;
  final http.Client? _client;

  Future<BilibiliVideoMeta> fetch(String rawUrl) async {
    final ResolvedVideo resolved = await (_resolver ?? BilibiliResolver())
        .resolve(rawUrl);
    final http.Client client = _client ?? http.Client();
    try {
      final Uri api = Uri.parse(
        'https://api.bilibili.com/x/web-interface/view?bvid=${resolved.bvid}',
      );
      final http.Response response = await client
          .get(
            api,
            headers: const <String, String>{
              'User-Agent': _userAgent,
              'Referer': 'https://www.bilibili.com/',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) {
        throw BilibiliMetaException('拉取失败（HTTP ${response.statusCode}），请稍后重试');
      }

      final Object? decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw BilibiliMetaException('拉取失败，B 站返回数据异常');
      }
      final int code = (decoded['code'] as num?)?.toInt() ?? -1;
      if (code != 0) {
        final String message = decoded['message']?.toString() ?? '';
        if (code == -404 || code == 62002) {
          throw BilibiliMetaException('视频不存在或已下架');
        }
        if (code == -403) {
          throw BilibiliMetaException('视频不可见，可能被 UP 主设为私密');
        }
        throw BilibiliMetaException(
          message.isEmpty ? '拉取失败，请检查链接后重试' : '拉取失败：$message',
        );
      }

      final Object? rawData = decoded['data'];
      if (rawData is! Map<String, dynamic>) {
        throw BilibiliMetaException('拉取失败，没有读到视频信息');
      }

      final String title = _cleanTitle(rawData['title']?.toString() ?? '');
      final String? cover = _httpsOrNull(rawData['pic']?.toString());
      final int duration = (rawData['duration'] as num?)?.toInt() ?? 0;
      final int episodes = ((rawData['videos'] as num?)?.toInt() ?? 1)
          .clamp(1, 9999);
      final int page = resolved.page;
      final String canonicalUrl =
          'https://www.bilibili.com/video/${resolved.bvid}'
          '${page > 1 ? '?p=$page' : ''}';

      return BilibiliVideoMeta(
        bvid: resolved.bvid,
        title: title.isEmpty ? 'B 站视频 ${resolved.bvid}' : title,
        cover: cover,
        duration: duration,
        episodes: episodes,
        canonicalUrl: canonicalUrl,
      );
    } on TimeoutException {
      throw BilibiliMetaException('拉取超时，请检查网络后重试');
    } on BilibiliMetaException {
      rethrow;
    } on ResolveException {
      rethrow;
    } catch (_) {
      throw BilibiliMetaException('拉取失败，请检查链接或网络后重试');
    } finally {
      if (_client == null) client.close();
    }
  }

  static String _cleanTitle(String raw) {
    return raw
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static String? _httpsOrNull(String? raw) {
    final String value = (raw ?? '').trim();
    if (value.isEmpty) return null;
    return value.replaceFirst(RegExp(r'^http://'), 'https://');
  }
}
