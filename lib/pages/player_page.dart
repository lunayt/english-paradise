import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/content_item.dart';
import '../providers/app_state.dart';
import '../services/bilibili_resolver.dart';
import '../services/study_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/network_headers.dart';
import '../widgets/app_background.dart';
import '../widgets/embedded_video.dart';
import '../widgets/episode_picker.dart';

/// 播放页：解析 B 站链接 → 内嵌官方播放器 → 退出时写入学习记录。
///
/// 体验设定：
/// - 默认横屏 + 沉浸式，播放窗口尽量大；
/// - 关闭弹幕、隐藏「进入哔哩哔哩」入口、拦截所有跳去 B 站站点的链接；
/// - 计时口径（PRD 4.2 ③）：进入页面开始计时，退出时把停留秒数落库。
class PlayerPage extends StatefulWidget {
  const PlayerPage({super.key, required this.item});

  final ContentItem item;

  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> with WidgetsBindingObserver {
  final BilibiliResolver _resolver = BilibiliResolver();
  final Stopwatch _stopwatch = Stopwatch();

  /// 播放器组件的句柄：用来刷新、切全屏。
  final GlobalKey<EmbeddedVideoState> _videoKey =
      GlobalKey<EmbeddedVideoState>();

  late final DateTime _startedAt;
  Timer? _uiTimer;
  ResolvedVideo? _resolved;

  /// 当前播放地址。换集数 = 换地址，播放器组件自己重新加载。
  String? _playerUrl;
  String? _error;
  bool _resolving = true;
  bool _webLoading = true;
  String? _webError;
  bool _exiting = false;
  bool _recorded = false;
  bool _fullscreen = false;
  int _currentPage = 1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startedAt = DateTime.now();
    _stopwatch.start();
    _startTicker();
    _resolve();
    // 进入播放页自动切横屏 + 沉浸式，视频窗口约为竖屏的 2.7 倍。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _enterFullscreen();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _uiTimer?.cancel();
    if (_fullscreen) {
      // 页面被非正常移除时也恢复方向与系统栏，避免影响其他页面。
      SystemChrome.setPreferredOrientations(<DeviceOrientation>[
        DeviceOrientation.portraitUp,
      ]);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // App 切到后台时暂停计时，避免把挂机时间算成学习时长。
    if (state == AppLifecycleState.resumed) {
      if (!_exiting) {
        _stopwatch.start();
        _startTicker();
      }
    } else {
      _stopwatch.stop();
      _uiTimer?.cancel();
    }
  }

  void _startTicker() {
    _uiTimer?.cancel();
    _uiTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && !_exiting) setState(() {});
    });
  }

  Future<void> _enterFullscreen() async {
    if (!mounted || _fullscreen || _exiting) return;
    try {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    } catch (_) {
      // 个别平台不支持方向切换时保持竖屏即可（网页版就是这样）。
    }
    if (mounted) setState(() => _fullscreen = true);
    // 网页版里再试着让浏览器全屏，成功与否都不影响沉浸式布局。
    if (kIsWeb) {
      await _videoKey.currentState?.setBrowserFullscreen(true);
    }
  }

  Future<void> _exitFullscreen() async {
    if (!_fullscreen) return;
    try {
      await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
        DeviceOrientation.portraitUp,
      ]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    } catch (_) {
      // 忽略平台限制。
    }
    if (mounted) setState(() => _fullscreen = false);
    if (kIsWeb) {
      await _videoKey.currentState?.setBrowserFullscreen(false);
    }
  }

  Future<void> _resolve() async {
    setState(() {
      _resolving = true;
      _error = null;
      _webError = null;
    });
    try {
      final ResolvedVideo resolved = await _resolver.resolve(widget.item.url);
      if (!mounted) return;
      setState(() {
        _resolved = resolved;
        _currentPage = resolved.page;
        _playerUrl = resolved.embedUrl;
        _webLoading = true;
        _resolving = false;
      });
    } on ResolveException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _resolving = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = '播放器准备失败，请稍后重试';
        _resolving = false;
      });
    }
  }

  Future<void> _openEpisodePicker() async {
    final int total = widget.item.episodes;
    if (total <= 1) return;
    final int? selected = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetContext) => EpisodeSheet(
        total: total,
        current: _currentPage,
        accent: CategoryStyle.of(widget.item.category).color,
      ),
    );
    if (selected != null && selected != _currentPage) {
      await _switchPage(selected);
    }
  }

  /// 切换集数：只换播放地址，播放器组件收到新地址后自己重新加载。
  Future<void> _switchPage(int page) async {
    final String? bvid = _resolved?.bvid;
    if (bvid == null) return;
    setState(() {
      _currentPage = page;
      _playerUrl = BilibiliResolver.buildEmbedUrl(bvid, page: page);
      _webLoading = true;
      _webError = null;
    });
  }

  /// 播放器加载状态回调（原生端还会报进度）。
  void _onPlayerLoading(bool loading) {
    if (mounted) setState(() => _webLoading = loading);
  }

  void _onPlayerError(String? message) {
    if (mounted) setState(() => _webError = message);
  }

  /// 退出：停止计时 → 落库 → 刷新首页统计 → 恢复竖屏 → 出栈。只执行一次。
  Future<void> _exit() async {
    if (_exiting) return;
    _exiting = true;
    _uiTimer?.cancel();
    _stopwatch.stop();

    final int seconds = _stopwatch.elapsed.inSeconds;
    if (!_recorded) {
      _recorded = true;
      try {
        await StudyService.recordSession(
          item: widget.item,
          startedAt: _startedAt,
          seconds: seconds,
        );
      } catch (error) {
        debugPrint('学习记录写入失败: $error');
      }
    }

    if (mounted) {
      try {
        await context.read<AppState>().refreshStats();
      } catch (_) {
        // 统计刷新失败不影响返回。
      }
    }
    await _restorePortrait();
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _restorePortrait() async {
    try {
      await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
        DeviceOrientation.portraitUp,
      ]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    } catch (_) {
      // 忽略平台限制。
    }
    if (kIsWeb) {
      // 退出播放页时把浏览器全屏也一并释放。
      await _videoKey.currentState?.setBrowserFullscreen(false);
    }
    _fullscreen = false;
  }

  @override
  Widget build(BuildContext context) {
    final CategoryStyle style = CategoryStyle.of(widget.item.category);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) return;
        _exit();
      },
      child: Scaffold(
        backgroundColor: _playerUrl == null
            ? AppColors.bg
            : const Color(0xFF111318),
        body: _fullscreen
            ? _buildFullscreenLayout(style)
            : SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    _buildTopBar(style),
                    Expanded(child: _buildBody(style)),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildTopBar(CategoryStyle style) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppShadows.soft,
      ),
      child: Row(
        children: [
          TextButton.icon(
            onPressed: _exit,
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 15),
            label: const Text('退出'),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.ink,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              textStyle: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 2),
          Expanded(
            child: Text(
              widget.item.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
          ),
          const SizedBox(width: 8),
          if (widget.item.episodes > 1 && _resolved != null) ...[
            EpisodeChip(
              current: _currentPage,
              total: widget.item.episodes,
              color: style.color,
              background: style.softColor,
              onTap: _openEpisodePicker,
            ),
            const SizedBox(width: 6),
          ],
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            decoration: BoxDecoration(
              color: style.softColor,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.timer_outlined, size: 13, color: style.color),
                const SizedBox(width: 4),
                Text(
                  formatClock(_stopwatch.elapsed.inSeconds),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: style.color,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: _enterFullscreen,
            tooltip: '全屏播放',
            icon: const Icon(Icons.fullscreen_rounded, size: 23),
            color: AppColors.ink,
          ),
        ],
      ),
    );
  }

  Widget _buildFullscreenLayout(CategoryStyle style) {
    return SafeArea(
      top: false,
      bottom: false,
      child: Column(
        children: [
          _buildFullscreenBar(style),
          Expanded(child: _buildBody(style)),
        ],
      ),
    );
  }

  Widget _buildFullscreenBar(CategoryStyle style) {
    return Container(
      height: 46,
      color: const Color(0xFF111318),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Row(
        children: [
          TextButton.icon(
            onPressed: _exit,
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              size: 15,
              color: Colors.white,
            ),
            label: const Text(
              '退出',
              style: TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(0, 40),
            ),
          ),
          const SizedBox(width: 2),
          Expanded(
            child: Text(
              widget.item.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (widget.item.episodes > 1 && _resolved != null) ...[
            EpisodeChip(
              current: _currentPage,
              total: widget.item.episodes,
              color: Colors.white,
              background: Colors.white.withValues(alpha: 0.1),
              onTap: _openEpisodePicker,
            ),
            const SizedBox(width: 6),
          ],
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.timer_outlined,
                  size: 12,
                  color: Colors.white70,
                ),
                const SizedBox(width: 4),
                Text(
                  formatClock(_stopwatch.elapsed.inSeconds),
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: Colors.white70,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: _exitFullscreen,
            tooltip: '返回竖屏',
            icon: const Icon(
              Icons.screen_rotation_rounded,
              size: 21,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(CategoryStyle style) {
    if (_resolving) return _buildLoading(style);
    if (_error != null) return _buildError(style, _error!);
    final String? url = _playerUrl;
    if (url == null) return _buildLoading(style);

    return Stack(
      children: [
        EmbeddedVideo(
          key: _videoKey,
          url: url,
          onLoadingChanged: _onPlayerLoading,
          onError: _onPlayerError,
        ),
        if (_webLoading)
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: LinearProgressIndicator(
              minHeight: 3,
              backgroundColor: Colors.transparent,
              color: style.color,
            ),
          ),
        // 网页版没法强制横屏（Safari 不支持方向锁定），竖屏时给个提示。
        if (kIsWeb &&
            MediaQuery.orientationOf(context) == Orientation.portrait)
          const Positioned(
            left: 0,
            right: 0,
            bottom: 14,
            child: IgnorePointer(
              child: Center(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Color(0xCC2B2A3D),
                    borderRadius: BorderRadius.all(Radius.circular(20)),
                  ),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    child: Text(
                      '把 iPad 横过来，画面更大哦',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        if (_webError != null)
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: Material(
              color: AppColors.ink.withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(16),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
                child: Row(
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      color: Colors.white70,
                      size: 17,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _webError!,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          height: 1.4,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => _videoKey.currentState?.reload(),
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFFFFC98A),
                        minimumSize: const Size(56, 36),
                      ),
                      child: const Text('刷新'),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildLoading(CategoryStyle style) {
    return AppBackground(
      showBlobs: false,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _CoverHero(item: widget.item, style: style),
              const SizedBox(height: 24),
              const SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(
                  strokeWidth: 2.6,
                  color: AppColors.orange,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                '正在准备播放…',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                '首次解析短链可能需要几秒',
                style: TextStyle(fontSize: 11.5, color: AppColors.muted),
              ),
              const SizedBox(height: 26),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.line),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.timer_outlined,
                      size: 14,
                      color: AppColors.muted,
                    ),
                    SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        '进入本页即开始计时，退出后自动记录学习时长',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: AppColors.muted,
                          fontWeight: FontWeight.w500,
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

  Widget _buildError(CategoryStyle style, String message) {
    return AppBackground(
      showBlobs: false,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 96,
                height: 96,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: style.softColor,
                  shape: BoxShape.circle,
                ),
                child: const Text('📡', style: TextStyle(fontSize: 44)),
              ),
              const SizedBox(height: 20),
              const Text(
                '播放器还没准备好',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.muted,
                  height: 1.6,
                ),
              ),
              const SizedBox(height: 22),
              FilledButton.icon(
                onPressed: _resolve,
                icon: const Icon(Icons.refresh_rounded, size: 19),
                label: const Text('重试'),
                style: FilledButton.styleFrom(
                  backgroundColor: style.color,
                  minimumSize: const Size(150, 48),
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                '个别视频关闭了外站嵌入，请稍后重试或换一个内容',
                style: TextStyle(fontSize: 10.5, color: AppColors.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CoverHero extends StatelessWidget {
  const _CoverHero({required this.item, required this.style});

  final ContentItem item;
  final CategoryStyle style;

  @override
  Widget build(BuildContext context) {
    final Widget placeholder = Container(
      color: style.softColor,
      alignment: Alignment.center,
      child: Icon(style.icon, size: 40, color: style.color),
    );

    return Hero(
      tag: 'cover_${item.id}',
      child: Container(
        width: 190,
        height: 120,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          boxShadow: AppShadows.card,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (item.cover != null)
                Image.network(
                  item.cover!,
                  fit: BoxFit.cover,
                  cacheWidth: 480,
                  headers: bilibiliImageHeaders,
                  errorBuilder: (_, __, ___) => placeholder,
                )
              else
                placeholder,
              Align(
                alignment: Alignment.center,
                child: Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.92),
                    shape: BoxShape.circle,
                    boxShadow: AppShadows.soft,
                  ),
                  child: Icon(
                    Icons.play_arrow_rounded,
                    size: 28,
                    color: style.color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
