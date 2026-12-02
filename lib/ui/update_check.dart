import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../services/api.dart';
import '../services/app_meta.dart';
import 'theme.dart';

/// 启动检查更新：拉 version.json → 比对 versionCode → 弹窗 → 多源探测后打开下载。
/// 任何失败都静默，不影响正常使用；全部源探测失败时回退第一条。
class UpdateCheck {
  static bool _shown = false;

  static Future<void> run(BuildContext context) async {
    if (_shown) return;
    try {
      final v = await Api.json(Api.appRepo, 'version.json');
      if (v == null) return;

      final minCode = int.tryParse('${v['minVersionCode'] ?? ''}') ?? 0;
      final force = v['forceUpdate'] == true;
      final remote = (v['version'] ?? '').toString().trim();
      final main = (v['apk'] ?? '').toString().trim();
      final msg = (v['updateMsg'] ?? '').toString().trim();

      final urls = <String>[];
      if (main.isNotEmpty) urls.add(main);
      for (final u in ((v['updateUrls'] as List?) ?? const [])) {
        final s = u.toString().trim();
        if (s.isNotEmpty && !urls.contains(s)) urls.add(s);
      }
      if (urls.isEmpty) return;

      final needForce = force && minCode > 0 && kAppVersionCode < minCode;
      final needHint = remote.isNotEmpty && _cmp(remote, kAppVersion) > 0;
      if (!needForce && !needHint) return;
      if (!context.mounted) return;

      _shown = true;
      final go = await _dialog(
        context,
        remote: remote,
        force: needForce,
        msg: msg,
        notes: ((v['notes'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList(),
      );
      if (go) await _pickAndOpen(urls);
    } catch (_) {}
  }

  /// 语义比较：1.0.10 > 1.0.9
  static int _cmp(String a, String b) {
    List<int> parts(String s) => s
        .split('.')
        .map((e) => int.tryParse(e.replaceAll(RegExp(r'[^0-9].*$'), '')) ?? 0)
        .toList();
    final x = parts(a);
    final y = parts(b);
    for (var i = 0; i < 4; i++) {
      final p = i < x.length ? x[i] : 0;
      final q = i < y.length ? y[i] : 0;
      if (p != q) return p.compareTo(q);
    }
    return 0;
  }

  /// 逐条探测（Range 只取 1 字节，单条 3 秒）；全挂回退第一条
  static Future<void> _pickAndOpen(List<String> urls) async {
    if (urls.isEmpty) return;
    if (urls.length == 1) {
      await launchUrl(Uri.parse(urls.first),
          mode: LaunchMode.externalApplication);
      return;
    }
    for (final u in urls) {
      if (await _reachable(u)) {
        await launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication);
        return;
      }
    }
    await launchUrl(Uri.parse(urls.first),
        mode: LaunchMode.externalApplication);
  }

  static Future<bool> _reachable(String url) async {
    try {
      final r = await http
          .get(Uri.parse(url), headers: {'Range': 'bytes=0-0'})
          .timeout(const Duration(seconds: 3));
      final ct = (r.headers['content-type'] ?? '').toLowerCase();
      return r.statusCode >= 200 &&
          r.statusCode < 400 &&
          !ct.contains('text/html');
    } catch (_) {
      return false;
    }
  }

  /// 返回 true 表示用户点了「立即更新」
  static Future<bool> _dialog(
    BuildContext context, {
    required String remote,
    required bool force,
    required String msg,
    required List<String> notes,
  }) async {
    final r = await showDialog<bool>(
      context: context,
      barrierDismissible: !force,
      builder: (c) => PopScope(
        canPop: !force,
        child: Dialog(
          backgroundColor: T.card,
          insetPadding:
              const EdgeInsets.symmetric(horizontal: 26, vertical: 60),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: T.ac.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                          force
                              ? Icons.lock_clock_rounded
                              : Icons.system_update_rounded,
                          size: 18,
                          color: T.ac),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(force ? '需要更新后才能继续' : '发现新版本',
                              style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: T.tx)),
                          const SizedBox(height: 2),
                          Text(
                              'v$kAppVersion → v${remote.isEmpty ? '新版本' : remote}',
                              style:
                                  TextStyle(fontSize: 11.5, color: T.tx3)),
                        ],
                      ),
                    ),
                    if (!force)
                      GestureDetector(
                        onTap: () => Navigator.pop(c, false),
                        behavior: HitTestBehavior.opaque,
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: Icon(Icons.close_rounded,
                              size: 19, color: T.tx3),
                        ),
                      ),
                  ],
                ),
                if (msg.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(msg,
                      style: TextStyle(
                          fontSize: 13, height: 1.6, color: T.tx2)),
                ],
                if (notes.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(11, 10, 11, 10),
                    decoration: BoxDecoration(
                      color: T.card2.withOpacity(0.5),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final n in notes.take(8))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 3),
                            child: Text('· $n',
                                style: TextStyle(
                                    fontSize: 12,
                                    height: 1.5,
                                    color: T.tx2)),
                          ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                GestureDetector(
                  onTap: () => Navigator.pop(c, true),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: T.ac,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: Text(force ? '立即更新' : '立即下载',
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: Colors.black)),
                    ),
                  ),
                ),
                if (!force) ...[
                  const SizedBox(height: 6),
                  Center(
                    child: GestureDetector(
                      onTap: () => Navigator.pop(c, false),
                      behavior: HitTestBehavior.opaque,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        child: Text('稍后再说',
                            style: TextStyle(fontSize: 12.5, color: T.tx3)),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
    return r == true;
  }
}
