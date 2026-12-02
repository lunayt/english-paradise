/// 跟读录音的存储入口（按平台自动选择实现）。
///
/// - 手机 / 平板原生版：录音写进 App 私有目录的文件，见 `recording_store_io.dart`；
/// - 网页版：浏览器 MediaRecorder 产出 Blob，存进 IndexedDB，
///   见 `recording_store_web.dart`。
///
/// 两个实现对外 API 一致，亲子互动页不再直接依赖 dart:io / 权限插件。
library;

export 'recording_store_io.dart'
    if (dart.library.js_interop) 'recording_store_web.dart';
