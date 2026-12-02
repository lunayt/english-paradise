/// 本地数据库入口（按平台自动选择实现）。
///
/// - 手机 / 平板原生版：SQLite（sqflite），文件存在 App 私有目录，
///   见 `db_helper_io.dart`；
/// - 网页版（iPad Safari / 添加到主屏幕）：浏览器内置存储，
///   结构化数据进 localStorage，见 `db_helper_web.dart`。
///
/// 两个实现暴露**完全一致**的 API（排序、过滤、主键语义都对齐），
/// 因此页面、StudyService、ContentRepository 都不需要区分平台。
library;

export 'db_helper_io.dart' if (dart.library.js_interop) 'db_helper_web.dart';
