import 'dart:async';
import 'dart:js_interop';

import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

/// 网页版音频仓库：跟读录音的音频本体存放在浏览器 IndexedDB 里。
///
/// 为什么不放 localStorage：localStorage 每个来源只有约 5MB，装不下几段录音，
/// 而且只能存字符串；IndexedDB 可以直接存 Blob，容量按浏览器配额分配
/// （通常几百 MB），适合动画、音频这类二进制内容。
///
/// 录音的元数据（时间、任务）仍然走 `DbHelper`，这里只负责音频本体。
/// 本文件只在 Web 端编译（`recording_store_web.dart` 引用）。
class WebAudioStore {
  WebAudioStore._();

  static const String _dbName = 'english_paradise_media';
  static const String _storeName = 'recordings';

  static Future<web.IDBDatabase>? _opening;

  static Future<web.IDBDatabase> _database() {
    return _opening ??= _open();
  }

  /// 打开数据库，并保证音频仓库一定存在。
  ///
  /// 为什么要「先打开再检查」：IndexedDB 的建表只在版本升级回调里执行，
  /// 万一数据库被以别的版本/别的方式创建过而没有这张表，就再也补不上了。
  /// 所以先按现有版本打开，缺表就关闭并以 version + 1 重开，触发升级回调补建。
  static Future<web.IDBDatabase> _open() async {
    web.IDBDatabase db = await _openOnce(null);
    if (!db.objectStoreNames.contains(_storeName)) {
      final int nextVersion = db.version + 1;
      db.close();
      db = await _openOnce(nextVersion);
    }
    return db;
  }

  static Future<web.IDBDatabase> _openOnce(int? version) {
    final Completer<web.IDBDatabase> completer = Completer<web.IDBDatabase>();
    final web.IDBOpenDBRequest request = version == null
        ? web.window.indexedDB.open(_dbName)
        : web.window.indexedDB.open(_dbName, version);

    request.onupgradeneeded = ((web.Event event) {
      final web.IDBDatabase db = request.result as web.IDBDatabase;
      if (!db.objectStoreNames.contains(_storeName)) {
        db.createObjectStore(_storeName);
      }
    }).toJS;

    request.onsuccess = ((web.Event event) {
      if (!completer.isCompleted) {
        completer.complete(request.result as web.IDBDatabase);
      }
    }).toJS;

    request.onerror = ((web.Event event) {
      if (!completer.isCompleted) {
        completer.completeError(StateError('浏览器本地存储不可用'));
      }
    }).toJS;

    // 被其它标签页占用而阻塞时也要给出结果，避免一直等待。
    request.onblocked = ((web.Event event) {
      if (!completer.isCompleted) {
        completer.completeError(StateError('浏览器本地存储被占用'));
      }
    }).toJS;

    return completer.future;
  }

  /// 保存一段音频（Blob 由浏览器直接结构化克隆进 IndexedDB）。
  static Future<void> put(String key, web.Blob blob) async {
    final web.IDBDatabase db = await _database();
    final web.IDBObjectStore store = db
        .transaction(_storeName.toJS, 'readwrite')
        .objectStore(_storeName);
    final Completer<void> completer = Completer<void>();
    final web.IDBRequest request = store.put(blob, key.toJS);
    request.onsuccess = ((web.Event event) {
      if (!completer.isCompleted) completer.complete();
    }).toJS;
    request.onerror = ((web.Event event) {
      if (!completer.isCompleted) {
        completer.completeError(StateError('录音保存失败'));
      }
    }).toJS;
    return completer.future;
  }

  /// 取出一段音频并生成可直接播放的对象地址（blob: 开头，只在本次会话有效）。
  static Future<String?> objectUrl(String key) async {
    final web.IDBDatabase db = await _database();
    final web.IDBObjectStore store = db
        .transaction(_storeName.toJS, 'readonly')
        .objectStore(_storeName);
    final Completer<String?> completer = Completer<String?>();
    final web.IDBRequest request = store.get(key.toJS);
    request.onsuccess = ((web.Event event) {
      if (completer.isCompleted) return;
      final JSAny? value = request.result;
      if (value == null) {
        debugPrint('IndexedDB 里查不到音频: $key');
        completer.complete(null);
        return;
      }
      try {
        // 存进去的是 Blob，这里只需要一个 JSObject 交给 createObjectURL。
        completer.complete(web.URL.createObjectURL(value as JSObject));
      } catch (error) {
        debugPrint('生成录音播放地址失败: $error');
        completer.complete(null);
      }
    }).toJS;
    request.onerror = ((web.Event event) {
      if (!completer.isCompleted) completer.complete(null);
    }).toJS;
    return completer.future;
  }

  static Future<void> delete(String key) async {
    final web.IDBDatabase db = await _database();
    final web.IDBObjectStore store = db
        .transaction(_storeName.toJS, 'readwrite')
        .objectStore(_storeName);
    final Completer<void> completer = Completer<void>();
    final web.IDBRequest request = store.delete(key.toJS);
    request.onsuccess = ((web.Event event) {
      if (!completer.isCompleted) completer.complete();
    }).toJS;
    request.onerror = ((web.Event event) {
      if (!completer.isCompleted) completer.complete();
    }).toJS;
    return completer.future;
  }
}
