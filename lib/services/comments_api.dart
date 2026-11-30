import 'dart:convert';

import 'package:http/http.dart' as http;

import 'api.dart';

/// 一条 APP 留言（复用网站 comments 表，url 固定为 /qzt.html）
class AppComment {
  final String id;
  final String? pid;
  final String nick;
  final String content;
  final bool isAdmin;
  final bool pinned;
  final DateTime? createdAt;

  const AppComment({
    required this.id,
    required this.nick,
    required this.content,
    this.pid,
    this.isAdmin = false,
    this.pinned = false,
    this.createdAt,
  });

  factory AppComment.fromJson(Map<String, dynamic> j) {
    DateTime? t;
    final raw = (j['created_at'] ?? '').toString();
    if (raw.isNotEmpty) t = DateTime.tryParse(raw)?.toLocal();
    return AppComment(
      id: (j['id'] ?? '').toString(),
      pid: j['pid'] == null ? null : j['pid'].toString(),
      nick: (j['nick'] ?? '匿名').toString(),
      content: (j['content'] ?? '').toString(),
      isAdmin: j['is_admin'] == true,
      pinned: j['pinned'] == true,
      createdAt: t,
    );
  }
}

class CommentPageData {
  final List<AppComment> list;
  final int total;
  const CommentPageData(this.list, this.total);
}

/// 求助帖评论区：读写网站现有的 Supabase comments 表。
/// 配置来自 site.json 的 comments（url / anonKey / enabled），与网页同一份数据。
class CommentsApi {
  /// 与网页求助帖评论区保持一致
  static const path = '/qzt.html';

  static Map<String, String>? _cfg;

  static Future<Map<String, String>?> _config() async {
    if (_cfg != null) return _cfg;
    final site = await Api.cachedRawJson(
      'TKPORL/mrhyfx',
      'site.json',
      ttl: const Duration(hours: 1),
    );
    if (site is! Map) return null;
    final c = site['comments'];
    if (c is! Map || c['enabled'] != true) return null;
    final url = (c['url'] ?? '').toString();
    final key = (c['anonKey'] ?? '').toString();
    if (url.isEmpty || key.isEmpty) return null;
    _cfg = {'url': url, 'key': key};
    return _cfg;
  }

  static Map<String, String> _headers(String key, {bool count = false}) => {
        'apikey': key,
        'Authorization': 'Bearer $key',
        'Content-Type': 'application/json',
        if (count) 'Prefer': 'count=exact',
      };

  /// 按 id 批量补拉（分页时父评论可能不在当前页，楼层会散）
  static Future<List<AppComment>> fetchByIds(List<String> ids) async {
    final uniq = ids.toSet().take(30).toList();
    if (uniq.isEmpty) return [];
    final cfg = await _config();
    if (cfg == null) return [];
    final uri = Uri.parse('${cfg['url']}/rest/v1/comments').replace(
      queryParameters: {
        'select': 'id,pid,nick,content,is_admin,pinned,created_at',
        'id': 'in.(${uniq.join(',')})',
      },
    );
    final res = await http
        .get(uri, headers: _headers(cfg['key']!))
        .timeout(const Duration(seconds: 12));
    if (res.statusCode != 200) return [];
    final arr = jsonDecode(utf8.decode(res.bodyBytes));
    if (arr is! List) return [];
    return arr
        .whereType<Map>()
        .map((e) => AppComment.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  static Future<CommentPageData> fetch({int offset = 0, int limit = 30}) async {    final cfg = await _config();
    if (cfg == null) throw Exception('评论功能未配置或已关闭');
    final uri = Uri.parse('${cfg['url']}/rest/v1/comments').replace(
      queryParameters: {
        'url': 'eq.$path',
        'select': 'id,pid,nick,content,is_admin,pinned,created_at',
        'order': 'pinned.desc,created_at.desc',
        'limit': '$limit',
        'offset': '$offset',
      },
    );
    final res = await http
        .get(uri, headers: _headers(cfg['key']!, count: true))
        .timeout(const Duration(seconds: 12));
    // PostgREST 带 Prefer: count=exact 分页时返回 206 Partial Content，不是 200
    if (res.statusCode != 200 && res.statusCode != 206) {
      throw Exception('加载留言失败（HTTP ${res.statusCode}）');
    }
    final arr = jsonDecode(utf8.decode(res.bodyBytes));
    if (arr is! List) throw Exception('留言数据格式不正确');
    final list = arr
        .whereType<Map>()
        .map((e) => AppComment.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    var total = offset + list.length;
    final cr = res.headers['content-range'];
    if (cr != null && cr.contains('/')) {
      final t = int.tryParse(cr.split('/').last);
      if (t != null) total = t;
    }
    return CommentPageData(list, total);
  }

  static Future<void> post({
    required String nick,
    required String email,
    required String content,
    String? pid,
  }) async {
    final cfg = await _config();
    if (cfg == null) throw Exception('评论功能未配置或已关闭');
    final res = await http
        .post(
          Uri.parse('${cfg['url']}/rest/v1/rpc/guard_comment'),
          headers: _headers(cfg['key']!),
          body: jsonEncode({
            'p_url': path,
            'p_nick': nick,
            'p_email': email,
            'p_content': content,
            if (pid != null) 'p_pid': pid,
          }),
        )
        .timeout(const Duration(seconds: 12));
    dynamic body;
    try {
      body = jsonDecode(utf8.decode(res.bodyBytes));
    } catch (_) {
      body = null;
    }
    if (res.statusCode == 404) throw Exception('评论服务未部署，请联系站长');
    if (body is Map && body['ok'] == false) {
      throw Exception((body['error'] ?? '留言未通过检查').toString());
    }
    if (res.statusCode != 200) {
      final msg = body is Map ? (body['message'] ?? body['details'] ?? '') : '';
      throw Exception('发送失败（HTTP ${res.statusCode}）${msg == '' ? '' : '：$msg'}');
    }
  }
}
