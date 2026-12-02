// 网页版自测小工具（开发辅助，不参与 App 打包）。
//
// 用 Chrome DevTools Protocol 打开网页版、等待渲染、抓图并回读页面状态，
// 用来在没有 iPad 的情况下验证「能不能启动 / 播放器能不能加载 / 有没有报错」。
//
// 用法：
//   1. 先起一个静态服务器：powershell -File tools\serve_web.ps1
//   2. 起一个开了调试端口的 Chrome：
//      chrome --headless=new --remote-debugging-port=9222 --user-data-dir=...
//   3. dart run tools/webtest/cdp_probe.dart <url> <out.png> [waitMs] [tapX,tapY]
//
// 说明：仅用于开发验证，依赖 dart:io 的 WebSocket，不会进入 App 代码。

import 'dart:async';
import 'dart:convert';
import 'dart:io';

Future<void> main(List<String> args) async {
  final String url = args.isNotEmpty ? args[0] : 'http://127.0.0.1:8099/';
  final String outPath = args.length > 1 ? args[1] : 'build/webtest/shot.png';
  final int waitMs = args.length > 2 ? int.tryParse(args[2]) ?? 12000 : 12000;
  final String? tap = args.length > 3 ? args[3] : null;

  // 调试端口可用环境变量覆盖（本机 9222 被占用时用这个）。
  final int cdpPort = int.tryParse(Platform.environment['CDP_PORT'] ?? '') ?? 9222;
  final Cdp cdp = await Cdp.connect(cdpPort);
  try {
    await cdp.send('Page.enable');
    await cdp.send('Runtime.enable');
    await cdp.send('Log.enable');
    await cdp.send('Emulation.setDeviceMetricsOverride', <String, dynamic>{
      'width': 834,
      'height': 1194,
      'deviceScaleFactor': 2,
      'mobile': true,
    });

    final Future<void> loaded = cdp.waitFor('Page.loadEventFired');
    await cdp.send('Page.navigate', <String, dynamic>{'url': url});
    await loaded.timeout(
      const Duration(seconds: 20),
      onTimeout: () => stdout.writeln('[warn] load event timeout'),
    );

    await Future<void>.delayed(Duration(milliseconds: waitMs));

    // 可选：在点击之前注入一段页面 JS（用 PROBE_PRE_JS 传入），
    // 例如挂钩 createObjectURL / HTMLAudioElement.play 来观察播放行为。
    final String? pre = Platform.environment['PROBE_PRE_JS'];
    if (pre != null && pre.isNotEmpty) {
      await cdp.evaluate(pre);
      stdout.writeln('[info] pre-js injected');
    }

    if (tap != null) {
      // 支持多步点击：用分号分隔多组坐标，例如 "148,408;200,265"
      // 每一步可以用 "x,y:毫秒" 单独指定长按时长，例如 "417,431:3000"；
      // 没写则用 LONGPRESS_MS 环境变量的值（0 = 普通点击）。
      final int defaultHold =
          int.tryParse(Platform.environment['LONGPRESS_MS'] ?? '') ?? 0;
      for (final String step in tap.split(';')) {
        final List<String> halves = step.split(':');
        final List<String> parts = halves[0].split(',');
        final double x = double.parse(parts[0]);
        final double y = double.parse(parts[1]);
        final int hold = halves.length > 1
            ? int.tryParse(halves[1]) ?? 0
            : defaultHold;
        await cdp.send('Input.dispatchMouseEvent', <String, dynamic>{
          'type': 'mousePressed',
          'x': x,
          'y': y,
          'button': 'left',
          'clickCount': 1,
        });
        if (hold > 0) {
          await Future<void>.delayed(Duration(milliseconds: hold));
        }
        await cdp.send('Input.dispatchMouseEvent', <String, dynamic>{
          'type': 'mouseReleased',
          'x': x,
          'y': y,
          'button': 'left',
          'clickCount': 1,
        });
        stdout.writeln('[info] tapped at $x,$y${hold > 0 ? ' (hold ${hold}ms)' : ''}');
        await Future<void>.delayed(const Duration(milliseconds: 5000));
      }
      await Future<void>.delayed(const Duration(milliseconds: 12000));
    }

    final Map<String, dynamic> probe = await cdp.evaluate('''(() => {
      const glass = document.querySelector('flt-glass-pane') || document.querySelector('flutter-view');
      const splash = document.getElementById('app-splash');
      return {
        title: document.title,
        hasFlutterView: !!glass,
        splashStillThere: !!splash,
        bodyClasses: document.body.className,
        canvases: document.querySelectorAll('canvas').length,
        iframes: Array.from(document.querySelectorAll('iframe')).map(f => f.src).slice(0, 3),
        localStorageKeys: Object.keys(window.localStorage),
        storedDb: (window.localStorage.getItem('english_paradise_db_v2') || '').slice(0, 160),
        devicePixelRatio: window.devicePixelRatio,
        viewport: [window.innerWidth, window.innerHeight],
      };
    })()''');
    stdout.writeln('[probe] ${jsonEncode(probe)}');

    // 可选：额外跑一段页面内 JS（用 PROBE_EXTRA_JS 传入），用于排查接口 / 图片加载。
    final String? extra = Platform.environment['PROBE_EXTRA_JS'];
    if (extra != null && extra.isNotEmpty) {
      final Map<String, dynamic> extraResult = await cdp.evaluate(extra);
      stdout.writeln('[extra] ${jsonEncode(extraResult)}');
    }

    final Map<String, dynamic> shot = await cdp.send('Page.captureScreenshot', <String, dynamic>{
      'format': 'png',
    });
    final Object? data =
        (shot['result'] as Map<String, dynamic>?)?['data'];
    if (data is! String) {
      throw StateError('截图失败：${jsonEncode(shot)}');
    }
    final File out = File(outPath);
    await out.parent.create(recursive: true);
    await out.writeAsBytes(base64Decode(data));
    stdout.writeln('[ok] screenshot -> ${out.path}');

    // 可选：断网重载，验证 Service Worker 离线缓存是否真的能撑住。
    if ((Platform.environment['PROBE_OFFLINE_RELOAD'] ?? '') == '1') {
      await cdp.send('Network.enable');
      await cdp.send('Network.emulateNetworkConditions', <String, dynamic>{
        'offline': true,
        'latency': 0,
        'downloadThroughput': 0,
        'uploadThroughput': 0,
      });
      final Future<void> reloaded = cdp.waitFor('Page.loadEventFired');
      await cdp.send('Page.reload', <String, dynamic>{'ignoreCache': false});
      await reloaded.timeout(
        const Duration(seconds: 20),
        onTimeout: () => stdout.writeln('[warn] offline reload timeout'),
      );
      await Future<void>.delayed(const Duration(seconds: 12));
      final Map<String, dynamic> offlineProbe = await cdp.evaluate('''(() => ({
        href: location.href,
        hasFlutterView: !!document.querySelector('flt-glass-pane'),
        splashStillThere: !!document.getElementById('app-splash'),
        bodyClasses: document.body.className,
      }))()''');
      stdout.writeln('[offline] ${jsonEncode(offlineProbe)}');
      final Map<String, dynamic> offlineShot = await cdp.send(
        'Page.captureScreenshot',
        <String, dynamic>{'format': 'png'},
      );
      final Object? offlineData =
          (offlineShot['result'] as Map<String, dynamic>?)?['data'];
      if (offlineData is String) {
        final File offlineFile = File(
          outPath.replaceAll('.png', '_offline.png'),
        );
        await offlineFile.writeAsBytes(base64Decode(offlineData));
        stdout.writeln('[ok] offline screenshot -> ${offlineFile.path}');
      }
    }
  } finally {
    cdp.close();
  }
}

