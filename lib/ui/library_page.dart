import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../models/game.dart';
import '../services/api.dart';
import '../services/games_repo.dart';
import '../services/search_match.dart';
import '../services/store.dart';
import '../services/tab_tick.dart';
import 'announce.dart';
import 'detail_page.dart';
import 'enter.dart';
import 'theme.dart';

class LibraryPage extends StatefulWidget {
  final Set<int> favs;
  final Future<void> Function() onFavChanged;
  final bool onlyFav;
  final VoidCallback? onGoLibrary;
  // 2026-12-18：最近浏览改成跟「我的收藏」一样的网格展示 → 直接传列表进来
  final List<Game>? fixedList;
  final String? fixedTitle;
  final String? emptyTitle;
  final String? emptyHint;
  LibraryPage({super.key, required this.favs, required this.onFavChanged, this.onlyFav = false, this.onGoLibrary,
    this.fixedList, this.fixedTitle, this.emptyTitle, this.emptyHint});

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> with WidgetsBindingObserver {
  List<Game> _all = [];
  List<Game> _snap = []; // 收藏/浏览里「已不在列表」的（被改 id 或被删）→ 本地快照兜底显示
  bool _loading = true;
  String _kw = '';
  String _tag = '';
  String _plat = ''; // 2026-12-04：平台筛选 '' 全部 / 'PC' / 'PC+安卓'
  final _scroll = ScrollController();
  bool _showTop = false;
  List<Game> _hot = [];
  bool _noHit = false;
  double _progress = -1; // 0~1 真实下载进度；-1 表示不确定（缓存命中/服务端没给长度）

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scroll.addListener(() {
      final on = _scroll.offset > 700;
      if (on != _showTop) setState(() => _showTop = on);
    });
    _load();
    // 2026-12-04：启动时恢复上次选的平台（与「我的 → 默认平台」共用一个值）
    Store.platPref().then((v) {
      if (mounted && v != _plat) setState(() => _plat = v);
    });
    TabTick.value.addListener(_onTab);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !widget.onlyFav) {
      GamesRepo.checkUpdate().then((has) {
        if (has) _load();
      });
    }
  }

  @override
  void dispose() {
    TabTick.value.removeListener(_onTab);
    WidgetsBinding.instance.removeObserver(this);
    _scroll.dispose();
    super.dispose();
  }

  // 2026-12-04：从「我的」改了默认平台切回首页时，立刻同步（IndexedStack 不会重建页面）
  void _onTab() {
    Store.platPref().then((v) {
      if (mounted && v != _plat) setState(() => _plat = v);
    });
  }

  Future<void> _load({bool force = false}) async {
    // 2026-12-07：已有数据时静默刷新（lifecycle resume / 有新帖），否则进度条会快速闪一遍
    final hasData = _all.isNotEmpty;
    setState(() {
      if (!hasData) _loading = true;
      _progress = -1;
    });
    var lastTick = 0;
    final list = await GamesRepo.load(force: force, onProgress: (r, t) {
      if (!mounted || t <= 0) return;
      final now = DateTime.now().millisecondsSinceEpoch;
      if (now - lastTick < 120) return; // 节流：下载块很密，不节流会疯狂重建
      lastTick = now;
      setState(() => _progress = (r / t).clamp(0.0, 1.0));
    });
    if (!mounted) return;
    final snaps = widget.onlyFav ? await Store.snapshotGames() : const <int, Game>{};
    setState(() {
      _all = list;
      // 快照里已经在 _all 里的跳过（_all 是新的），只留 _all 找不到的
      final ids = list.map((g) => g.id).toSet();
      _snap = snaps.values.where((g) => !ids.contains(g.id)).toList();
      _loading = false;
      _progress = -1;
    });
    await widget.onFavChanged(); // 2026-12-17：数据到了对齐一次收藏 id（改标题/换封面能对上）
  }

  /// 热门来自站点下载点击统计（app-hot.json），按名字归一化后回列表里找封面
  Future<void> _loadHot() async {
    final data = await Api.json(Api.repo, 'app-hot.json');
    final items = ((data?['items'] as List?) ?? const []).whereType<Map>();
    String norm(String x) => x
        .replaceAll(RegExp(r'PC\+安卓|PC|安卓|手机|双端|直装', caseSensitive: false), '')
        .replaceAll(RegExp(r'[\s\-_·（）()【】\[\]]'), '')
        .toLowerCase();
    final out = <Game>[];
    for (final it in items) {
      final raw = (it['name'] ?? '').toString();
      if (raw.contains('合集') || raw.contains('本帖')) continue;  // 合集链接不是单个游戏
      final key = norm(raw);
      if (key.length < 2) continue;
      for (final g in _all) {
        final t = norm(g.title);
        if (t == key || (key.length > 3 && t.contains(key)) || (t.length > 3 && key.contains(t))) {
          if (!out.any((x) => x.id == g.id)) out.add(g);
          break;
        }
      }
      if (out.length >= 10) break;
    }
    if (mounted) setState(() => _hot = out);
  }

  Future<void> _toggleFav(int id) async {
    final v = await Store.favs();
    if (!v.remove(id)) v.add(id);
    await Store.saveFavs(v);
    if (mounted) setState(() {});
    await widget.onFavChanged();
  }

  bool _isNew(Game g) {
    if (g.date.isEmpty) return false;
    final d = DateTime.tryParse(g.date);
    if (d == null) return false;
    return DateTime.now().difference(d).inDays <= 7;
  }

  List<Game> get _shown {
    var l = widget.fixedList ?? _all;
    if (widget.fixedList != null) {
      // 固定列表（最近浏览）：顺序按传来的顺序，只做搜索/筛选，不插求助帖
    } else if (widget.onlyFav) {
      l = l.where((g) => widget.favs.contains(g.id)).toList();
      // 列表里没有的收藏（改 id / 被删）→ 用快照补上
      final extra = _snap.where((g) => widget.favs.contains(g.id)).toList();
      if (extra.isNotEmpty) l = [...l, ...extra];
      // 搜索 / 筛选时 global 过滤仍然生效（快照条目一样受 _kw/_tag/_plat 约束）
      // （这里只做追加，过滤在下面的 _tag/_plat/_kw 段统一处理）
    } else if (_tag.isEmpty && _kw.isEmpty && _plat.isEmpty) {
      // 只有「首页无筛选」时才限制求助帖只显示最新 10 条；
      // 搜索/按类型筛必须搜全库，否则求助帖里 250 多条永远搜不到（2026-11-24 真实反馈）
      l = l.where((g) => g.source != 'qzt' || g.qztRank <= 10).toList();
    }
    if (_tag.isNotEmpty) l = l.where((g) => _hitGroup(g, _tag)).toList();
    // 2026-12-04：平台筛选。数据里 platform 只有 'PC' / 'PC+安卓' / 空 三种
    if (_plat.isNotEmpty) l = l.where((g) => g.platform == _plat).toList();
    if (_kw.isNotEmpty) {
      final vs = SearchMatch.variants(_kw);
      final hit = <Game>[];
      final rank = <int, int>{};
      for (final g in l) {
        final sc = SearchMatch.score(g.title, '${g.tags.join(' ')} ${g.platform}', vs);
        if (sc < 9) {
          hit.add(g);
          rank[g.id] = sc;
        }
      }
      if (hit.isNotEmpty) {
        hit.sort((a, b) => (rank[a.id] ?? 9).compareTo(rank[b.id] ?? 9));
        l = hit;
        _noHit = false;
      } else {
        // 一条都没命中 → 给 20 款推荐，而不是空白
        l = l.take(20).toList();
        _noHit = true;
      }
    } else {
      _noHit = false;
    }
    // 没有任何筛选时，把求助帖剩下的内容每隔 6 条插一条，融合进首页而不是单堆一处
    if (widget.fixedList == null && !widget.onlyFav && _kw.isEmpty && _tag.isEmpty && _plat.isEmpty) {
      final rest = _all.where((g) => g.source == 'qzt' && g.qztRank > 10).toList()
        ..sort((a, b) => a.qztRank.compareTo(b.qztRank));
      return _interleave(l, rest, 6);
    }
    return l;
  }

  /// 每 every 条主列表元素后插一条额外元素
  List<Game> _interleave(List<Game> main, List<Game> extra, int every) {
    if (extra.isEmpty) return main;
    final out = <Game>[];
    var j = 0;
    for (var i = 0; i < main.length; i++) {
      out.add(main[i]);
      if ((i + 1) % every == 0 && j < extra.length) out.add(extra[j++]);
    }
    while (j < extra.length) {
      out.add(extra[j++]);
    }
    return out;
  }

  /// 从全部游戏里统计真实类型，按出现次数排序（不写死）
  // ===== 2026-12-18：类型筛选归组成大类（站长：标签太乱，日式SLG/欧美SLG/AI汉化/官中步兵版…）=====
  //   一组 = 名字 + 命中函数（只要标签里含关键字就算）。点 SLG 能看到所有 SLG 变体。
  static bool _hasAny(Game g, List<String> keys) {
    for (final t in g.tags) {
      final up = t.toUpperCase();
      for (final k in keys) {
        if (up.contains(k)) return true;
      }
    }
    return false;
  }

  static bool _isCn(Game g) {
    for (final t in g.tags) {
      if (t.contains('汉化') || t.contains('官中') || t.contains('官方中文') || t.contains('中文')) {
        return true;
      }
    }
    return false;
  }

  /// 大类定义（顺序 = 展示顺序）；「其他」单独处理放最后兜底
  static final _groups = <(String, bool Function(Game))>[
    ('SLG', (Game g) => _hasAny(g, ['SLG'])),
    ('RPG', (Game g) => _hasAny(g, ['RPG'])),
    ('ADV', (Game g) => _hasAny(g, ['ADV'])),
    ('ACT', (Game g) => _hasAny(g, ['ACT'])),
    ('汉化', (Game g) => _isCn(g)),
    ('动态', (Game g) => _hasAny(g, ['动态'])),
    ('沙盒', (Game g) => _hasAny(g, ['沙盒'])),
    ('NTR', (Game g) => _hasAny(g, ['NTR'])),
  ];

  static bool _hitGroup(Game g, String name) {
    if (name == '其他') {
      for (final e in _groups) {
        if (e.$2(g)) return false;
      }
      return true;
    }
    for (final e in _groups) {
      if (e.$1 == name) return e.$2(g);
    }
    return false;
  }

  /// 只展示实际有货的大类（数量 > 0）
  List<String> get _tags {
    final out = <String>[];
    for (final e in _groups) {
      if (_all.any((g) => _hitGroup(g, e.$1))) out.add(e.$1);
    }
    if (_all.isNotEmpty) out.add('其他');
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final list = _shown;
    return Scaffold(
      backgroundColor: T.bg,
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            RefreshIndicator(
              color: T.ac,
              backgroundColor: T.card,
              onRefresh: () => _load(force: true),
              child: CustomScrollView(
                controller: _scroll,
                physics: AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                slivers: [
                  SliverToBoxAdapter(child: _header()),
                  if (_loading)
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(18, 11, 18, 130 + MediaQuery.of(context).padding.bottom),
                      sliver: SliverGrid(
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 13,
                          crossAxisSpacing: 10,
                          childAspectRatio: 1 / 0.96,
                        ),
                        delegate: SliverChildBuilderDelegate(
                          (c, i) => ClipRRect(
                            borderRadius: BorderRadius.circular(15),
                            child: ShimmerBox(),
                          ),
                          childCount: 8,
                        ),
                      ),
                    )
                  else if (list.isEmpty)
                    SliverFillRemaining(hasScrollBody: false, child: _empty())
                  else
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(18, 11, 18, 130 + MediaQuery.of(context).padding.bottom),
                      sliver: SliverGrid(
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 13,
                          crossAxisSpacing: 10,
                          childAspectRatio: 1 / 0.96,
                        ),
                        delegate: SliverChildBuilderDelegate(
                          (c, i) => EnterFade(index: i, child: _card(list[i])),
                          childCount: list.length,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Positioned(
              right: 16,
              bottom: 104 + MediaQuery.of(context).padding.bottom,
              child: IgnorePointer(
                ignoring: !_showTop,
                child: AnimatedSlide(
                  offset: _showTop ? Offset.zero : Offset(0, 0.6),
                  duration: Duration(milliseconds: 220),
                  child: AnimatedOpacity(
                    opacity: _showTop ? 1 : 0,
                    duration: Duration(milliseconds: 200),
                    child: _topBtn(),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _topBtn() => GestureDetector(
        onTap: () => _scroll.animateTo(0,
            duration: Duration(milliseconds: 420), curve: Curves.easeOutCubic),
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: T.glass,
            shape: BoxShape.circle,
            border: Border.all(color: T.line, width: 0.5),
            boxShadow: [BoxShadow(color: Color(0x66000000), blurRadius: 16, offset: Offset(0, 6))],
          ),
          child: Icon(Icons.keyboard_arrow_up_rounded, size: 22, color: T.tx),
        ),
      );

  Widget _hotRow() {
    return Padding(
      padding: EdgeInsets.fromLTRB(18, 4, 0, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.local_fire_department_rounded, size: 15, color: T.ac),
              SizedBox(width: 5),
              Text('热门', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: T.tx)),
              SizedBox(width: 8),
              Text('按站内下载量', style: TextStyle(fontSize: 11, color: T.tx3)),
            ],
          ),
          SizedBox(height: 9),
          SizedBox(
            height: 128,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.only(right: 18),
              itemCount: _hot.length,
              separatorBuilder: (c, i) => SizedBox(width: 10),
              itemBuilder: (c, i) {
                final g = _hot[i];
                return GestureDetector(
                  onTap: () async {
                    await Navigator.of(context)
                        .push(MaterialPageRoute(builder: (_) => DetailPage(game: g)));
                    widget.onFavChanged();
                  },
                  child: SizedBox(
                    width: 96,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(11),
                          child: CachedNetworkImage(
                            imageUrl: g.cover,
                            width: 96,
                            height: 96,
                            fit: BoxFit.cover,
                            placeholder: (c, u) => SizedBox(width: 96, height: 96, child: ShimmerBox()),
                            errorWidget: (c, u, e) =>
                                SizedBox(width: 96, height: 96, child: ColoredBox(color: T.card2)),
                          ),
                        ),
                        SizedBox(height: 5),
                        Text(g.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11, height: 1.25, color: T.tx2)),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.fixedTitle ?? (widget.onlyFav ? '我的收藏' : 'Tsinho 黄油站'),
                        style: TextStyle(
                            fontSize: 27, fontWeight: FontWeight.w700, letterSpacing: -0.5)),
                    SizedBox(height: 4),
                    Text(
                        _loading
                            ? (_progress >= 0
                                ? '正在加载游戏数据 ${(_progress * 100).round()}%（首次较慢，之后秒开）'
                                : '正在加载全部游戏…（首次约 10 秒，之后秒开）')
                            : _noHit
                                ? '没找到「$_kw」，先看看这 ${_shown.length} 款'
                                : widget.fixedList != null
                                    ? '${widget.fixedList!.length} 款'
                                    : '${_all.length} 款在架 · 每日更新',
                        style: TextStyle(fontSize: 12.5, color: _noHit ? T.ac : T.tx3)),
                    // 2026-12-07：真实下载进度条。value=null 时是滚动的不确定态（缓存命中/无长度）
                    if (_loading) ...[
                      SizedBox(height: 9),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                          value: _progress >= 0 ? _progress : null,
                          minHeight: 4,
                          backgroundColor: T.card2,
                          valueColor: AlwaysStoppedAnimation<Color>(T.ac),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              GestureDetector(
                onTap: () => showAnnouncements(context),
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: T.glass,
                    border: Border.all(color: T.line, width: 0.5),
                  ),
                  child: Icon(Icons.notifications_none_rounded, size: 19, color: T.tx2),
                ),
              ),
            ],
          ),
          SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 37,
                  decoration: BoxDecoration(color: T.card, borderRadius: BorderRadius.circular(10)),
                  child: Row(
                    children: [
                      SizedBox(width: 10),
                      Icon(Icons.search, size: 17, color: T.tx3),
                      SizedBox(width: 7),
                      Expanded(
                        child: TextField(
                          onChanged: (v) => setState(() => _kw = v.trim()),
                          style: TextStyle(fontSize: 14),
                          decoration: InputDecoration(
                            isDense: true,
                            border: InputBorder.none,
                            hintText: '搜索游戏名',
                            hintStyle: TextStyle(color: T.tx3, fontSize: 14),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(width: 8),
              GestureDetector(
                onTap: _pickFilter,
                child: Container(
                  width: 41,
                  height: 37,
                  decoration: BoxDecoration(
                    color: (_tag.isEmpty && _plat.isEmpty) ? T.card : T.ac.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                        color: (_tag.isEmpty && _plat.isEmpty) ? Colors.transparent : T.ac.withOpacity(0.4), width: 0.5),
                  ),
                  child: Icon(Icons.tune, size: 17, color: (_tag.isEmpty && _plat.isEmpty) ? T.tx2 : T.ac),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // 2026-12-04：筛选弹窗加「按平台」一组，和「按类型」并列；返回值用前缀区分改哪个
  Future<void> _pickFilter() async {
    final tags = ['', ..._tags];
    const plats = ['', 'PC', 'PC+安卓'];
    String plabel(String p) => p.isEmpty ? '全部' : (p == 'PC' ? 'PC' : '安卓、PC+安卓');
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: T.card,
      isScrollControlled: true, // 2026-12-18：内容多时可滚 + 限高，避免底部被系统三键导航挡住点不到
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (c) => SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 6),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.82),
          child: Padding(
          padding: EdgeInsets.fromLTRB(18, 16, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('按平台筛选', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: plats.map((p) {
                  final on = p == _plat;
                  return GestureDetector(
                    onTap: () => Navigator.pop(c, 'PLAT|$p'),
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                      decoration: BoxDecoration(
                        color: on ? T.ac : T.card2,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Text(plabel(p),
                          style: TextStyle(fontSize: 13, color: on ? Colors.black : T.tx2)),
                    ),
                  );
                }).toList(),
              ),
              SizedBox(height: 18),
              Text('按类型筛选', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              SizedBox(height: 12),
              Flexible(
                child: SingleChildScrollView(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: tags.map((t) {
                      final on = t == _tag;
                      return GestureDetector(
                        onTap: () => Navigator.pop(c, 'TAG|$t'),
                        child: Container(
                          padding: EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                          decoration: BoxDecoration(
                            color: on ? T.ac : T.card2,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Text(t.isEmpty ? '全部' : t,
                              style: TextStyle(fontSize: 13, color: on ? Colors.black : T.tx2)),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ],
          ),
        ),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    if (picked.startsWith('PLAT|')) {
      final v = picked.substring(5);
      setState(() => _plat = v);
      Store.setPlatPref(v);
    } else if (picked.startsWith('TAG|')) {
      setState(() => _tag = picked.substring(4));
    }
  }

  Widget _card(Game g) {
    return _Pressable(
      onTap: () async {
        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => DetailPage(game: g)));
        widget.onFavChanged();
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: Stack(
          fit: StackFit.expand,
          children: [
            CachedNetworkImage(
              imageUrl: g.cover,
              fit: BoxFit.cover,
              fadeInDuration: Duration(milliseconds: 260),
              placeholder: (c, u) => ShimmerBox(),
              errorWidget: (c, u, e) => ColoredBox(color: T.card2),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Color(0xCC000000)],
                  stops: [0.45, 1],
                ),
              ),
            ),
            if (_isNew(g))
              Positioned(
                top: 8,
                left: 8,
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: T.ac,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text('NEW',
                      style: TextStyle(
                          fontSize: 9.5, fontWeight: FontWeight.w800, color: Colors.black)),
                ),
              ),
            Positioned(
              top: 6,
              right: 6,
              child: GestureDetector(
                onTap: () => _toggleFav(g.id),
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.32),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    widget.favs.contains(g.id) ? Icons.favorite : Icons.favorite_border,
                    size: 15,
                    color: widget.favs.contains(g.id) ? Color(0xFFFF375F) : Colors.white,
                  ),
                ),
              ),
            ),
            Positioned(
              left: 10,
              right: 10,
              bottom: 9,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(g.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w600, height: 1.3, color: Colors.white)),
                  SizedBox(height: 4),
                  Text(g.platform,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 10.5, color: Color(0xB3FFFFFF))),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _empty() {
    final err = GamesRepo.error;
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(err != null ? Icons.wifi_off_rounded : Icons.inbox_rounded,
                size: 42, color: T.tx3),
            SizedBox(height: 12),
            Text(
                widget.onlyFav
                    ? '还没有收藏'
                    : widget.fixedTitle != null
                        ? (widget.emptyTitle ?? '还没有记录')
                        : err != null
                        ? '没连上数据'
                        : '暂时没有数据',
                style: TextStyle(fontSize: 15, color: T.tx2)),
            SizedBox(height: 6),
            Text(
                widget.onlyFav
                    ? '在游戏封面右上角点一下心形，就会出现在这里'
                    : widget.fixedTitle != null
                        ? (widget.emptyHint ?? '')
                        : err ?? '下拉可以刷新',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: T.tx3, height: 1.6)),
            if (widget.onlyFav && widget.onGoLibrary != null) ...[
              SizedBox(height: 18),
              GestureDetector(
                onTap: widget.onGoLibrary,
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 22, vertical: 11),
                  decoration: BoxDecoration(
                    color: T.ac.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: T.ac.withOpacity(0.35), width: 0.5),
                  ),
                  child: Text('去游戏库逛逛',
                      style: TextStyle(
                          fontSize: 13.5, fontWeight: FontWeight.w600, color: T.ac)),
                ),
              ),
            ],
            if (!widget.onlyFav && err != null) ...[
              SizedBox(height: 18),
              GestureDetector(
                onTap: () => _load(force: true),
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 22, vertical: 11),
                  decoration: BoxDecoration(
                    color: T.ac.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text('重新加载',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: T.ac)),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 图片加载中的微光占位
class ShimmerBox extends StatefulWidget {
  ShimmerBox({super.key});
  @override
  State<ShimmerBox> createState() => _ShimmerBoxState();
}

class _ShimmerBoxState extends State<ShimmerBox> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: Duration(milliseconds: 1200))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) => DecoratedBox(
        decoration: BoxDecoration(
          color: T.card2,
          gradient: LinearGradient(
            begin: Alignment(-1.4 + _c.value * 2.8, 0),
            end: Alignment(-0.4 + _c.value * 2.8, 0),
            colors: [Color(0xFF232326), Color(0xFF303034), Color(0xFF232326)],
          ),
        ),
      ),
    );
  }
}


/// 卡片按压：按下缩到 0.96，松开回弹（对齐 demo 的 :active 缩放）
class _Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  const _Pressable({required this.child, required this.onTap});
  @override
  State<_Pressable> createState() => _PressableState();
}

class _PressableState extends State<_Pressable> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      child: AnimatedScale(
        scale: _down ? 0.96 : 1,
        duration: Duration(milliseconds: 160),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}
