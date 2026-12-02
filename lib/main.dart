import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'data/content_repository.dart';
import 'providers/app_state.dart';
import 'routes.dart';
import 'theme/app_theme.dart';
import 'widgets/app_background.dart';

/// 启动流程：
/// 1. 读取内置内容清单（纯本地，断网可用）
/// 2. 读取年级 / 昵称并刷新统计
/// 3. 注入 provider 后进入首页
/// 任何一步失败都会停留在启动页，提供重试，不会白屏或闪退。
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 网页版（iPad Safari / 添加到主屏幕）没有系统状态栏和方向锁定，
  // 这几个调用在 Web 上是空操作，跳过它们可以用掉一次多余的平台调用。
  if (!kIsWeb) {
    await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
      DeviceOrientation.portraitUp,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: AppColors.bg,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
    );
  }
  runApp(const BootstrapApp());
}

class BootstrapApp extends StatefulWidget {
  const BootstrapApp({super.key});

  @override
  State<BootstrapApp> createState() => _BootstrapAppState();
}

class _BootstrapAppState extends State<BootstrapApp> {
  late Future<_BootstrapData> _future;

  @override
  void initState() {
    super.initState();
    _future = _bootstrap();
  }

  Future<_BootstrapData> _bootstrap() async {
    final ContentRepository repository = ContentRepository();
    await repository.load();
    // 手动添加的内容与隐藏记录存在 SQLite，失败时仍保留内置清单。
    await repository.loadLocalItems();
    final AppState state = AppState(repository);
    await state.init();
    return _BootstrapData(repository: repository, state: state);
  }

  void _retry() {
    setState(() {
      _future = _bootstrap();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_BootstrapData>(
      future: _future,
      builder: (BuildContext context, AsyncSnapshot<_BootstrapData> snapshot) {
        if (snapshot.hasData) {
          final _BootstrapData data = snapshot.data!;
          return MultiProvider(
            providers: [
              ChangeNotifierProvider<ContentRepository>.value(value: data.repository),
              ChangeNotifierProvider<AppState>.value(value: data.state),
            ],
            child: const EnglishParadiseApp(),
          );
        }

        final bool failed = snapshot.hasError;
        final Object? error = snapshot.error;
        return MaterialApp(
          title: '英语幼儿乐园',
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          home: _BootstrapScreen(
            error: failed
                ? (error is ManifestException ? error.message : 'App 启动失败，请重试')
                : null,
            onRetry: _retry,
          ),
        );
      },
    );
  }
}

class _BootstrapData {
  const _BootstrapData({required this.repository, required this.state});

  final ContentRepository repository;
  final AppState state;
}

class EnglishParadiseApp extends StatelessWidget {
  const EnglishParadiseApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '英语幼儿乐园',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      locale: const Locale('zh', 'CN'),
      supportedLocales: const <Locale>[Locale('zh', 'CN'), Locale('en', 'US')],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      initialRoute: AppRoutes.home,
      onGenerateRoute: AppRoutes.onGenerateRoute,
      // 限制系统字体缩放，避免超大字号把儿童模式的卡片挤坏。
      builder: (BuildContext context, Widget? child) {
        return MediaQuery.withClampedTextScaling(
          minScaleFactor: 0.95,
          maxScaleFactor: 1.2,
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}

/// 启动页 / 启动失败页。
class _BootstrapScreen extends StatelessWidget {
  const _BootstrapScreen({this.error, required this.onRetry});

  final String? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final bool failed = error != null;
    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 112,
                    height: 112,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(34),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.orange.withValues(alpha: 0.3),
                          blurRadius: 28,
                          offset: const Offset(0, 14),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(34),
                      child: failed
                          ? Container(
                              color: AppColors.orangeSoft,
                              alignment: Alignment.center,
                              child: const Text(
                                '🧩',
                                style: TextStyle(fontSize: 48),
                              ),
                            )
                          : Image.asset(
                              'assets/branding/app_icon.png',
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(
                                color: AppColors.orangeSoft,
                                alignment: Alignment.center,
                                child: const Text(
                                  '📚',
                                  style: TextStyle(fontSize: 48),
                                ),
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    '英语幼儿乐园',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                      letterSpacing: -0.8,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'English Paradise · 每天 20 分钟',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.muted,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.3,
                    ),
                  ),
                  const SizedBox(height: 30),
                  if (!failed)
                    const SizedBox(
                      width: 26,
                      height: 26,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.6,
                        color: AppColors.orange,
                      ),
                    )
                  else ...[
                    Text(
                      error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.6,
                        color: AppColors.muted,
                      ),
                    ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: onRetry,
                      icon: const Icon(Icons.refresh_rounded, size: 19),
                      label: const Text('重新加载'),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      '提示：内容清单位于 assets/data/content_manifest.json',
                      style: TextStyle(fontSize: 10, color: AppColors.muted),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
