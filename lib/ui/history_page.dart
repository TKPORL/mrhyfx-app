import 'package:flutter/material.dart';

import '../models/game.dart';
import '../services/games_repo.dart';
import '../services/store.dart';
import 'library_page.dart';
import 'theme.dart';

/// 我的 → 最近浏览（独立页）
/// 2026-12-18：展示方式改成跟「我的收藏」一样的网格（复用 LibraryPage），不再用竖排列表。
class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});
  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  List<Game> _list = [];
  Set<int> _favs = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final all = await GamesRepo.load();
    final ids = all.isNotEmpty ? await Store.syncRecent(all) : await Store.recent();
    // id 找不到（网页改名/换封面/被删）→ 用本地快照显示，不再直接从列表消失
    final snaps = await Store.snapshotGames();
    final list = ids.map((i) => GamesRepo.byId(i) ?? snaps[i]).whereType<Game>().toList();
    final favs = await Store.favs();
    if (!mounted) return;
    setState(() {
      _list = list;
      _favs = favs;
      _loading = false;
    });
  }

  Future<void> _reload() async {
    final favs = await Store.favs();
    if (mounted) setState(() => _favs = favs);
    // 从详情页回来，浏览顺序变了 → 重新读一次
    await _load();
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
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: T.tx),
        ),
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, size: 18, color: T.tx),
          onPressed: () => Navigator.maybePop(context),
        ),
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator(color: T.ac))
          : MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: LibraryPage(
                favs: _favs,
                onFavChanged: _reload,
                fixedList: _list,
                fixedTitle: '最近浏览',
                emptyTitle: '还没有浏览记录',
                emptyHint: '看过的游戏会出现在这里',
              ),
            ),
    );
  }
}
