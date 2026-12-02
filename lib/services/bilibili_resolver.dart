import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// 解析结果：BV 号 + B 站官方嵌入播放器地址。
class ResolvedVideo {
  const ResolvedVideo({
    required this.bvid,
    required this.embedUrl,
    required this.sourceUrl,
    required this.page,
  });

  final String bvid;
  final String embedUrl;
  final String sourceUrl;
  final int page;
}

/// 解析失败时携带给用户看的中文提示。
class ResolveException implements Exception {
  ResolveException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// B 站链接解析：短链 → 跟随重定向 → 提取 BV 号 → 拼接官方嵌入播放器地址。
///
/// 全程只读公开页面，不下载视频文件；播放交给 B 站官方 player iframe。
class BilibiliResolver {
  BilibiliResolver({http.Client? client}) : _client = client;

  /// 桌面版 UA：规避部分页面「请用 App 打开」的限制。
  static const String desktopUserAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36';

  static final RegExp _bvidRegExp = RegExp(r'BV[0-9A-Za-z]{10}');

  final http.Client? _client;
  http.Client? _ownedClient;

  /// 从任意文本中提取 BV 号，找不到返回 null。
  static String? extractBvid(String text) {
    final RegExpMatch? match = _bvidRegExp.firstMatch(text);
    return match?.group(0);
  }

  /// 拼装 B 站官方嵌入播放器地址（PRD 4.2 步骤 3）。
  static String buildEmbedUrl(String bvid, {int page = 1}) {
    final int safePage = page < 1 ? 1 : page;
    // danmaku=0 关闭弹幕；as_wide=1 宽屏铺满并隐藏「进入哔哩哔哩」入口；
    // hideCoverInfo 去掉封面信息覆盖层，让播放窗口尽量大。
    return 'https://player.bilibili.com/player.html'
        '?bvid=$bvid&page=$safePage&high_quality=1&autoplay=0'
        '&danmaku=0&as_wide=1&hideCoverInfo=true';
  }

  static bool _isBilibiliHost(String host) {
    final String h = host.toLowerCase();
    return h == 'b23.tv' ||
        h.endsWith('.b23.tv') ||
        h == 'bilibili.com' ||
        h.endsWith('.bilibili.com');
  }

  static int _pageOf(Uri uri) {
    final int page = int.tryParse(uri.queryParameters['p'] ?? '') ?? 1;
    return page < 1 ? 1 : page;
  }

  /// 解析入口：支持 b23.tv 短链、bilibili.com 完整链接、已含 BV 号的文本。
  Future<ResolvedVideo> resolve(String rawUrl) async {
    final String input = rawUrl.trim();
    if (input.isEmpty) {
      throw ResolveException('内容链接是空的，请检查内容清单');
    }

    // 已经是 BV 号或完整视频地址时，无需联网，直接生成播放器地址。
    final String? directBvid = extractBvid(input);
    if (directBvid != null) {
      final Uri? directUri = Uri.tryParse(input);
      final int page = directUri != null ? _pageOf(directUri) : 1;
      return ResolvedVideo(
        bvid: directBvid,
        embedUrl: buildEmbedUrl(directBvid, page: page),
        sourceUrl: input,
        page: page,
      );
    }

    final Uri? uri = Uri.tryParse(input);
    if (uri == null ||
        !uri.hasScheme ||
        !(uri.isScheme('http') || uri.isScheme('https'))) {
      throw ResolveException('链接格式不正确，请粘贴 B 站视频链接');
    }
    if (!_isBilibiliHost(uri.host)) {
      throw ResolveException('目前只支持 B 站链接哦');
    }

    final http.Client client = _client ?? _getOwnedClient();
    try {
      Uri current = uri;
      String body = '';

      // 最多跟随 6 次重定向，手动处理便于拿到每一跳的 Location。
      for (int hop = 0; hop < 6; hop++) {
        final String? bvidInUrl = extractBvid(current.toString());
        if (bvidInUrl != null) {
          return ResolvedVideo(
            bvid: bvidInUrl,
            embedUrl: buildEmbedUrl(bvidInUrl, page: _pageOf(current)),
            sourceUrl: input,
            page: _pageOf(current),
          );
        }

        final http.Request request = http.Request('GET', current)
          ..followRedirects = false
          ..headers['User-Agent'] = desktopUserAgent
          ..headers['Referer'] = 'https://www.bilibili.com/';
        final http.StreamedResponse response = await client
            .send(request)
            .timeout(const Duration(seconds: 15));

        // 真实网络下 IOClient 会正确标记 isRedirect；这里再按状态码 +
        // Location 兜底，兼容部分自定义 Client 不填 isRedirect 的情况。
        final String? location = response.headers['location'];
        final bool isRedirect =
            response.isRedirect ||
            (response.statusCode >= 300 &&
                response.statusCode < 400 &&
                location != null &&
                location.isNotEmpty);
        if (isRedirect) {
          await response.stream.drain<void>();
          if (location == null || location.isEmpty) break;
          current = current.resolve(location);
          continue;
        }

        if (response.statusCode >= 400) {
          await response.stream.drain<void>();
          throw ResolveException('视频页面打不开（HTTP ${response.statusCode}），请稍后重试');
        }

        body = await response.stream.bytesToString();
        break;
      }

      // 兜底：最终地址和页面 HTML 里再找一次 BV 号。
      final String? bvid = extractBvid(current.toString()) ?? extractBvid(body);
      if (bvid == null) {
        // 页面里偶尔会以 JSON 转义形式出现，如 BV1xx...；这里再宽松扫描一次。
        final String decoded = _tryDecodeBody(body);
        final String? fallback = decoded == body ? null : extractBvid(decoded);
        if (fallback == null) {
          throw ResolveException('没有识别到视频编号，请确认链接是 B 站视频');
        }
        return ResolvedVideo(
          bvid: fallback,
          embedUrl: buildEmbedUrl(fallback),
          sourceUrl: input,
          page: 1,
        );
      }

      return ResolvedVideo(
        bvid: bvid,
        embedUrl: buildEmbedUrl(bvid, page: _pageOf(current)),
        sourceUrl: input,
        page: _pageOf(current),
      );
    } on TimeoutException {
      throw ResolveException('网络有点慢，请检查网络后重试');
    } on ResolveException {
      rethrow;
    } catch (_) {
      throw ResolveException('短链解析失败，请检查网络后重试');
    } finally {
      if (_client == null) {
        _ownedClient?.close();
        _ownedClient = null;
      }
    }
  }

  http.Client _getOwnedClient() => _ownedClient ??= http.Client();

  String _tryDecodeBody(String body) {
    try {
      return jsonDecode(body).toString();
    } catch (_) {
      return body;
    }
  }
}
