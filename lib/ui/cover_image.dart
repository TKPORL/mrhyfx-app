import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../services/img_cache.dart';
import 'theme.dart';

/// 2026-12-18：封面图统一入口（列表 / 热门 / 求助帖 / 详情页）。
///
/// 解决「快滑时图片按原顺序从上往下刷、滑到的地方要等」：
/// 1) **延迟 90ms 再发起下载**：快速滑动时中途掠过的卡片还没发请求就被销毁了，
///    不会占满下载队列；停下来后只请求真正看得到的卡片。
/// 2) 走 [ImgCache.cover]（并发 24、缓存 30 天 500 张）。
/// 3) 先试 360x270 缩略图（9~20KB，原图 70~160KB），失败自动回退原图。
/// 4) memCacheWidth 按显示尺寸解码，省内存。
class CoverImage extends StatefulWidget {
  final String url;
  final double? width;
  final double? height;
  final BoxFit fit;
  final Duration fadeIn;
  final WidgetBuilder? placeholder;
  final bool reserveErrorBox;
  final bool delay;

  const CoverImage({
    super.key,
    required this.url,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.fadeIn = const Duration(milliseconds: 240),
    this.placeholder,
    this.reserveErrorBox = true,
    this.delay = true,
  });

  @override
  State<CoverImage> createState() => _CoverImageState();
}

class _CoverImageState extends State<CoverImage> {
  bool _useOrig = false;
  bool _ready = false;
  Timer? _t;

  /// 按 gen.js 的缩略图规则拼 360x270 地址；gif / 已是缩略图 / 非 /assets/ 返回 null
  static String? _thumb(String url) {
    final u = url.split('?').first;
    if (u.isEmpty) return null;
    final low = u.toLowerCase();
    if (low.endsWith('.gif')) return null;
    if (u.contains('/assets/thumb/')) return null;
    final i = u.indexOf('/assets/');
    if (i < 0) return null;
    final pre = u.substring(0, i);
    var rest = u.substring(i + '/assets/'.length);
    final dot = rest.lastIndexOf('.');
    if (dot < 0) return null;
    rest = rest.substring(0, dot);
    final name = rest.replaceAll('/', '__');
    return '$pre/assets/thumb/$name@360x270.webp';
  }

  @override
  void initState() {
    super.initState();
    if (widget.delay) {
      _t = Timer(const Duration(milliseconds: 90), () {
        if (mounted) setState(() => _ready = true);
      });
    } else {
      _ready = true;
    }
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  Widget _placeholder() {
    if (widget.placeholder != null) return widget.placeholder!(context);
    if (widget.reserveErrorBox) {
      return SizedBox(
        width: widget.width,
        height: widget.height,
        child: ColoredBox(color: T.card2),
      );
    }
    return const SizedBox.shrink();
  }

  Widget _fallback() {
    if (widget.reserveErrorBox) {
      return SizedBox(
        width: widget.width,
        height: widget.height,
        child: ColoredBox(color: T.card2),
      );
    }
    return const SizedBox.shrink();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return _placeholder();
    final thumb = _thumb(widget.url);
    final src = (!_useOrig && thumb != null) ? thumb : widget.url;
    final dpr = MediaQuery.of(context).devicePixelRatio;
    int? memW;
    final w = widget.width;
    if (w != null && w > 0) {
      memW = (w * dpr).round().clamp(48, 900);
    } else {
      final sw = MediaQuery.of(context).size.width;
      memW = ((sw / 2 - 16) * dpr).round().clamp(48, 900);
    }
    return CachedNetworkImage(
      imageUrl: src,
      width: widget.width,
      height: widget.height,
      fit: widget.fit,
      fadeInDuration: widget.fadeIn,
      memCacheWidth: memW,
      cacheManager: ImgCache.cover,
      placeholder: (c, u) => _placeholder(),
      errorWidget: (c, u, e) => _fallback(),
      errorListener: (e) {
        // 缩略图不存在（404 等）→ 切回原图重试一次
        if (mounted && !_useOrig && thumb != null) {
          setState(() => _useOrig = true);
        }
      },
    );
  }
}
