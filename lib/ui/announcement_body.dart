import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class AnnouncementBody {
  const AnnouncementBody({required this.widget, required this.buttonUrls});

  final Widget widget;
  final Set<String> buttonUrls;
}

class AnnouncementButtonStyle {
  const AnnouncementButtonStyle({required this.background, required this.foreground});

  final Color background;
  final Color foreground;
}

/// 正文中的【按钮文字】(https://网址) 在原位置显示为可点击按钮。
AnnouncementBody buildAnnouncementBody(
  String body, {
  required TextStyle style,
  required AnnouncementButtonStyle buttonStyle,
}) {
  final pattern = RegExp(r'【([^】\n]+)】\((https?://[^)\s]+)\)');
  final spans = <InlineSpan>[];
  final urls = <String>{};
  var cursor = 0;

  for (final match in pattern.allMatches(body)) {
    if (match.start > cursor) {
      spans.add(TextSpan(text: body.substring(cursor, match.start)));
    }

    final label = match.group(1)!.trim();
    final url = match.group(2)!.trim();
    if (label.isEmpty || url.isEmpty) {
      spans.add(TextSpan(text: match.group(0)));
    } else {
      urls.add(url);
      spans.add(WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: GestureDetector(
            onTap: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: buttonStyle.background,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.open_in_new, size: 12, color: buttonStyle.foreground),
                  const SizedBox(width: 5),
                  Text(label, style: TextStyle(fontSize: 12, color: buttonStyle.foreground, height: 1.2)),
                ],
              ),
            ),
          ),
        ),
      ));
    }
    cursor = match.end;
  }

  if (cursor < body.length) spans.add(TextSpan(text: body.substring(cursor)));
  // 没有标记时保留原样：可长按复制的纯文本；带按钮时必须用 Text.rich，
  // 因为 SelectableText 不支持 WidgetSpan（会直接报错）。
  return AnnouncementBody(
    widget: urls.isEmpty
        ? SelectableText(body, style: style)
        : Text.rich(TextSpan(style: style, children: spans)),
    buttonUrls: urls,
  );
}
