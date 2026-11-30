import 'dart:convert';
import 'package:http/http.dart' as http;
import 'cache.dart';

class Api {
  static const repo = 'TKPORL/mrhyfx';
  static const appRepo = 'TKPORL/mrhyfx-app';

  /// 同一份数据的两条线路：
  ///   raw.githubusercontent.com 更新快，但国内常被墙；
  ///   tkporl.github.io 与网站同域、可达性好，但部署有几分钟延迟。
  /// 依次尝试，任意一条 200 即返回。
  static List<Uri> _urls(String repoName, String path) {
    final cb = DateTime.now().millisecondsSinceEpoch;
    final list = <Uri>[
      Uri.parse('https://raw.githubusercontent.com/$repoName/main/$path?cb=$cb'),
    ];
    if (repoName == repo) {
      list.add(Uri.parse('https://tkporl.github.io/mrhyfx/$path?cb=$cb'));
    }
    return list;
  }

  static Future<http.Response?> _get(
      String repoName, String path, Duration timeout) async {
    for (final u in _urls(repoName, path)) {
      try {
        final r = await http.get(u).timeout(timeout);
        if (r.statusCode == 200) return r;
      } catch (_) {}
    }
    return null;
  }

  static Future<Map<String, dynamic>?> json(String repoName, String path) async {
    try {
      final res = await _get(repoName, path, const Duration(seconds: 8));
      if (res == null) return null;
      final v = jsonDecode(utf8.decode(res.bodyBytes));
      return v is Map<String, dynamic> ? v : null;
    } catch (_) {
      return null;
    }
  }

  /// 先读磁盘缓存（默认 6 小时），过期或缺失才走网络并回写
  static Future<dynamic> cachedRawJson(String repoName, String path,
      {Duration ttl = const Duration(hours: 6), bool force = false}) async {
    final key = '${repoName.replaceAll('/', '_')}__${path.replaceAll('/', '_')}';
    if (!force) {
      final hit = await Cache.read(key, ttl: ttl);
      if (hit != null) return hit;
    }
    final fresh = await rawJson(repoName, path);
    if (fresh != null) await Cache.write(key, fresh);
    if (fresh != null) return fresh;
    // 网络失败：退回任意年龄的旧缓存，总比空列表好
    return Cache.read(key, ttl: const Duration(days: 3650));
  }

  static Future<dynamic> rawJson(String repoName, String path) async {
    try {
      final res = await _get(repoName, path, const Duration(seconds: 10));
      if (res == null) return null;
      return jsonDecode(utf8.decode(res.bodyBytes));
    } catch (_) {
      return null;
    }
  }
}
