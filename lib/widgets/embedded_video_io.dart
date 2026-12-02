import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

import '../services/bilibili_resolver.dart';

/// 原生版内嵌播放器：WebView 加载 B 站播放器页面。
///
/// 体验设定（与 V1 一致）：
/// - 关闭弹幕、隐藏「进入哔哩哔哩」入口、拦截所有跳去 B 站站点的链接；
/// - 单击只唤出控制条、双击暂停/播放；
/// - 加载进度上报给播放页的进度条。
class EmbeddedVideo extends StatefulWidget {
  const EmbeddedVideo({
    super.key,
    required this.url,
    this.onLoadingChanged,
    this.onProgress,
    this.onError,
  });

  /// B 站官方嵌入播放器地址。
  final String url;

  /// 加载状态变化（true = 正在加载）。
  final ValueChanged<bool>? onLoadingChanged;

  /// 加载进度 0–100，拿不到时为 null。
  final ValueChanged<int>? onProgress;

  /// 主文档加载失败时的提示文案，恢复时传 null。
  final ValueChanged<String?>? onError;

  @override
  State<EmbeddedVideo> createState() => EmbeddedVideoState();
}

class EmbeddedVideoState extends State<EmbeddedVideo> {
  WebViewController? _controller;
  int _progress = 0;

  @override
  void initState() {
    super.initState();
    _init(widget.url);
  }

  @override
  void didUpdateWidget(covariant EmbeddedVideo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _load(widget.url);
    }
  }

  /// 重新加载当前地址（播放页的「刷新」按钮）。
  void reload() {
    final WebViewController? controller = _controller;
    if (controller == null) {
      _init(widget.url);
      return;
    }
    widget.onLoadingChanged?.call(true);
    widget.onError?.call(null);
    controller.reload();
  }

  /// 原生端用系统 API 切横屏，这里不需要额外处理。
  Future<void> setBrowserFullscreen(bool on) async {}

  Future<void> _init(String url) async {
    final WebViewController controller = _createController();
    await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
    await controller.setUserAgent(BilibiliResolver.desktopUserAgent);
    await controller.setBackgroundColor(const Color(0xFF111318));
    await controller.setNavigationDelegate(
      NavigationDelegate(
        onProgress: (int value) {
          _progress = value;
          widget.onProgress?.call(value);
        },
        onPageStarted: (_) {
          widget.onError?.call(null);
          widget.onLoadingChanged?.call(true);
        },
        onPageFinished: (_) {
          widget.onLoadingChanged?.call(false);
          _hardenPlayerPage(controller);
        },
        onNavigationRequest: _handleNavigation,
        onWebResourceError: (WebResourceError error) {
          // 只有主文档失败才提示；广告、字幕等子资源失败不影响播放。
          if (error.isForMainFrame == true) {
            widget.onLoadingChanged?.call(false);
            widget.onError?.call('播放器页面加载失败，可尝试刷新');
          }
        },
      ),
    );
    // Android 允许不依赖用户手势初始化媒体，减少「点播放没反应」。
    if (controller.platform is AndroidWebViewController) {
      try {
        await (controller.platform as AndroidWebViewController)
            .setMediaPlaybackRequiresUserGesture(false);
      } catch (_) {
        // 老版本插件不支持该方法时忽略，不影响正常播放。
      }
    }
    if (!mounted) return;
    setState(() => _controller = controller);
    await _load(url);
  }

  Future<void> _load(String url) async {
    final WebViewController? controller = _controller;
    if (controller == null) return;
    widget.onLoadingChanged?.call(true);
    try {
      await controller.loadRequest(Uri.parse(url));
    } catch (_) {
      widget.onLoadingChanged?.call(false);
      widget.onError?.call('切换集数失败，请重试');
    }
  }

  WebViewController _createController() {
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      // iOS 必须允许行内播放，否则 B 站播放器会被系统接管成全屏黑屏。
      return WebViewController.fromPlatformCreationParams(
        WebKitWebViewControllerCreationParams(allowsInlineMediaPlayback: true),
      );
    }
    return WebViewController();
  }

  /// 只允许播放器自身留在主框架；播放器里所有跳去 B 站站点 / App 的链接全部拦截。
  NavigationDecision _handleNavigation(NavigationRequest request) {
    if (!request.isMainFrame) return NavigationDecision.navigate;
    final Uri? uri = Uri.tryParse(request.url);
    if (uri != null && uri.host == 'player.bilibili.com') {
      return NavigationDecision.navigate;
    }
    return NavigationDecision.prevent;
  }

  /// 隐藏「进入哔哩哔哩」入口与弹幕层，并兜底关闭 window.open。
  Future<void> _hardenPlayerPage(WebViewController controller) async {
    try {
      await controller.runJavaScript('''
        (function() {
          var id = '__english_paradise_guard__';
          if (!document.getElementById(id)) {
            var style = document.createElement('style');
            style.id = id;
            style.innerHTML = '.bpx-player-enter-button, .bpx-player-dm-wrap, .bpx-player-danmaku { display: none !important; }';
            (document.head || document.documentElement).appendChild(style);
          }
          window.open = function() { return null; };
          if (!window.__englishParadiseTapGuard) {
            window.__englishParadiseTapGuard = true;
            var lastTap = 0;
            var lastToggle = 0;
            var controlSelector = '.bpx-player-control-entity, .bpx-player-play-pause-button, .bpx-player-top, .bpx-player-ending-panel, .bpx-player-quality-bubble, .bpx-player-enter-button, a, button';
            var isControl = function(el) {
              return !!(el && el.closest && el.closest(controlSelector));
            };
            var inVideo = function(el) {
              return !!(el && el.closest && el.closest('.bpx-player-video-area'));
            };
            var showControls = function() {
              var area = document.querySelector('.bpx-player-video-area');
              if (area) {
                area.dispatchEvent(new MouseEvent('mousemove', { bubbles: true, clientX: 10, clientY: 10 }));
              }
            };
            var togglePlay = function() {
              var now = Date.now();
              if (now - lastToggle < 450) return;
              lastToggle = now;
              var p = window.player;
              if (p) {
                if (p.isPaused()) { p.play(); } else { p.pause(); }
              }
              showControls();
            };
            window.addEventListener('click', function(e) {
              if (isControl(e.target) || !inVideo(e.target)) return;
              e.preventDefault();
              e.stopPropagation();
              e.stopImmediatePropagation();
              var now = Date.now();
              if (e.detail >= 2 || now - lastTap < 350) {
                lastTap = 0;
                togglePlay();
              } else {
                lastTap = now;
                showControls();
              }
            }, true);
            window.addEventListener('dblclick', function(e) {
              if (isControl(e.target) || !inVideo(e.target)) return;
              e.preventDefault();
              e.stopPropagation();
              e.stopImmediatePropagation();
              togglePlay();
            }, true);
          }
        })();
      ''');
    } catch (_) {
      // 页面结构变化时忽略，导航拦截仍然生效。
    }
  }

  @override
  Widget build(BuildContext context) {
    final WebViewController? controller = _controller;
    if (controller == null) {
      return const SizedBox.expand();
    }
    return Stack(
      children: [
        WebViewWidget(controller: controller),
        if (_progress > 0 && _progress < 100)
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: LinearProgressIndicator(
              value: _progress / 100,
              minHeight: 3,
              backgroundColor: Colors.transparent,
            ),
          ),
      ],
    );
  }
}
