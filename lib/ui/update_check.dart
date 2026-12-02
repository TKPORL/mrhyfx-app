import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/api.dart';
import '../services/app_meta.dart';
import 'theme.dart';

/// 启动检查更新：拉 version.json → 比版本 → 弹更新框。
/// 全部失败都静默，不影响正常使用。
class UpdateCheck {
  static bool _shown = false;

  static Future<void> run(BuildContext context) async {
    if (_shown) return;
    try {
      final v = await Api.json(Api.appRepo, 'version.json');
      if (v == null) return;
      final remote = (v['version'] ?? '').toString().trim();
      final apk = (v['apk'] ?? '').toString().trim();
      if (remote.isEmpty || apk.isEmpty) return;
      if (_cmp(remote, kAppVersion) <= 0) return;
      if (!context.mounted) return;
      _shown = true;
      await _dialog(context, remote, apk, v['force'] == true,
          ((v['notes'] as List?) ?? const []).map((e) => e.toString()).toList());
    } catch (_) {}
  }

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

  static Future<void> _dialog(
    BuildContext context,
    String version,
    String apk,
    bool force,
    List<String> notes,
  ) async {
    await showDialog(
      context: context,
      barrierDismissible: !force,
      builder: (c) => PopScope(
        canPop: !force,
        child: Dialog(
          backgroundColor: T.card,
          insetPadding: const EdgeInsets.symmetric(horizontal: 26, vertical: 60),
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
                      child: Icon(Icons.system_update_rounded,
                          size: 18, color: T.ac),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('发现新版本',
                              style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: T.tx)),
                          const SizedBox(height: 2),
                          Text('v$kAppVersion → v$version',
                              style: TextStyle(fontSize: 11.5, color: T.tx3)),
                        ],
                      ),
                    ),
                    if (!force)
                      GestureDetector(
                        onTap: () => Navigator.pop(c),
                        behavior: HitTestBehavior.opaque,
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: Icon(Icons.close_rounded,
                              size: 19, color: T.tx3),
                        ),
                      ),
                  ],
                ),
                if (notes.isNotEmpty) ...[
                  const SizedBox(height: 14),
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
                  onTap: () => launchUrl(Uri.parse(apk),
                      mode: LaunchMode.externalApplication),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: T.ac,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: Text('立即下载',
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
                      onTap: () => Navigator.pop(c),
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
  }
}
