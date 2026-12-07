import 'package:flutter/material.dart';
import '../services/api.dart';
import 'theme.dart';
import 'announcement_body.dart';
import 'web_page.dart';

/// 公告弹层：首页铃铛和「我的 → 公告」共用。居中显示，不再从底部升起。
Future<void> showAnnouncements(BuildContext context) async {
  final ann = await Api.json(Api.appRepo, 'announcements.json');
  final failed = ann == null; // 2026-12-07：请求失败别显示「暂无公告」，会被当成真的没公告
  final items = ((ann?['items'] as List?) ?? const [])
      .whereType<Map>()
      .where((a) => a['visible'] != false)
      .toList();
  if (!context.mounted) return;
  await showDialog(
    context: context,
    barrierColor: Colors.black.withOpacity(0.55),
    builder: (c) => Dialog(
      backgroundColor: T.card,
      insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 44),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(c).size.height * 0.78,
          maxWidth: 520,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 8, 2),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('公告',
                            style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: T.tx)),
                        const SizedBox(height: 2),
                        Text('长按正文可复制',
                            style: TextStyle(fontSize: 11, color: T.tx3)),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: () => Navigator.of(c).pop(),
                    behavior: HitTestBehavior.opaque,
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Icon(Icons.close_rounded, size: 20, color: T.tx3),
                    ),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (items.isEmpty)
                      Text(failed ? '加载失败，请检查网络后重试' : '暂无公告',
                          style: TextStyle(color: T.tx3)),
                    for (final a in items) _annItem(c, a),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _annItem(BuildContext c, Map a) {
  final title = (a['title'] ?? '').toString().trim();
  final body = (a['body'] ?? '').toString();
  final showTitle = title.isNotEmpty && title != '公告' && title != '📢 公告';
  final inlineBody = buildAnnouncementBody(
    body,
    style: TextStyle(fontSize: 13.5, height: 1.75, color: T.tx2),
    buttonStyle: AnnouncementButtonStyle(
      background: T.ac.withOpacity(0.10),
      foreground: T.ac,
    ),
  );
  final inlineUrls = inlineBody.buttonUrls;
  final buttons = ((a['buttons'] as List?) ?? const [])
      .whereType<Map>()
      .map((b) => {
            'text': (b['text'] ?? b['title'] ?? '').toString().trim(),
            'url': (b['url'] ?? '').toString().trim(),
          })
      .where((b) => b['text']!.isNotEmpty && b['url']!.isNotEmpty)
      .where((b) => !inlineUrls.contains(b['url']))
      .toList();
  final buttonUrls = {...buttons.map((b) => b['url']!), ...inlineUrls};
  // 排除 ) 和 】：正文标记【文字】(网址) 里的链接已被原位渲染，不能再抓进底部列表
  final urls = RegExp(r'https?://[^\s\u4e00-\u9fa5)】]+')
      .allMatches(body)
      .map((m) => m.group(0)!)
      .where((url) => !buttonUrls.contains(url))
      .toSet()
      .toList();
  final date = (a['date'] ?? '').toString();
  return Container(
    margin: const EdgeInsets.only(bottom: 14),
    padding: const EdgeInsets.only(bottom: 12),
    decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: T.line, width: 0.5))),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showTitle) ...[
          Text(title,
              style: TextStyle(
                  fontSize: 14.5, fontWeight: FontWeight.w600, color: T.tx)),
          const SizedBox(height: 6),
        ],
        if (date.isNotEmpty) ...[
          Text(date, style: TextStyle(fontSize: 11, color: T.tx3)),
          const SizedBox(height: 8),
        ],
        inlineBody.widget,
        if (buttons.isNotEmpty || urls.isNotEmpty) ...[
          const SizedBox(height: 10),
          for (final button in buttons)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: GestureDetector(
                onTap: () => openSitePage(c, button['url']!),
                child: Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: T.ac.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.article_outlined, size: 13, color: T.ac),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(button['text']!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, color: T.ac)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          for (final u in urls)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: GestureDetector(
                onTap: () => openSitePage(c, u),
                child: Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: T.ac.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.article_outlined, size: 13, color: T.ac),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(u,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, color: T.ac)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ],
    ),
  );
}
