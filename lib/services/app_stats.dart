import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';

/// APP 埋点：打开 / 浏览 / 下载。
/// 只写数字，不带账号信息；同设备同事件服务端 1 分钟只记 1 次。
/// 任何失败都静默，不影响使用。
class AppStats {
  static String? _device;
  static Map<String, String>? _cfg;

  static Future<String> deviceId() async {
    if (_device != null) return _device!;
    final p = await SharedPreferences.getInstance();
    var v = p.getString('app_device_id');
    if (v == null || v.length < 8) {
      v = 'a${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}'
          '${Random().nextInt(1 << 31).toRadixString(36)}';
      await p.setString('app_device_id', v);
    }
    _device = v;
    return v;
  }

  static Future<Map<String, String>?> _config() async {
    if (_cfg != null) return _cfg;
    final site = await Api.cachedRawJson(
      'TKPORL/mrhyfx',
      'site.json',
      ttl: const Duration(hours: 1),
    );
    if (site is! Map) return null;
    final c = site['comments'];
    if (c is! Map) return null;
    final url = (c['url'] ?? '').toString();
    final key = (c['anonKey'] ?? '').toString();
    if (url.isEmpty || key.isEmpty) return null;
    _cfg = {'url': url, 'key': key};
    return _cfg;
  }

  static Future<void> track(String event, {String target = ''}) async {
    try {
      final cfg = await _config();
      if (cfg == null) return;
      final dev = await deviceId();
      await http
          .post(
            Uri.parse('${cfg['url']}/rest/v1/rpc/app_track'),
            headers: {
              'apikey': cfg['key']!,
              'Authorization': 'Bearer ${cfg['key']}',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'p_event': event,
              'p_target': target,
              'p_device': dev,
            }),
          )
          .timeout(const Duration(seconds: 8));
    } catch (_) {}
  }
}
