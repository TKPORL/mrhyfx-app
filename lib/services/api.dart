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
    final raw = Uri.parse('https://raw.githubusercontent.com/$repoName/main/$path?cb=$cb');
    final pages = Uri.parse(repoName == repo
        ? 'https://tkporl.github.io/mrhyfx/$path?cb=$cb'
        : 'https://tkporl.github.io/$repoName/$path?cb=$cb');
    // 2026-12-07：全部改为 Pages 优先。raw.githubusercontent.com 在国内常年被墙，
    //   表现是站长反馈的「公告显示暂无」「收藏/最近浏览要等很久」「首次进入一直转圈」。
    // 实测：两条线都支持 gzip，app-games.json 压缩后 373KB(Pages) vs 367KB(raw)，
    //   体积几乎一样；差别只在可达性 —— raw 在国内常被墙，要干等 8 秒超时才切备用线，
    //   这就是「首次进入一直转圈」的来源。所以统一 Pages 优先。
    // 代价：Pages 部署有几分钟延迟，新帖晚几分钟出现，可接受。
    return [pages, raw];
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

  /// 先读磁盘缓存（默认 6 小时），过期或缺失才走网络并回写。
  /// [onProgress] 只在真正走网络时回调：(已收字节, 总字节)；总字节为 0 表示服务端没给长度。
  static Future<dynamic> cachedRawJson(String repoName, String path,
      {Duration ttl = const Duration(hours: 6),
      bool force = false,
      void Function(int received, int total)? onProgress}) async {
    final key = '${repoName.replaceAll('/', '_')}__${path.replaceAll('/', '_')}';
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
      http.Client? client;
      try {
        // 2026-12-07：改用流式请求，边下边报进度（http.get 一次性返回，拿不到进度）
        client = http.Client();
        final resp = await client
            .send(http.Request('GET', u))
            .timeout(const Duration(seconds: 15));
        if (resp.statusCode != 200) {
          client.close();
          continue;
        }
        final total = resp.contentLength ?? 0;
        final buf = <int>[];
        await for (final chunk in resp.stream) {
          buf.addAll(chunk);
          onProgress?.call(buf.length, total);
        }
        client.close();
        // 下载完成先报满，UI 借此切到「正在整理…」，避免卡在 98% 看起来像卡死
        onProgress?.call(total > 0 ? total : buf.length, total > 0 ? total : buf.length);
        return jsonDecode(utf8.decode(buf));
      } catch (_) {
        try { client?.close(); } catch (_) {}
      }
    }
    return null;
  }
}
