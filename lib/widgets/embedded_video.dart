/// 内嵌播放器入口（按平台自动选择实现）。
///
/// - 原生版：`webview_flutter` 加载 B 站官方播放器页面，可注入脚本隐藏弹幕、
///   拦截跳转，见 `embedded_video_io.dart`；
/// - 网页版：浏览器里没有 WebView，改用 B 站官方 iframe 播放器
///   （`player.bilibili.com`），见 `embedded_video_web.dart`。
///
/// 两边都提供同一个 `EmbeddedVideo` 组件与 `EmbeddedVideoState` 控制接口，
/// 播放页只关心「加载地址 / 加载中 / 出错 / 刷新 / 全屏」。
library;

export 'embedded_video_io.dart'
    if (dart.library.js_interop) 'embedded_video_web.dart';
