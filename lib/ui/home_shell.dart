import 'package:flutter/material.dart';
import 'hot_page.dart';
import 'library_page.dart';
import 'qzt_page.dart';
import '../services/store.dart';
import '../services/games_repo.dart';
import 'detail_page.dart';
import 'me_page.dart';
import '../services/tab_tick.dart';
import 'theme.dart';
import 'update_check.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _i = 0;
  Set<int> _favs = {};

  @override
  void initState() {
    super.initState();
    Store.favs().then((v) {
      if (mounted) setState(() => _favs = v);
    });
    // 数据到了之后对齐一次（id 变了要换成新 id，否则卡片上的红心显示不出来）
    reloadFavs();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) UpdateCheck.run(context);
    });
  }

  Future<void> reloadFavs() async {
    // 2026-12-17：列表已加载时先按 page+标题 对齐（改标题/换 cover 的老收藏也能对上）
    final all = GamesRepo.all;
    final v = all.isNotEmpty ? await Store.syncFavs(all) : await Store.favs();
    if (mounted) setState(() => _favs = v);
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      LibraryPage(favs: _favs, onFavChanged: reloadFavs),
      HotPage(),
      QztPage(),
      MePage(),
    ];
    return Scaffold(
      backgroundColor: T.bg,
      extendBody: true,
      // TickerMode：只有当前页的动画在跑，切过去才播，避免隐藏页提前播完
      body: IndexedStack(
        index: _i,
        children: [
          for (var i = 0; i < pages.length; i++)
            TickerMode(enabled: _i == i, child: pages[i]),
        ],
      ),
      bottomNavigationBar: _PillNav(index: _i, onTap: (i) { if (i != _i) { setState(() => _i = i); TabTick.bump(); } }),
    );
  }
}

class _PillNav extends StatelessWidget {
  final int index;
  final ValueChanged<int> onTap;
  const _PillNav({required this.index, required this.onTap});

  static final _items = [
    (Icons.grid_view_rounded, '游戏库'),
    (Icons.local_fire_department_rounded, '热门'),
    (Icons.forum_outlined, '求助帖'),
    (Icons.person_rounded, '我的'),
  ];

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final itemW = 74.0;
    // 2026-12-18：底部给系统手势条/三键导航留出高度（以前 SafeArea 里再压 14，低端机底部按钮被挡）
    final sysBottom = MediaQuery.of(context).padding.bottom;
    return SafeArea(
      top: false,
      bottom: false,
      child: Padding(
        padding: EdgeInsets.only(bottom: 14 + sysBottom),
        child: Center(
          heightFactor: 1,
          child: Container(
            padding: EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: T.glass.withOpacity(0.94),
              borderRadius: BorderRadius.circular(27),
              border: Border.all(color: T.line, width: 0.5),
              boxShadow: [BoxShadow(color: Color(0x99000000), blurRadius: 26, offset: Offset(0, 10))],
            ),
            child: Stack(
              children: [
                AnimatedPositioned(
                  duration: Duration(milliseconds: 320),
                  curve: Curves.easeOutBack,
                  left: index * itemW,
                  top: 0,
                  bottom: 0,
                  width: itemW,
                  child: Container(
                    decoration: BoxDecoration(
                      color: T.light ? Colors.black.withOpacity(0.06) : Colors.white.withOpacity(0.10),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: T.light ? Colors.black.withOpacity(0.05) : Colors.white.withOpacity(0.06), width: 0.5),
                    ),
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(_items.length, (i) {
                    final on = i == index;
                    return SizedBox(
                      width: itemW,
                      height: 50,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(22),
                        onTap: () => onTap(i),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(_items[i].$1, size: 21, color: on ? T.ac : T.tx3),
                            SizedBox(height: 2),
                            Text(_items[i].$2,
                                style: TextStyle(fontSize: 10, color: on ? T.ac : T.tx3)),
                          ],
                        ),
                      ),
                    );
                  }),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
