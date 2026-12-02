import 'dart:io';

import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

/// 麦克风授权状态（与具体平台的权限模型解耦，页面只认这三个值）。
enum MicPermissionState { granted, denied, permanentlyDenied }

/// 原生版录音存储：录音写进 App 私有目录的文件，数据库只保存路径。
/// 网页版实现见 `recording_store_web.dart`（音频存 IndexedDB）。
class RecordingStore {
  RecordingStore._();

  static final RecordingStore instance = RecordingStore._();

  /// 录音文件存放目录：App 私有目录下的 `recordings` 子目录。
  Future<Directory> _recordingsDir() async {
    final Directory docs = await getApplicationDocumentsDirectory();
    final Directory dir = Directory(p.join(docs.path, 'recordings'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// 本次录音要写入的文件路径。
  Future<String> newTarget() async {
    final Directory dir = await _recordingsDir();
    return p.join(dir.path, '${DateTime.now().millisecondsSinceEpoch}.m4a');
  }

  /// 原生端录音器直接落盘，路径即可长期使用的引用。
  Future<String?> persist(String raw) async => raw.isEmpty ? null : raw;

  /// 播放一段录音（本地文件走 setFilePath）。
  Future<void> play(AudioPlayer player, String ref) => player.setFilePath(ref);

  /// 删除录音文件本体（数据库中的记录由页面负责删除）。
  Future<void> remove(String ref) async {
    if (ref.isEmpty) return;
    final File file = File(ref);
    if (await file.exists()) {
      await file.delete();
    }
  }

  Future<MicPermissionState> microphone({bool request = false}) async {
    final PermissionStatus status = request
        ? await Permission.microphone.request()
        : await Permission.microphone.status;
    if (status.isGranted || status.isLimited) {
      return MicPermissionState.granted;
    }
    if (status.isPermanentlyDenied || status.isRestricted) {
      return MicPermissionState.permanentlyDenied;
    }
    return MicPermissionState.denied;
  }

  /// 原生端可以跳到系统设置里手动开权限。
  bool get canOpenSystemSettings => true;

  Future<void> openSystemSettings() => openAppSettings();

  String get permissionMessage =>
      '跟读录音需要用到麦克风。录音只保存在本机，不会上传到任何服务器。';
}