/// 极简 CDP 客户端：浏览器级 WebSocket + 扁平会话。
class Cdp {
  Cdp._(this._socket, this._sessionId) {
    _socket.listen((Object? data) {
      final Map<String, dynamic> message =
          jsonDecode(data as String) as Map<String, dynamic>;
      final Object? id = message['id'];
      if (id is int) {
        final Completer<Map<String, dynamic>>? completer = _pending.remove(id);
        completer?.complete(message);
        return;
      }
      final String method = message['method'] as String? ?? '';
      for (final Completer<void> waiter
          in List<Completer<void>>.from(_waiters[method] ?? const <Completer<void>>[])) {
        if (!waiter.isCompleted) waiter.complete();
      }
      final String text = jsonEncode(message);
      stdout.writeln('[event] ${text.length > 400 ? '${text.substring(0, 400)}…' : text}');
    });
  }

  final WebSocket _socket;
  String? _sessionId;
  final Map<int, Completer<Map<String, dynamic>>> _pending =
      <int, Completer<Map<String, dynamic>>>{};
  final Map<String, List<Completer<void>>> _waiters =
      <String, List<Completer<void>>>{};
  int _nextId = 0;

  static Future<Cdp> connect(int port) async {
    final HttpClient client = HttpClient();
    final HttpClientRequest request = await client
        .getUrl(Uri.parse('http://127.0.0.1:$port/json/version'));
    final HttpClientResponse response = await request.close();
    final Map<String, dynamic> version =
        jsonDecode(await response.transform(utf8.decoder).join())
            as Map<String, dynamic>;
    final Uri wsUrl = Uri.parse(version['webSocketDebuggerUrl'] as String);
    final WebSocket socket = await WebSocket.connect(wsUrl.toString());
    final Cdp cdp = Cdp._(socket, null);

    // 新建一个页面并挂上扁平会话，后续命令都带 sessionId。
    final Map<String, dynamic> created =
        await cdp.send('Target.createTarget', <String, dynamic>{
      'url': 'about:blank',
    });
    final String targetId = created['result']['targetId'] as String;
    final Map<String, dynamic> attached =
        await cdp.send('Target.attachToTarget', <String, dynamic>{
      'targetId': targetId,
      'flatten': true,
    });
    cdp._sessionId = attached['result']['sessionId'] as String;

    return cdp;
  }

  Future<void> waitFor(String method) {
    final Completer<void> completer = Completer<void>();
    _waiters.putIfAbsent(method, () => <Completer<void>>[]).add(completer);
    return completer.future;
  }

  Future<Map<String, dynamic>> send(
    String method, [
    Map<String, dynamic>? params,
  ]) {
    final int id = ++_nextId;
    final Completer<Map<String, dynamic>> completer =
        Completer<Map<String, dynamic>>();
    _pending[id] = completer;
    _socket.add(jsonEncode(<String, dynamic>{
      'id': id,
      'method': method,
      if (params != null) 'params': params,
      if (_sessionId != null) 'sessionId': _sessionId,
    }));
    return completer.future.timeout(
      const Duration(seconds: 30),
      onTimeout: () {
        _pending.remove(id);
        return <String, dynamic>{'error': 'timeout: $method'};
      },
    );
  }

  Future<Map<String, dynamic>> evaluate(String expression) async {
    final Map<String, dynamic> reply = await send(
      'Runtime.evaluate',
      <String, dynamic>{
        'expression': expression,
        'returnByValue': true,
        'awaitPromise': true,
      },
    );
    final Map<String, dynamic>? result = reply['result'];
    final Object? value = result?['result']?['value'];
    return value is Map<String, dynamic> ? value : <String, dynamic>{'raw': value};
  }

  void close() => _socket.close();
}
