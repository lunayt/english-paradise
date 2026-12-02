import 'dart:async';
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

/// 网页版内嵌播放器：用 B 站官方 iframe 播放器（player.bilibili.com）。
///
/// 和原生版的差别（浏览器限制，无法绕过）：
/// - 跨域 iframe 里的 DOM 读不到，所以没法像原生版那样注入脚本隐藏弹幕、
///   拦截内部跳转；改用 `danmaku=0`、`as_wide=1`、`hideCoverInfo=true`
///   这些官方参数达到同样效果；
/// - 用 `sandbox` 属性屏蔽弹窗与顶层跳转，避免孩子误点跳去 B 站 App；
/// - 拿不到加载进度，只用「加载中 / 加载完成」两个状态。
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

  /// 浏览器里跨域 iframe 拿不到进度，永远回调 0（播放页显示不确定进度条）。
  final ValueChanged<int>? onProgress;

  /// 加载失败时的提示文案，恢复时传 null。
  final ValueChanged<String?>? onError;

  @override
  State<EmbeddedVideo> createState() => EmbeddedVideoState();
}

class EmbeddedVideoState extends State<EmbeddedVideo> {
  /// 视图类型只注册一次（注册表没有注销接口，重复注册会把旧的
  /// State 永久留在注册表里，等于每次进播放页都漏一份）。同一时刻
  /// 只可能有一个播放页，所以用一个静态「当前实例」指针来对接工厂。
  static const String _viewType = 'bilibili-embed';
  static bool _factoryRegistered = false;
  static EmbeddedVideoState? _active;

  web.HTMLIFrameElement? _iframe;
  Timer? _timeout;

  /// 首帧迟迟不来时给出提示，避免一直转圈。
  static const Duration _loadTimeout = Duration(seconds: 25);

  @override
  void initState() {
    super.initState();
    _active = this;
    _registerFactory();
    _armTimeout();
  }

  static void _registerFactory() {
    if (_factoryRegistered) return;
    _factoryRegistered = true;
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int viewId) {
      final EmbeddedVideoState? state = _active;
      final web.HTMLIFrameElement iframe = state == null
          ? (web.HTMLIFrameElement()..src = 'about:blank')
          : state._createIframe(state.widget.url);
      if (state != null) {
        state._iframe = iframe;
        iframe.addEventListener(
          'load',
          ((web.Event event) => state._onLoaded()).toJS,
        );
      }
      return iframe;
    });
  }

  @override
  void dispose() {
    _timeout?.cancel();
    if (identical(_active, this)) _active = null;
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant EmbeddedVideo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _navigate(widget.url);
    }
  }

  void _onLoaded() {
    if (!mounted) return;
    _timeout?.cancel();
    widget.onError?.call(null);
    widget.onLoadingChanged?.call(false);
    widget.onProgress?.call(0);
  }

  web.HTMLIFrameElement _createIframe(String url) {
    final web.HTMLIFrameElement iframe = web.HTMLIFrameElement()
      ..src = url
      ..setAttribute('playsinline', '')
      // iOS 需要这两个属性才会行内播放，而不是被系统接管成全屏播放器。
      ..setAttribute('webkit-playsinline', '')
      ..setAttribute('allowfullscreen', 'true')
      ..setAttribute(
        'allow',
        'autoplay; fullscreen; encrypted-media; picture-in-picture',
      )
      // 禁掉弹窗与顶层跳转：孩子点「进入哔哩哔哩」也不会离开 App。
      ..setAttribute(
        'sandbox',
        'allow-scripts allow-same-origin allow-presentation',
      );
    iframe.style
      ..width = '100%'
      ..height = '100%'
      ..border = 'none'
      ..display = 'block'
      ..backgroundColor = '#111318';

    // load 事件在注册工厂时统一挂上（见 _registerFactory），这里不再重复挂。
    return iframe;
  }

  void _armTimeout() {
    _timeout?.cancel();
    _timeout = Timer(_loadTimeout, () {
      if (!mounted) return;
      widget.onLoadingChanged?.call(false);
      widget.onError?.call('播放器页面加载有点慢，可尝试刷新或换一个内容');
    });
  }

  void _navigate(String url) {
    widget.onLoadingChanged?.call(true);
    widget.onError?.call(null);
    final web.HTMLIFrameElement? iframe = _iframe;
    if (iframe == null) {
      // 视图还没建出来（极少见）：直接改地址，等 load 事件即可。
      return;
    }
    // 先置空再赋值，保证同一个地址也能重新加载。
    iframe.src = 'about:blank';
    iframe.src = url;
    _armTimeout();
  }

  /// 播放页的「刷新」按钮。
  void reload() => _navigate(widget.url);

  /// 让浏览器进入全屏（iPad 上是尽力而为；iPhone Safari 不支持时自动忽略）。
  /// 即使失败，播放页自己也会隐藏顶栏做沉浸式放大，不影响观看。
  Future<void> setBrowserFullscreen(bool on) async {
    final web.HTMLIFrameElement? iframe = _iframe;
    if (iframe == null) return;
    try {
      if (on) {
        await iframe.requestFullscreen().toDart;
      } else if (web.document.fullscreenElement != null) {
        await web.document.exitFullscreen().toDart;
      }
    } catch (_) {
      // 浏览器不支持 / 不是用户手势触发时忽略。
    }
  }

  @override
  Widget build(BuildContext context) {
    return HtmlElementView(viewType: _viewType);
  }
}
