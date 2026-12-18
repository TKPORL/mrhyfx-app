import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/api.dart';
import 'theme.dart';
import 'web_page.dart';

/// 站内三篇长文（指南 / 工具 / 下载）的 APP 原生渲染。
/// 内容来自网站生成的 app-articles.json，样式走 APP 自己的 token，不照搬网页。
class ArticlePage extends StatefulWidget {
  final String kind;
  const ArticlePage({super.key, required this.kind});

  @override
  State<ArticlePage> createState() => _ArticlePageState();
}

class _ArticlePageState extends State<ArticlePage> {
  List<Map<String, dynamic>> _blocks = [];
  final Map<String, GlobalKey> _anchors = {};
  String _title = '';
  bool _loading = true;
  String? _err;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _err = null;
    });
    try {
      final data = await Api.rawJson(Api.repo, 'app-articles.json');
      final arts = data is Map ? data['articles'] : null;
      final art = arts is Map ? arts[widget.kind] : null;
      if (art is! Map) throw Exception('内容还没生成');
      final list = ((art['blocks'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      if (!mounted) return;
      _anchors.clear();
      for (final b in list) {
        final t = (b['t'] ?? '').toString();
        if (t == 'h2') {
          final x = (b['x'] ?? '').toString();
          final badge = (b['badge'] ?? '').toString();
          final k = GlobalKey();
          _anchors['h2:$x'] = k;
          if (badge.isNotEmpty) _anchors['badge:$badge'] = k;
        } else if (t == 'h3') {
          _anchors['h3:${b['x']}'] = GlobalKey();
        }
      }
      setState(() {
        _title = (art['title'] ?? '').toString();
        _blocks = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _err = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  /// 2026-12-18：多链接工具弹窗——底部弹出「选择要访问的版本」，选完再打开。
  Future<void> _pickLink(String name, List<Map<String, String>> options) async {
    final opts = options
        .where((o) => (o['url'] ?? '').isNotEmpty)
        .toList();
    if (opts.isEmpty) return;
    if (opts.length == 1) {
      await _openLink(opts.first['url']!);
      return;
    }
    final picked = await showModalBottomSheet<Map<String, String>>(
      context: context,
      backgroundColor: T.card,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (c) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 12, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name.isEmpty ? '选择要访问的版本' : name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: T.tx)),
                        const SizedBox(height: 2),
                        Text('选择要访问的版本',
                            style: TextStyle(fontSize: 12, color: T.tx3)),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: () => Navigator.pop(c),
                    behavior: HitTestBehavior.opaque,
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Icon(Icons.close_rounded, size: 20, color: T.tx3),
                    ),
                  ),
                ],
              ),
            ),
            for (final o in opts)
              ListTile(
                title: Text((o['label'] ?? '').isEmpty ? '打开' : o['label']!,
                    style: TextStyle(fontSize: 14, color: T.tx)),
                trailing: Icon(Icons.open_in_new_rounded, size: 16, color: T.tx3),
                onTap: () => Navigator.pop(c, o),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (picked == null) return;
    await _openLink(picked['url'] ?? '');
  }

  Future<void> _openLink(String url) async {
    if (url.isEmpty || url.startsWith('#')) return;
    final abs = url.startsWith('http')
        ? url
        : 'https://tkporl.github.io/mrhyfx/${url.replaceFirst(RegExp(r'^/'), '')}';
    final u = Uri.tryParse(abs);
    if (u == null) return;
    if (abs.startsWith('https://tkporl.github.io')) {
      await openSitePage(context, abs);
      return;
    }
    await launchUrl(u, mode: LaunchMode.externalApplication);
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
          _title.isEmpty ? '加载中' : _title,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: T.tx,
            letterSpacing: -0.2,
          ),
        ),
      ),
      body: _body(),
    );
  }

  Widget _body() {
    if (_loading) {
      return Center(child: CircularProgressIndicator(color: T.ac));
    }
    if (_err != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_err!,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: T.tx2, height: 1.6)),
              const SizedBox(height: 14),
              GestureDetector(
                onTap: _load,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
                  decoration: BoxDecoration(
                    color: T.ac.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text('重试',
                      style: TextStyle(
                          fontSize: 13,
                          color: T.ac,
                          fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 40),
      children: _blocks.map(_buildBlock).toList(),
    );
  }

  Widget _buildBlock(Map<String, dynamic> b) {
    final t = (b['t'] ?? '').toString();
    switch (t) {
      case 'h2': {
        final x = (b['x'] ?? '').toString();
        final badge = (b['badge'] ?? '').toString();
        final k = _anchors.putIfAbsent('h2:$x', () => GlobalKey());
        if (badge.isNotEmpty) _anchors['badge:$badge'] = k;
        return KeyedSubtree(key: k, child: _h2(x, badge));
      }
      case 'h3': {
        final x = (b['x'] ?? '').toString();
        final k = _anchors.putIfAbsent('h3:$x', () => GlobalKey());
        return KeyedSubtree(key: k, child: _h3(x));
      }
      case 'p':
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _LinkText(
            text: (b['x'] ?? '').toString(),
            style: TextStyle(fontSize: 13.5, height: 1.7, color: T.tx2),
            onOpen: _openLink,
          ),
        );
      case 'why':
        return const SizedBox.shrink();
      case 'ul':
        final items = ((b['items'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList();
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: items.map((x) => _bullet(x)).toList(),
          ),
        );
      case 'tip':
        return _tip((b['x'] ?? '').toString());
      case 'faq':
        return _faq((b['q'] ?? '').toString(), (b['a'] ?? '').toString());
      case 'table':
        return _table(b);
      case 'pills':
        return _pills(b);
      case 'steps':
        return _steps(b);
      case 'img':
        return _img(b);
      case 'svg':
        return _svg(b);
      case 'tools':
        return _tools(b);
      default:
        return const SizedBox.shrink();
    }
  }

  static const Map<String, String> _stepAlias = {
    '手机怎么解压': '手机（安卓）怎么解压',
  };

  void _scrollToStep(Map s) {
    GlobalKey? key;
    final n = (s['n'] ?? '').toString();
    if (n.isNotEmpty) {
      key = _anchors['badge:$n'];
    } else {
      final t0 = (s['t'] ?? '').toString();
      final t = _stepAlias[t0] ?? t0;
      for (final e in _anchors.entries) {
        if (!e.key.startsWith('h2:') && !e.key.startsWith('h3:')) continue;
        final label = e.key.split(':').skip(1).join(':');
        if (label.contains(t) || t.contains(label)) {
          key = e.value;
          break;
        }
      }
    }
    final ctx = key?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        alignment: 0.04,
      );
    }
  }

  Widget _steps(Map<String, dynamic> b) {
    final steps = ((b['steps'] as List?) ?? const []).whereType<Map>().toList();
    final quick = ((b['quick'] as List?) ?? const []).whereType<Map>().toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (steps.isNotEmpty)
          for (var i = 0; i < steps.length; i += 2)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  for (var j = i; j < i + 2 && j < steps.length; j++) ...[
                    if (j > i) const SizedBox(width: 8),
                    Expanded(
                      child: _stepCard(
                          steps[j], () => _scrollToStep(steps[j])),
                    ),
                  ],
                  if (i + 1 >= steps.length) const Spacer(),
                ],
              ),
            ),
        if (quick.isNotEmpty) ...[
          const SizedBox(height: 2),
          Row(
            children: [
              for (var k = 0; k < quick.length; k++) ...[
                if (k > 0) const SizedBox(width: 8),
                Expanded(
                  child: _quickCard(
                      quick[k], () => _scrollToStep(quick[k])),
                ),
              ],
            ],
          ),
        ],
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _stepCard(Map s, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: T.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: T.line, width: 0.6),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text((s['n'] ?? '').toString(),
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: T.ac)),
            const SizedBox(height: 6),
            Text((s['t'] ?? '').toString(),
                style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: T.tx)),
            if ((s['s'] ?? '').toString().isNotEmpty) ...[
              const SizedBox(height: 3),
              Text((s['s'] ?? '').toString(),
                  style: TextStyle(fontSize: 11, color: T.tx3)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _quickCard(Map q, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(
          color: T.card2.withOpacity(0.5),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text((q['t'] ?? '').toString(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: T.tx)),
            if ((q['s'] ?? '').toString().isNotEmpty) ...[
              const SizedBox(height: 2),
              Text((q['s'] ?? '').toString(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 10.5, color: T.tx3)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _svg(Map<String, dynamic> b) {
    final x = (b['x'] ?? '').toString();
    if (x.isEmpty) return const SizedBox.shrink();
    final cap = (b['cap'] ?? '').toString();
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
      decoration: BoxDecoration(
        color: T.card2.withOpacity(0.45),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          SvgPicture.string(x, fit: BoxFit.contain),
          if (cap.isNotEmpty) ...[
            const SizedBox(height: 7),
            Text(cap,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 10.5, color: T.tx3)),
          ],
        ],
      ),
    );
  }

  Widget _img(Map<String, dynamic> b) {
    final src = (b['src'] ?? '').toString();
    if (src.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 12),
      child: GestureDetector(
        onTap: () => showDialog(
          context: context,
          builder: (_) => Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: const EdgeInsets.all(12),
            child: InteractiveViewer(
              minScale: 1,
              maxScale: 4,
              child: Image.network('https://tkporl.github.io/mrhyfx/' + src),
            ),
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.network(
            'https://tkporl.github.io/mrhyfx/' + src,
            fit: BoxFit.cover,
            errorBuilder: (c, u, e) => Container(
              height: 120,
              color: T.card2,
              child: Center(
                child: Text('图片加载失败',
                    style: TextStyle(fontSize: 12, color: T.tx3)),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _h2(String text, String badge) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 20),
          child: Container(height: 0.6, color: T.line),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (badge.isNotEmpty) ...[
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: T.ac.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(badge,
                      style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: T.ac)),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(text,
                    style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: T.tx,
                        letterSpacing: -0.3)),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _h3(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 8),
      child: Row(
        children: [
          Container(
            width: 3,
            height: 13,
            decoration: BoxDecoration(
              color: T.ac,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(text,
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: T.tx)),
          ),
        ],
      ),
    );
  }

  Widget _bullet(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 7),
            child: Container(
              width: 4,
              height: 4,
              decoration: BoxDecoration(
                color: T.tx3,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _LinkText(
              text: text,
              style: TextStyle(fontSize: 13.5, height: 1.7, color: T.tx2),
              onOpen: _openLink,
            ),
          ),
        ],
      ),
    );
  }

  Widget _tip(String text) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(11, 10, 12, 10),
      decoration: BoxDecoration(
        color: T.ac.withOpacity(0.07),
        borderRadius: BorderRadius.circular(10),
        border: Border(left: BorderSide(color: T.ac.withOpacity(0.55), width: 3)),
      ),
      child: _LinkText(
        text: text,
        style: TextStyle(fontSize: 12.5, height: 1.65, color: T.tx2),
        onOpen: _openLink,
      ),
    );
  }

  Widget _faq(String q, String a) {
    return _FaqCard(q: q, a: a, onOpen: _openLink);
  }

  Widget _table(Map<String, dynamic> b) {
    final head = ((b['head'] as List?) ?? const []).map((e) => e.toString()).toList();
    final rows = ((b['rows'] as List?) ?? const [])
        .whereType<List>()
        .map((r) => r.map((e) => e.toString()).toList())
        .toList();
    if (rows.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: T.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: T.line, width: 0.6),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          if (head.isNotEmpty)
            Container(
              color: T.card2,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                children: [
                  for (var i = 0; i < head.length; i++)
                    Expanded(
                      flex: i == 0 ? 3 : 2,
                      child: Text(head[i],
                          style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: T.tx)),
                    ),
                ],
              ),
            ),
          for (var r = 0; r < rows.length; r++)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(
                      color: T.line,
                      width: r == 0 && head.isEmpty ? 0 : 0.6),
                ),
              ),
              child: Row(
                children: [
                  for (var i = 0; i < rows[r].length; i++)
                    Expanded(
                      flex: i == 0 ? 3 : 2,
                      child: Text(rows[r][i],
                          style: TextStyle(
                              fontSize: 11.5, height: 1.5, color: T.tx2)),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _pills(Map<String, dynamic> b) {
    final items = ((b['items'] as List?) ?? const []).whereType<Map>().toList();
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        children: [
          for (var i = 0; i < items.length; i += 2)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  for (var j = i; j < i + 2 && j < items.length; j++) ...[
                    if (j > i) const SizedBox(width: 8),
                    Expanded(child: _pillCard(items[j])),
                  ],
                  if (i + 1 >= items.length) const Spacer(),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _pillCard(Map it) {
    final name = (it['name'] ?? '').toString();
    final url = (it['url'] ?? '').toString();
    // 2026-12-18：多链接工具（吉里吉里2/ONScripter/mtool/一键汉化/IDM…）→ 点开先弹窗选版本
    final pick = ((it['pick'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => {
              'label': (e['label'] ?? '').toString(),
              'url': (e['url'] ?? '').toString(),
            })
        .where((e) => (e['url'] ?? '').isNotEmpty)
        .toList();
    return GestureDetector(
      onTap: () {
        if (pick.length > 1) {
          _pickLink(name, pick);
        } else {
          _openLink(url);
        }
      },
      child: Container(
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: T.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: T.line, width: 0.6),
        ),
        child: Row(
          children: [
            _pillIcon(it, 30),
            const SizedBox(width: 9),
            Expanded(
              child: Text(name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      height: 1.25,
                      color: T.tx)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pillIcon(Map it, [double size = 30]) {
    final icon = (it['icon'] ?? '').toString();
    final name = (it['name'] ?? '').toString();
    if (icon.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.3),
        child: Image.network(
          'https://tkporl.github.io/mrhyfx/' + icon,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (c, u, e) => _pillFallback(name, size),
        ),
      );
    }
    return _pillFallback(name, size);
  }

  Widget _pillFallback(String name, [double size = 30]) {
    const colors = [
      Color(0xFFFF9F0A),
      Color(0xFF5E5CE6),
      Color(0xFF30D158),
      Color(0xFFFF375F),
      Color(0xFF64D2FF),
    ];
    final c = colors[name.hashCode.abs() % colors.length];
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: c.withOpacity(0.18),
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Center(
        child: Text(
          name.isEmpty ? '·' : name.substring(0, 1),
          style: TextStyle(
              fontSize: size * 0.42, fontWeight: FontWeight.w700, color: c),
        ),
      ),
    );
  }

  Widget _tools(Map<String, dynamic> b) {
    final items = ((b['items'] as List?) ?? const []).whereType<Map>().toList();
    if (items.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: T.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: T.line, width: 0.6),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++)
            _toolRow(items[i], i == 0),
        ],
      ),
    );
  }

  Widget _toolRow(Map it, bool first) {
    final btns = ((it['btns'] as List?) ?? const []).whereType<Map>().toList();
    final url = (it['url'] ?? '').toString();
    if (btns.isEmpty && url.isNotEmpty) {
      btns.add({'label': '打开', 'url': url, 'kind': 'main'});
    }
    final name = (it['name'] ?? '').toString();
    final desc = (it['desc'] ?? '').toString();
    return Container(
      padding: const EdgeInsets.fromLTRB(13, 10, 12, 10),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: T.line, width: first ? 0 : 0.6),
        ),
      ),
      child: Row(
        children: [
          _toolIcon(it),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: T.tx)),
                if (desc.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(desc,
                      style: TextStyle(
                          fontSize: 11, height: 1.4, color: T.tx3)),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            alignment: WrapAlignment.end,
            children: btns
                .map((x) => _toolBtn(x, name,
                    btns.where((b) => (b['kind'] ?? 'main') != 'dead' && ((b['url'] ?? '') as String).isNotEmpty).toList()))
                .toList(),
          ),
        ],
      ),
    );
  }

  Widget _toolIcon(Map it) {
    final icon = (it['icon'] ?? '').toString();
    final name = (it['name'] ?? '').toString();
    final fallback = Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: T.card2,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Center(
        child: Text(
          name.isEmpty ? '·' : name.substring(0, 1),
          style: TextStyle(
              fontSize: 15, fontWeight: FontWeight.w700, color: T.tx3),
        ),
      ),
    );
    if (icon.isEmpty) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Image.network(
        'https://tkporl.github.io/mrhyfx/' + icon,
        width: 38,
        height: 38,
        fit: BoxFit.cover,
        errorBuilder: (c, u, e) => fallback,
      ),
    );
  }

  Widget _toolBtn(Map b, [String toolName = '', List<Map>? multi]) {
    final label = (b['label'] ?? '下载').toString();
    final url = (b['url'] ?? '').toString();
    final kind = (b['kind'] ?? 'main').toString();
    final dead = kind == 'dead' || url.isEmpty;
    Color bg = T.ac;
    Color fg = Colors.black;
    if (dead) {
      bg = T.card2;
      fg = T.tx3;
    } else if (kind == 'alt') {
      bg = const Color(0x1A2E8B57);
      fg = const Color(0xFF2E8B57);
    }
    return GestureDetector(
      onTap: dead
          ? null
          : () {
              // 2026-12-18：该工具在 tool-acts 里有 ≥2 个可点链接 → 点任一按钮先弹窗选版本
              if (multi != null && multi.length > 1) {
                _pickLink(toolName, multi
                    .map((x) => {
                          'label': (x['label'] ?? '').toString(),
                          'url': (x['url'] ?? '').toString(),
                        })
                    .toList());
              } else {
                _openLink(url);
              }
            },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(99),
          border: dead ? Border.all(color: T.line, width: 0.8) : null,
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 10.5, fontWeight: FontWeight.w600, color: fg)),
      ),
    );
  }
}

