import 'package:flutter/foundation.dart';

/// 图片请求头：B 站图床（hdslb.com）会校验 Referer，原生端带上更稳。
///
/// Web 端不能用：浏览器把 Referer 列为禁止修改的请求头，带上它反而会让
/// 请求变成跨域预检并失败；而 hdslb 已经返回 `Access-Control-Allow-Origin: *`，
/// 直接请求就能拿到图。
const Map<String, String> bilibiliImageHeaders = kIsWeb
    ? <String, String>{}
    : <String, String>{'Referer': 'https://www.bilibili.com/'};
