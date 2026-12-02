import 'dart:async';
import 'dart:js_interop';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:web/web.dart' as web;

import 'web_audio_store.dart';

/// 麦克风授权状态（与具体平台的权限模型解耦，页面只认这三个值）。
enum MicPermissionState { granted, denied, permanentlyDenied }

/// 网页版录音存储：浏览器 MediaRecorder 产出 Blob，
/// 我们把 Blob 存进 IndexedDB，数据库里只保存 `idb:<key>` 这样的引用。
///
/// 注意：浏览器只能给出「本次会话有效」的 blob: 临时地址，
/// 刷新页面就失效，所以必须落库，播放时再取出来重新生成地址。
class RecordingStore {
  RecordingStore._();

  static final RecordingStore instance = RecordingStore._();

  static const String _prefix = 'idb:';

  /// 录音的稳定引用前缀，页面只做字符串透传，不解析。
  static String keyOf(String ref) {
    return ref.startsWith(_prefix) ? ref.substring(_prefix.length) : ref;
  }

  /// Web 端录音由浏览器直接产出 Blob，不需要预先指定文件路径。
  Future<String> newTarget() async => '';

  /// 把 MediaRecorder 给出的临时地址转成可长期保存的引用。
  Future<String?> persist(String raw) async {
    if (raw.isEmpty) return null;
    try {
      final web.Response response = await web.window.fetch(raw.toJS).toDart;
      final web.Blob blob = await response.blob().toDart;
      final String key =
          'rec_${DateTime.now().millisecondsSinceEpoch}_${blob.size}';
      await WebAudioStore.put(key, blob);
      debugPrint('录音已存入 IndexedDB: $key (${blob.size} 字节, ${blob.type})');
      return '$_prefix$key';
    } catch (error) {
      // 失败要让调用方知道，页面会提示「录音保存失败」，不要静默丢数据。
      debugPrint('录音落库失败: $error');
      return null;
    }
  }

  /// 播放一段录音：从 IndexedDB 取出音频，生成临时地址交给播放器。
  Future<void> play(AudioPlayer player, String ref) async {
    final String? url = await WebAudioStore.objectUrl(keyOf(ref));
    if (url == null) {
      debugPrint('录音读取失败（IndexedDB 里没有 $ref）');
      throw StateError('录音数据已丢失');
    }
    debugPrint('开始播放录音: $ref -> $url');
    await player.setUrl(url);
  }

  /// 删除录音本体。
  Future<void> remove(String ref) async {
    if (ref.isEmpty) return;
    await WebAudioStore.delete(keyOf(ref));
  }

  Future<MicPermissionState> microphone({bool request = false}) async {
    // Safari 不支持 navigator.permissions.query({name:'microphone'})，
    // 因此「查询」在 Web 上只能保守地当作未授权，由真正的申请来确认。
    if (!request) return MicPermissionState.denied;
    try {
      final web.MediaStreamConstraints constraints =
          web.MediaStreamConstraints(audio: true.toJS);
      final web.MediaStream stream = await web.window.navigator.mediaDevices
          .getUserMedia(constraints)
          .toDart;
      // 只是为了拿到授权，拿到后立刻关掉音轨，不占用麦克风。
      for (final web.MediaStreamTrack track in stream.getAudioTracks().toDart) {
        track.stop();
      }
      return MicPermissionState.granted;
    } catch (_) {
      return MicPermissionState.denied;
    }
  }

  /// 网页里没有「跳转到系统设置」的入口，只能提示用户在 Safari 里改。
  bool get canOpenSystemSettings => false;

  Future<void> openSystemSettings() async {}

  String get permissionMessage =>
      '跟读录音需要用到麦克风。录音只保存在这台 iPad 上，不会上传到任何服务器。\n'
      '浏览器会弹出授权提示，请选择「允许」；如果之前拒绝过，'
      '点 Safari 地址栏左侧的「ᴀA / 大小」→ 网站设置，把麦克风改成「允许」。';
}