class _FaqCard extends StatefulWidget {
  final String q;
  final String a;
  final void Function(String) onOpen;
  const _FaqCard({required this.q, required this.a, required this.onOpen});

  @override
  State<_FaqCard> createState() => _FaqCardState();
}

class _FaqCardState extends State<_FaqCard> {
  bool _open = true;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: T.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: T.line, width: 0.6),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 11, 10, 11),
              child: Row(
                children: [
                  Expanded(
                    child: Text(widget.q,
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            height: 1.4,
                            color: T.tx)),
                  ),
                  Icon(
                    _open
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 18,
                    color: T.tx3,
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _open
                ? Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    child: _LinkText(
                      text: widget.a,
                      style: TextStyle(
                          fontSize: 12.5, height: 1.7, color: T.tx2),
                      onOpen: widget.onOpen,
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

/// 行内标记渲染：**粗体** 与 [文字](网址)。每个实例自己管理点击识别器，避免跨组件泄漏。
class _LinkText extends StatefulWidget {
  final String text;
  final TextStyle style;
  final void Function(String) onOpen;
  const _LinkText({
    required this.text,
    required this.style,
    required this.onOpen,
  });

  @override
  State<_LinkText> createState() => _LinkTextState();
}

class _LinkTextState extends State<_LinkText> {
  final List<TapGestureRecognizer> _regs = [];

  @override
  void dispose() {
    for (final r in _regs) {
      r.dispose();
    }
    super.dispose();
  }

  TextSpan _build() {
    for (final r in _regs) {
      r.dispose();
    }
    _regs.clear();
    final spans = <TextSpan>[];
    final re = RegExp(r'\*\*(.+?)\*\*|\[([^\]]+)\]\(([^)]+)\)');
    var last = 0;
    for (final m in re.allMatches(widget.text)) {
      if (m.start > last) {
        spans.add(TextSpan(text: widget.text.substring(last, m.start)));
      }
      if (m.group(1) != null) {
        spans.add(TextSpan(
          text: m.group(1),
          style: const TextStyle(fontWeight: FontWeight.w600),
        ));
      } else {
        final reg = TapGestureRecognizer()
          ..onTap = () => widget.onOpen(m.group(3)!);
        _regs.add(reg);
        spans.add(TextSpan(
          text: m.group(2),
          style: TextStyle(
            color: T.ac,
            decoration: TextDecoration.underline,
            decorationColor: T.ac.withOpacity(0.4),
          ),
          recognizer: reg,
        ));
      }
      last = m.end;
    }
    if (last < widget.text.length) {
      spans.add(TextSpan(text: widget.text.substring(last)));
    }
    return TextSpan(style: widget.style, children: spans);
  }

  @override
  Widget build(BuildContext context) => Text.rich(_build());
}
