import 'package:flutter_cache_manager/flutter_cache_manager.dart';

/// 2026-12-18：封面图专用缓存。
/// 默认 flutter_cache_manager 同时只下 10 张、并且是先进先出队列：
/// 首页快滑时，先出队的那 10 张占满并发槽，新滑到的卡片只能排到队尾，
/// 看起来就是「按原来的顺序从上往下慢慢刷」。
/// 这里把并发提到 24 张，缓存留 30 天 / 最多 500 张，滑到哪就先下哪。
class _FastHttpFileService extends HttpFileService {
  _FastHttpFileService() {
    concurrentFetches = 24;
  }
}

class ImgCache {
  static final CacheManager cover = CacheManager(
    Config(
      'mrhxCover',
      stalePeriod: const Duration(days: 30),
      maxNrOfCacheObjects: 500,
      fileService: _FastHttpFileService(),
    ),
  );
}
