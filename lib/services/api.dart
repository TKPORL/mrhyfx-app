import 'dart:convert';
import 'dart:io';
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
    final raw = Uri.parse('https://raw.githubusercontent.com/$repoName/main/$path?cb=$cb');
    final pages = Uri.parse(repoName == repo
        ? 'https://tkporl.github.io/mrhyfx/$path?cb=$cb'
        : 'https://tkporl.github.io/$repoName/$path?cb=$cb');
    // 2026-12-07：三条线依次尝试 —— Pages → gh-proxy（国内加速）→ raw。
    //   raw.githubusercontent.com 在国内常年被墙，Pages 也时通时不通（站长手机实测公告空白），
    //   所以要有一条不依赖 GitHub 域名的线路兜底。gh-proxy 只是转发同一份公开 JSON，
    //   不涉及任何私密数据；介意可以删掉这一行。
    // 实测：两条 GitHub 线都支持 gzip，app-games.json 压缩后约 370KB，体积不是瓶颈，可达性才是。
    final proxy = Uri.parse(
        'https://gh-proxy.com/https://raw.githubusercontent.com/$repoName/main/$path?cb=$cb');
    return [pages, proxy, raw];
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

  static String _ckey(String repoName, String path) =>
      '${repoName.replaceAll('/', '_')}__${path.replaceAll('/', '_')}';

  /// 直接读磁盘缓存（不看是否过期，拿不到返回 null）。详情页「秒开」用。
  static Future<dynamic> cachePeek(String repoName, String path,
      {Duration ttl = const Duration(days: 7)}) async {
    try {
      return await Cache.read(_ckey(repoName, path), ttl: ttl);
    } catch (_) {
      return null;
    }
  }

  static Future<void> cachePut(String repoName, String path, dynamic data) async {
    try {
      await Cache.write(_ckey(repoName, path), data);
    } catch (_) {}
  }

  /// 带磁盘缓存的 json 小文件（app-links / announcements / version）：
  /// 命中缓存立刻返回，过期才走网络并回写。2026-12-17：让「我的」页首屏秒开不闪「暂无」。
  static Future<Map<String, dynamic>?> jsonCached(String repoName, String path,
      {Duration ttl = const Duration(hours: 12)}) async {
    final k = _ckey(repoName, path);
    try {
      final hit = await Cache.read(k, ttl: ttl);
      if (hit is Map) return hit.cast<String, dynamic>();
    } catch (_) {}
    final fresh = await json(repoName, path);
    if (fresh != null) {
      try { await Cache.write(k, fresh); } catch (_) {}
      return fresh;
    }
    // 网络失败：退回任意年龄的旧缓存，总比空好
    try {
      final stale = await Cache.read(k, ttl: const Duration(days: 3650));
      if (stale is Map) return stale.cast<String, dynamic>();
    } catch (_) {}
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

  /// 先读磁盘缓存（默认 6 小时），过期或缺失才走网络并回写。
  /// [onProgress] 只在真正走网络时回调：(已收字节, 总字节)；总字节为 0 表示服务端没给长度。
  static Future<dynamic> cachedRawJson(String repoName, String path,
      {Duration ttl = const Duration(hours: 6),
      bool force = false,
      void Function(int received, int total)? onProgress}) async {
    final key = _ckey(repoName, path);
    if (!force) {
      final hit = await Cache.read(key, ttl: ttl);
      if (hit != null) return hit;
    }
    final fresh = await rawJson(repoName, path, onProgress: onProgress);
    if (fresh != null) await Cache.write(key, fresh);
    if (fresh != null) return fresh;
    // 网络失败：退回任意年龄的旧缓存，总比空列表好
    return Cache.read(key, ttl: const Duration(days: 3650));
  }

  static Future<dynamic> rawJson(String repoName, String path,
      {void Function(int received, int total)? onProgress}) async {
    for (final u in _urls(repoName, path)) {
      final client = HttpClient();
      try {
        // 2026-12-07：用 dart:io 的 HttpClient 关掉自动解压，
        //   这样进度按「压缩后的原始字节」算才是真实的。
        //   用 http 包的话它内部先解压再交给流，已收字节会迅速超过总长度，
        //   进度条会瞬间冲到 100% 然后卡住 —— 站长反馈的「卡在 98%」就是这个。
        client.autoUncompress = false;
        client.connectionTimeout = const Duration(seconds: 6);
        final req = await client.getUrl(u); // u 本身就是 Uri（_urls 返回 List<Uri>），不能再 parse
        final resp = await req
            .close()
            .timeout(path == 'app-games.json'
                ? const Duration(seconds: 30)
                : const Duration(seconds: 7));
        if (resp.statusCode != 200) continue;
        final total = resp.contentLength > 0 ? resp.contentLength : 0;
        final raw = <int>[];
        await for (final chunk in resp) {
          raw.addAll(chunk);
          onProgress?.call(raw.length, total);
        }
        final isGzip = (resp.headers.value('content-encoding') ?? '').contains('gzip');
        final bytes = isGzip ? gzip.decode(raw) : raw;
        return jsonDecode(utf8.decode(bytes));
      } catch (_) {
        // 这条线失败，试下一条
      } finally {
        client.close(force: true);
      }
    }
    return null;
  }
}
