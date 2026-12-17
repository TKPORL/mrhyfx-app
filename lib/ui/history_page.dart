import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../models/game.dart';
import '../services/games_repo.dart';
import '../services/store.dart';
import 'detail_page.dart';
import 'theme.dart';

/// 我的 → 最近浏览（独立页，替代原来的底部弹窗）
class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});
  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  List<Game> _list = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final all = await GamesRepo.load();
    final ids = all.isNotEmpty ? await Store.syncRecent(all) : await Store.recent();
    // 2026-12-17：id 找不到（网页改名/换封面/被删）→ 用本地快照显示，不再直接从列表消失
    final snaps = await Store.snapshotGames();
    final list = ids.map((i) => GamesRepo.byId(i) ?? snaps[i]).whereType<Game>().toList();
    if (!mounted) return;
    setState(() {
      _list = list;
      _loading = false;
    });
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
          '最近浏览',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: T.tx,
          ),
        ),
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator(color: T.ac))
          : _list.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.history_rounded, size: 30, color: T.tx3),
                      const SizedBox(height: 10),
                      Text('还没有浏览记录',
                          style: TextStyle(fontSize: 13, color: T.tx3)),
                    ],
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                  itemCount: _list.length,
                  separatorBuilder: (_, __) => Divider(
                      height: 1, thickness: 0.5, color: T.line),
                  itemBuilder: (c, i) {
                    final g = _list[i];
                    return InkWell(
                      onTap: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => DetailPage(game: g)),
                        );
                        _load();
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: CachedNetworkImage(
                                imageUrl: g.cover,
                                width: 52,
                                height: 66,
                                fit: BoxFit.cover,
                                placeholder: (c, u) =>
                                    ColoredBox(color: T.card2),
                                errorWidget: (c, u, e) =>
                                    ColoredBox(color: T.card2),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    g.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      height: 1.35,
                                      color: T.tx,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    g.platform,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        fontSize: 11.5, color: T.tx3),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(Icons.chevron_right_rounded,
                                size: 18, color: T.tx3),
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
