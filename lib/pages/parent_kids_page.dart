import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:provider/provider.dart';
import 'package:record/record.dart';

import '../data/db_helper.dart';
import '../models/content_item.dart';
import '../models/recording.dart';
import '../providers/app_state.dart';
import '../routes.dart';
import '../services/recording_store.dart';
import '../services/study_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/add_content_sheet.dart';
import '../widgets/app_background.dart';
import '../widgets/empty_state.dart';
import '../widgets/manage_content_sheet.dart';
import '../widgets/section_card.dart';

/// 亲子互动页：今日任务 + 长按跟读录音 + 回放 + 完成打卡。
///
/// 录音在不同平台上的落点不同（原生是 App 私有目录里的文件，网页是浏览器
/// IndexedDB），差异都收在 `RecordingStore` 里，本页只管调用。
class ParentKidsPage extends StatefulWidget {
  const ParentKidsPage({super.key});

  @override
  State<ParentKidsPage> createState() => _ParentKidsPageState();
}

class _ParentKidsPageState extends State<ParentKidsPage>
    with SingleTickerProviderStateMixin {
  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _player = AudioPlayer();
  final Stopwatch _pageStopwatch = Stopwatch();

  late final AnimationController _pulse;
  Timer? _recordTimer;
  StreamSubscription<PlayerState>? _playerSub;

  ContentItem? _task;
  List<RecordingItem> _recordings = const [];
  bool _recording = false;
  bool _busy = false;
  bool _permissionGranted = false;

  /// 手指是否还按在麦克风上（仅长按期间为 true）。
  /// 网页端启动录音要比原生慢一些，松开时可能还没启动完成，
  /// 用它来判断要不要立刻收尾保存，避免一直停在「录音中」。
  bool _longPressActive = false;
  int _recordSeconds = 0;
  String? _latestPath;
  String? _playingPath;
  DateTime? _latestAt;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _pageStopwatch.start();
    _task = context.read<AppState>().repository.dailyTask();
    _playerSub = _player.playerStateStream.listen((PlayerState state) {
      if (!mounted) return;
      if (state.processingState == ProcessingState.completed) {
        setState(() => _playingPath = null);
      } else {
        setState(() {});
      }
    });
    _loadRecordings();
    _checkPermission();
  }

  @override
  void dispose() {
    _pageStopwatch.stop();
    _recordTimer?.cancel();
    _pulse.dispose();
    _playerSub?.cancel();
    if (_recording) {
      // 页面被关闭时尽量把录音收尾，避免留下 0 字节文件。
      unawaited(_recorder.stop());
    }
    unawaited(_recorder.dispose());
    unawaited(_player.dispose());
    super.dispose();
  }

  Future<void> _checkPermission() async {
    try {
      final MicPermissionState state = await RecordingStore.instance
          .microphone();
      if (mounted) {
        setState(() => _permissionGranted = state == MicPermissionState.granted);
      }
    } catch (_) {
      // 模拟器或桌面平台可能不支持，保持未授权即可。
    }
  }

  Future<void> _loadRecordings() async {
    try {
      final List<RecordingItem> items = await DbHelper.instance.queryRecordings(
        limit: 6,
      );
      if (!mounted) return;
      setState(() {
        _recordings = items;
        _latestPath = items.isNotEmpty ? items.first.filePath : null;
        _latestAt = items.isNotEmpty ? items.first.createdAt : null;
      });
    } catch (_) {
      // 读取失败不影响页面展示。
    }
  }

  Future<void> _ensurePermission() async {
    final RecordingStore store = RecordingStore.instance;
    final MicPermissionState state = await store.microphone(request: true);
    if (!mounted) return;
    if (state == MicPermissionState.granted) {
      setState(() => _permissionGranted = true);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('麦克风已授权，再长按一次就能录音啦')));
      return;
    }
    setState(() => _permissionGranted = false);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text(
          '需要麦克风权限',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
        ),
        content: Text(
          store.permissionMessage,
          style: const TextStyle(fontSize: 13, height: 1.6),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('先不用'),
          ),
          // 网页里没有系统设置页可跳（浏览器权限只能自己在 Safari 里改）。
          if (state == MicPermissionState.permanentlyDenied &&
              store.canOpenSystemSettings)
            FilledButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                store.openSystemSettings();
              },
              child: const Text('去设置'),
            ),
        ],
      ),
    );
  }

  Future<void> _startRecording() async {
    if (_recording || _busy) return;
    if (!_permissionGranted) {
      HapticFeedback.lightImpact();
      await _ensurePermission();
      return;
    }
    final ContentItem? task = _task;
    if (task == null) return;

    setState(() => _busy = true);
    try {
      // 原生端返回「App 私有目录/recordings/时间戳.m4a」；
      // 网页端返回空串（浏览器自己产出 Blob，落点由 RecordingStore 接管）。
      final String path = await RecordingStore.instance.newTarget();
      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 128000,
          sampleRate: 44100,
        ),
        path: path,
      );
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() {
        _recording = true;
        _busy = false;
        _recordSeconds = 0;
      });
      if (!_longPressActive) {
        // 松开得比启动还快（网页端常见）：直接收尾保存，别停在录音中。
        unawaited(_stopRecording());
        return;
      }
      _pulse.repeat(reverse: true);
      _recordTimer?.cancel();
      _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted && _recording) setState(() => _recordSeconds++);
      });
    } catch (error) {
      debugPrint('录音启动失败: $error');
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('录音启动失败，请检查麦克风是否被占用')));
    }
  }

  Future<void> _stopRecording() async {
    if (!_recording) return;
    final ContentItem? task = _task;
    _recordTimer?.cancel();
    _pulse.stop();
    _pulse.value = 0;
    setState(() {
      _recording = false;
      _busy = true;
    });

    try {
      // 录音器给出的只是「本次会话有效」的临时地址（网页端尤其如此），
      // 交给 RecordingStore 转成可长期保存的引用再入库。
      final String? raw = await _recorder.stop();
      final String? ref = raw == null
          ? null
          : await RecordingStore.instance.persist(raw);
      if (ref == null) {
        if (mounted) {
          setState(() => _busy = false);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('这段录音没能保存下来，请再录一次')),
          );
        }
        return;
      }
      final DateTime now = DateTime.now();
      await DbHelper.instance.insertRecording(
        RecordingItem(taskId: task?.id ?? '', filePath: ref, createdAt: now),
      );
      await _loadRecordings();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _latestPath = ref;
        _latestAt = now;
      });
      HapticFeedback.lightImpact();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('录音已保存，点一下就能回放')));
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('录音保存失败，请再试一次')));
    }
  }

  Future<void> _togglePlay(String path) async {
    try {
      if (_playingPath == path) {
        await _player.stop();
        if (mounted) setState(() => _playingPath = null);
        return;
      }
      await _player.stop();
      // 原生端播本地文件，网页端先从 IndexedDB 取出音频再播，差异在这里收口。
      await RecordingStore.instance.play(_player, path);
      if (mounted) setState(() => _playingPath = path);
      unawaited(_player.play());
    } catch (_) {
      if (!mounted) return;
      setState(() => _playingPath = null);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('这段录音找不到啦，换一段试试')));
    }
  }

  Future<void> _deleteRecording(RecordingItem item) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text(
          '删除这条录音？',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
        ),
        content: const Text('删除后无法找回，孩子的声音很珍贵哦。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('保留'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      if (_playingPath == item.filePath) {
        await _player.stop();
        _playingPath = null;
      }
      if (item.id != null) {
        await DbHelper.instance.deleteRecording(item.id!);
      }
      // 原生端删文件、网页端删 IndexedDB 里的音频，都在 RecordingStore 里。
      await RecordingStore.instance.remove(item.filePath);
      await _loadRecordings();
      if (mounted) setState(() {});
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('删除失败，请稍后再试')));
    }
  }

  Future<void> _openDemoVideo(ContentItem task) async {
    await Navigator.of(context).pushNamed(AppRoutes.player, arguments: task);
    if (mounted) await context.read<AppState>().refreshStats();
  }

  Future<void> _completeCheckin() async {
    final ContentItem? task = _task;
    if (task == null || _busy || _recording) return;

    final bool hasRecordingToday = _recordings.any(
      (RecordingItem item) =>
          !item.createdAt.isBefore(startOfDay(DateTime.now())),
    );

    if (!hasRecordingToday) {
      final bool? go = await showDialog<bool>(
        context: context,
        builder: (BuildContext dialogContext) => AlertDialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: const Text(
            '还没有录音哦',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
          ),
          content: const Text('先跟读一句再打卡，孩子会更有成就感。也可以直接打卡。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('先录一句'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('直接打卡'),
            ),
          ],
        ),
      );
      if (go != true) return;
    }

    setState(() => _busy = true);
    try {
      final int seconds = _pageStopwatch.elapsed.inSeconds;
      await StudyService.recordSession(
        item: task,
        startedAt: DateTime.now(),
        seconds: seconds,
      );
      if (!mounted) return;
      await context.read<AppState>().refreshStats();
      if (!mounted) return;
      setState(() => _busy = false);
      await _showCelebration(seconds);
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('打卡失败，请稍后再试')));
    }
  }

  Future<void> _showCelebration(int seconds) async {
    HapticFeedback.mediumImpact();
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🎉', style: TextStyle(fontSize: 52)),
            const SizedBox(height: 10),
            const Text(
              '今天的亲子任务完成啦',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '一起学习了 ${seconds < 60 ? formatDurationDetail(seconds < 1 ? 1 : seconds) : formatMinutes(seconds)}，抱抱！',
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.muted,
                height: 1.5,
              ),
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.pink,
              minimumSize: const Size(double.infinity, 46),
            ),
            child: const Text('太棒了'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ContentItem? task = _task;

    return Scaffold(
      body: AppBackground(
        showBlobs: false,
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _buildHeader(),
              Expanded(
                child: task == null
                    ? EmptyState(
                        emoji: '👨‍👩‍👧',
                        accent: AppColors.pink,
                        title: '今天还没有亲子任务',
                        hint: '请在内容清单的 parentchild 频道添加条目后重新打包',
                        action: OutlinedButton(
                          onPressed: () => Navigator.of(context).maybePop(),
                          child: const Text('回到首页'),
                        ),
                      )
                    : ListView(
                        physics: const BouncingScrollPhysics(
                          parent: AlwaysScrollableScrollPhysics(),
                        ),
                        padding: const EdgeInsets.fromLTRB(20, 6, 20, 34),
                        children: [
                          _buildTaskCard(task),
                          const SizedBox(height: 16),
                          _buildRecorderCard(),
                          const SizedBox(height: 16),
                          _buildCheckinButton(),
                          const SizedBox(height: 14),
                          const Center(
                            child: Text(
                              '🔒 录音只保存在本机，不会上传',
                              style: TextStyle(
                                fontSize: 10.5,
                                color: AppColors.muted,
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.of(context).maybePop(),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.surface,
                shape: BoxShape.circle,
                boxShadow: AppShadows.soft,
              ),
              child: const Icon(
                Icons.arrow_back_ios_new_rounded,
                size: 17,
                color: AppColors.ink,
              ),
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '亲子互动',
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                    letterSpacing: -0.3,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Family Time · 一起说，一起玩',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.muted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),

          GestureDetector(
            onTap: _addContent,
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                gradient: AppColors.peachGradient,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.pink.withValues(alpha: 0.28),
                    blurRadius: 10,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: const Icon(
                Icons.add_rounded,
                color: Colors.white,
                size: 21,
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: _openManage,
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.surface,
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFFFFD9D9)),
                boxShadow: AppShadows.soft,
              ),
              child: const Icon(
                Icons.delete_outline_rounded,
                size: 19,
                color: Color(0xFFE5484D),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openManage() async {
    final ManageContentResult? result = await showManageContentSheet(
      context,
      category: 'parentchild',
      categoryName: '亲子互动',
    );
    if (!mounted) return;
    final AppState app = context.read<AppState>();
    final ContentItem? task = _task;
    // 当前任务被删除或隐藏后，自动切回内置的今日任务。
    if (task != null && app.repository.byId(task.id) == null) {
      setState(() => _task = app.repository.dailyTask());
    }
    if (result == null || result.total == 0) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(describeManageResult(result))));
  }

  Future<void> _addContent() async {
    final ContentItem? added = await showAddContentSheet(
      context,
      category: 'parentchild',
      categoryName: '亲子互动',
    );
    if (added == null || !mounted) return;
    setState(() => _task = added);
    await _openDemoVideo(added);
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('已添加到亲子互动')));
  }

  Widget _buildTaskCard(ContentItem task) {
    final DateTime now = DateTime.now();
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        gradient: AppColors.peachGradient,
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: AppColors.pink.withValues(alpha: 0.28),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  '今日亲子任务',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const Spacer(),
              Text(
                '${now.month} 月 ${now.day} 日 · 周${weekdayShort(now)}',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.85),
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            task.task ?? '和孩子一起看一集，跟读 3 句并录音',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              height: 1.45,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '来自：${task.title}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.8),
              fontSize: 10.5,
              fontWeight: FontWeight.w500,
            ),
          ),
          if (task.sentences.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final String sentence in task.sentences)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      sentence,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => _openDemoVideo(task),
              icon: const Icon(Icons.play_circle_fill_rounded, size: 19),
              label: const Text('看示范视频'),
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: AppColors.pink,
                minimumSize: const Size(0, 46),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecorderCard() {
    return SectionCard(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      child: Column(
        children: [
          Row(
            children: [
              const Text(
                '跟读录音',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.orangeSoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  '长按录音 · 松手保存',
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    color: AppColors.orangeDeep,
                  ),
                ),
              ),
              const Spacer(),
              if (_recording)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFE1E1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: Color(0xFFE5484D),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        formatClock(_recordSeconds),
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFE5484D),
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),
          _buildMic(),
          const SizedBox(height: 12),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: Text(
              _recording
                  ? '正在录音…松手即可保存'
                  : _permissionGranted
                  ? '长按麦克风，跟读上面的句子'
                  : '首次录音需要授权麦克风',
              key: ValueKey<bool>(_recording),
              style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.muted,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          if (_latestPath != null) ...[
            const SizedBox(height: 14),
            _buildLatestRecording(),
          ],
          if (_recordings.length > 1) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '历史录音',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.muted.withValues(alpha: 0.9),
                ),
              ),
            ),
            const SizedBox(height: 4),
            for (final RecordingItem item in _recordings.skip(1))
              _buildHistoryRow(item),
          ],
        ],
      ),
    );
  }

  Widget _buildMic() {
    return AnimatedBuilder(
      animation: _pulse,
      builder: (BuildContext context, Widget? child) {
        final double scale = _recording ? 1 + _pulse.value * 0.1 : 1;
        return SizedBox(
          width: 150,
          height: 150,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (_recording)
                Transform.scale(
                  scale: scale,
                  child: Container(
                    width: 132,
                    height: 132,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.pink.withValues(alpha: 0.12),
                    ),
                  ),
                ),
              Container(
                width: 108,
                height: 108,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.pink.withValues(alpha: 0.18),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Center(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      if (!_recording) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('长按麦克风开始录音，松手结束')),
                        );
                      }
                    },
                    onLongPressStart: (_) {
                      _longPressActive = true;
                      _startRecording();
                    },
                    onLongPressEnd: (_) {
                      _longPressActive = false;
                      _stopRecording();
                    },
                    onLongPressCancel: () {
                      _longPressActive = false;
                      _stopRecording();
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 84,
                      height: 84,
                      decoration: BoxDecoration(
                        gradient: _recording
                            ? const LinearGradient(
                                colors: [Color(0xFFFF8A8A), Color(0xFFE5484D)],
                              )
                            : AppColors.peachGradient,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        _recording ? Icons.stop_rounded : Icons.mic_rounded,
                        color: Colors.white,
                        size: 38,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildLatestRecording() {
    final bool playing = _playingPath == _latestPath;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
      decoration: BoxDecoration(
        color: AppColors.pinkSoft.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.pink.withValues(alpha: 0.16)),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => _togglePlay(_latestPath!),
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppColors.pink,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.pink.withValues(alpha: 0.3),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Icon(
                playing ? Icons.stop_rounded : Icons.play_arrow_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '最新一段录音',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
                if (_latestAt != null)
                  Text(
                    '${_latestAt!.month} 月 ${_latestAt!.day} 日 '
                    '${_latestAt!.hour.toString().padLeft(2, '0')}:'
                    '${_latestAt!.minute.toString().padLeft(2, '0')}',
                    style: const TextStyle(
                      fontSize: 9.5,
                      color: AppColors.muted,
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            onPressed: () {
              for (final RecordingItem item in _recordings) {
                if (item.filePath == _latestPath) {
                  _deleteRecording(item);
                  break;
                }
              }
            },
            icon: const Icon(
              Icons.delete_outline_rounded,
              size: 18,
              color: AppColors.muted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryRow(RecordingItem item) {
    final bool playing = _playingPath == item.filePath;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          IconButton(
            onPressed: () => _togglePlay(item.filePath),
            icon: Icon(
              playing ? Icons.stop_circle_rounded : Icons.play_circle_rounded,
              size: 22,
              color: AppColors.pink,
            ),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              '${item.createdAt.month} 月 ${item.createdAt.day} 日 '
              '${item.createdAt.hour.toString().padLeft(2, '0')}:'
              '${item.createdAt.minute.toString().padLeft(2, '0')}',
              style: const TextStyle(
                fontSize: 10.5,
                color: AppColors.muted,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          IconButton(
            onPressed: () => _deleteRecording(item),
            icon: const Icon(
              Icons.close_rounded,
              size: 15,
              color: AppColors.muted,
            ),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
          ),
        ],
      ),
    );
  }

  Widget _buildCheckinButton() {
    return FilledButton.icon(
      onPressed: _busy || _recording ? null : _completeCheckin,
      icon: const Icon(Icons.check_circle_rounded, size: 21),
      label: Text(
        _recording ? '录音结束后可打卡' : '完成今日打卡',
        style: const TextStyle(fontSize: 15.5),
      ),
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.pink,
        disabledBackgroundColor: AppColors.pink.withValues(alpha: 0.35),
        minimumSize: const Size(double.infinity, 54),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        elevation: 0,
      ),
    );
  }
}
