import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'theme.dart';

/// 站内静态页在 APP 内打开（新手指南 / 游戏工具 / 网盘不限速等）。
/// 非本站链接仍交给系统浏览器。
Future<void> openSitePage(BuildContext context, String url) async {
  final u = Uri.tryParse(url);
  if (u == null) return;
  if (u.host == 'tkporl.github.io') {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => WebPage(url: url, title: siteTitle(url)),
      ),
    );
    return;
  }
  await launchUrl(u, mode: LaunchMode.externalApplication);
}

String siteTitle(String url) {
  if (url.contains('guide.html')) return '新手指南';
  if (url.contains('tools.html')) return '游戏工具';
  if (url.contains('download.html')) return '网盘不限速';
  if (url.contains('mianze.html')) return '免责声明';
  return '站点页面';
}

class WebPage extends StatefulWidget {
  final String url;
  final String title;
  const WebPage({super.key, required this.url, required this.title});
  @override
  State<WebPage> createState() => _WebPageState();
}

class _WebPageState extends State<WebPage> {
  late final WebViewController _c;
  int _progress = 0;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(T.bg)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (p) {
            if (mounted) setState(() => _progress = p);
          },
          onPageFinished: (_) {
            if (mounted) setState(() => _progress = 100);
          },
          onWebResourceError: (e) {
            if (mounted && e.isForMainFrame == true) {
              setState(() => _failed = true);
            }
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: T.bg,
      appBar: AppBar(
        backgroundColor: T.bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        foregroundColor: T.tx,
        titleSpacing: 4,
        title: Text(
          widget.title,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: T.tx,
            letterSpacing: -0.2,
          ),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.refresh_rounded, size: 20, color: T.tx2),
            tooltip: '刷新',
            onPressed: () {
              setState(() {
                _failed = false;
                _progress = 0;
              });
              _c.reload();
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _c),
          if (_progress < 100 && !_failed)
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: LinearProgressIndicator(
                value: _progress <= 0 ? null : _progress / 100,
                minHeight: 2,
                backgroundColor: Colors.transparent,
                color: T.ac,
              ),
            ),
          if (_failed) _errorView(),
        ],
      ),
    );
  }

  Widget _errorView() {
    return ColoredBox(
      color: T.bg,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.cloud_off_rounded, size: 30, color: T.tx3),
              const SizedBox(height: 12),
              Text('页面加载失败，可能是网络问题',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: T.tx2, height: 1.6)),
              const SizedBox(height: 16),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _pill('重试', () {
                    setState(() {
                      _failed = false;
                      _progress = 0;
                    });
                    _c.reload();
                  }),
                  const SizedBox(width: 10),
                  _pill('浏览器打开', () async {
                    await launchUrl(Uri.parse(widget.url),
                        mode: LaunchMode.externalApplication);
                  }, ghost: true),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pill(String text, VoidCallback onTap, {bool ghost = false}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(
          color: ghost ? Colors.transparent : T.ac.withOpacity(0.12),
          borderRadius: BorderRadius.circular(99),
          border: ghost ? Border.all(color: T.line, width: 0.8) : null,
        ),
        child: Text(text,
            style: TextStyle(
                fontSize: 12.5,
                color: ghost ? T.tx2 : T.ac,
                fontWeight: FontWeight.w600)),
      ),
    );
  }
}
