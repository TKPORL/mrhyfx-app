import 'package:flutter/material.dart';
import 'package:flutter/painting.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/game.dart';
import '../services/api.dart';
import '../services/app_meta.dart';
import '../services/cache.dart';
import '../services/dim.dart';
import '../services/games_repo.dart';
import '../services/store.dart';
import '../services/tab_tick.dart';
import '../services/theme_ctrl.dart';
import 'about_page.dart';
import 'backup_page.dart';
import 'announce.dart';
import 'article_page.dart';
import 'info_page.dart';
import 'detail_page.dart';
import 'favorites_page.dart';
import 'history_page.dart';
import 'theme.dart';
import 'announcement_body.dart';
import 'tip.dart';

class MePage extends StatefulWidget {
  MePage({super.key});
  @override
  State<MePage> createState() => _MePageState();
}

class _MePageState extends State<MePage> {
  static final _name = 'Tsinho 黄油站';
  int _favCount = 0;
  int _recentCount = 0;
  Map<String, dynamic>? _links;
  int _annCount = 0;
  bool _booting = false;
  String _modeLabel = '深色';
  String _dimLabel = '100%';
  String _platPref = ''; // 2026-12-04：首页平台筛选，与首页筛选条共用

  @override
  void initState() {
    super.initState();
    TabTick.value.addListener(_onTabTick);
    _boot();
  }

  void _onTabTick() {
    _boot();
  }

  @override
  void dispose() {
    TabTick.value.removeListener(_onTabTick);
    super.dispose();
  }

  Future<void> _boot() async {
    if (!mounted || _booting) return;
    _booting = true;
    // 2026-12-17：先秒出本地计数（不等网络）→ 以前一进「我的」全显示 0/暂无，要等 6~7 秒。
    //   收藏/最近浏览的数字直接读本地 prefs，其余（公告条数/版本/链接）用磁盘缓存兜。
    final quickFavs = await Store.favs();
    final quickRecent = await Store.recent();
    if (mounted) {
      setState(() {
        _favCount = quickFavs.length;
        _recentCount = quickRecent.length;
      });
    }
    final linksFuture = Api.jsonCached(Api.appRepo, 'app-links.json');
    final annFuture = Api.jsonCached(Api.appRepo, 'announcements.json');
    final all = await GamesRepo.load();
    if (!mounted) {
      _booting = false;
      return;
    }
    // 收藏/最近浏览：id 变了按 page+标题 / page+封面 找回新 id；找不到的也不删（本地快照兜底显示）
    final favs = all.isNotEmpty ? await Store.syncFavs(all) : await Store.favs();
    final recent = all.isNotEmpty ? await Store.syncRecent(all) : await Store.recent();
    final links = await linksFuture;
    final ann = await annFuture;
    _syncModeLabel();
    final platPref = await Store.platPref();
    if (!mounted) {
      _booting = false;
      return;
    }
    setState(() {
      _favCount = favs.length;
      _recentCount = recent.length;
      _links = links;
      _annCount = (ann?['items'] is List)
          ? (ann!['items'] as List).whereType<Map>().where((a) => a['visible'] != false).length
          : 0;
      _platPref = platPref;
    });
    _booting = false;
  }

  Future<void> _open(String? url) async {
    if (url == null || url.isEmpty) return;
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final groups = (_links?['groups'] as List?) ?? [];
    final contacts = (_links?['contacts'] as List?) ?? [];
    return Scaffold(
      backgroundColor: T.bg,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, 26, 16, 120 + MediaQuery.of(context).padding.bottom),
          children: [
            Center(
              child: Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  image: DecorationImage(image: AssetImage('assets/avatar.webp'), fit: BoxFit.cover),
                  boxShadow: [BoxShadow(color: Color(0x44000000), blurRadius: 18, offset: Offset(0, 8))],
                ),
              ),
            ),
            SizedBox(height: 12),
            Center(
              child: Text(_name,
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
            ),
            SizedBox(height: 5),
            Center(
              child: Text('已收藏 $_favCount 款 · 看过 $_recentCount 款',
                  style: TextStyle(fontSize: 12.5, color: T.tx3)),
            ),
            SizedBox(height: 24),
            _group([
              _row(Icons.notifications_none, Color(0xFFFF9F0A), '公告',
                  value: _annCount > 0 ? '$_annCount 条' : '暂无', onTap: _showAnn),
              _row(Icons.favorite_rounded, Color(0xFFFF375F), '我的收藏',
                  value: _favCount > 0 ? '$_favCount 款' : '暂无',
                  onTap: () async {
                    await Navigator.of(context)
                        .push(MaterialPageRoute(builder: (_) => const FavoritesPage()));
                    _boot();
                  }),
              _row(Icons.history, Color(0xFF5E5CE6), '最近浏览',
                  value: _recentCount > 0 ? '$_recentCount 款' : '暂无', onTap: _showRecent),
              _row(Icons.devices_rounded, Color(0xFF64D2FF), '默认平台',
                  value: _platPref.isEmpty ? '全部' : _platPref, onTap: _pickPlat),
            ]),
            SizedBox(height: 14),
            _group([
              _row(Icons.menu_book_outlined, Color(0xFFFF9F0A), '新手指南',
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => const ArticlePage(kind: 'guide')))),
              _row(Icons.handyman_outlined, Color(0xFF30D158), '游戏工具',
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => const ArticlePage(kind: 'tools')))),
              _row(Icons.speed_rounded, Color(0xFF5E5CE6), '网盘不限速',
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => const ArticlePage(kind: 'download')))),
              _row(Icons.grid_view_rounded, Color(0xFF64D2FF), '功能',
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => const InfoPage(kind: 'features')))),
              _row(Icons.help_outline_rounded, Color(0xFFFF9F0A), '常见问题',
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => const InfoPage(kind: 'faq')))),
            ]),
            SizedBox(height: 14),
            _group([
              _row(Icons.brightness_4_outlined, const Color(0xFF5E5CE6), '外观',
                  value: _modeLabel, onTap: _pickTheme),
              _row(Icons.brightness_6_outlined, Color(0xFF30D158), '屏幕亮度',
                  value: _dimLabel, onTap: _pickBrightness),
            ]),
            if (groups.isNotEmpty || contacts.isNotEmpty) ...[
              SizedBox(height: 14),
              _group([
                for (final g in groups)
                  _row(Icons.groups_outlined, Color(0xFF0A84FF), (g['name'] ?? '').toString(),
                      value: (g['qq'] ?? '').toString(), onTap: () => _open(g['url']?.toString())),
                for (final c in contacts)
                  _row(Icons.chat_bubble_outline, Color(0xFF0A84FF), (c['name'] ?? '').toString(),
                      onTap: () => _open(c['url']?.toString())),
              ]),
            ],
            SizedBox(height: 14),
            _group([
              _row(Icons.backup_outlined, Color(0xFF30D158), '备份与恢复',
                  onTap: () async {
                    await Navigator.of(context)
                        .push(MaterialPageRoute(builder: (_) => const BackupPage()));
                    _boot();
                  }),
              _row(Icons.cleaning_services_outlined, Color(0xFFFF375F), '清除缓存',
                  onTap: _clearCache),
              _row(Icons.info_outline, Color(0xFF8E8E93), '关于', value: 'v$kAppVersion',
                  onTap: () => Navigator.of(context)
                      .push(MaterialPageRoute(builder: (_) => AboutPage()))),
            ]),
            SizedBox(height: 22),
            GestureDetector(
              onTap: () => _open('https://tkporl.github.io/mrhyfx/'),
              child: Container(
                height: 46,
                decoration: BoxDecoration(
                  color: T.card,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: T.line, width: 0.5),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.public, size: 16, color: T.tx2),
                    SizedBox(width: 7),
                    Text('访问网页版', style: TextStyle(fontSize: 13.5, color: T.tx2)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickBrightness() async {
    await showModalBottomSheet(
      context: context,
      backgroundColor: T.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (c) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('屏幕亮度',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: T.tx)),
              SizedBox(height: 4),
              Text('只影响 APP 画面，不改系统亮度',
                  style: TextStyle(fontSize: 12, color: T.tx3)),
              SizedBox(height: 10),
              ValueListenableBuilder<double>(
                valueListenable: Dim.value,
                builder: (c2, v, _) => Column(
                  children: [
                    Row(
                      children: [
                        Icon(Icons.brightness_low_rounded, size: 18, color: T.tx3),
                        Expanded(
                          child: SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              trackHeight: 3,
                              thumbShape: RoundSliderThumbShape(enabledThumbRadius: 8),
                              overlayShape: SliderComponentShape.noOverlay,
                              activeTrackColor: T.ac,
                              inactiveTrackColor: T.card2,
                              thumbColor: T.ac,
                            ),
                            child: Slider(
                              min: 0,
                              max: 0.6,
                              value: v,
                              onChanged: (x) {
                                Dim.value.value = x;
                                setState(() => _dimLabel = '${((1 - x / 0.6) * 100).round()}%');
                              },
                            ),
                          ),
                        ),
                        Icon(Icons.brightness_high_rounded, size: 18, color: T.tx3),
                      ],
                    ),
                    SizedBox(height: 4),
                    GestureDetector(
                      onTap: () {
                        Dim.value.value = 0;
                        setState(() => _dimLabel = '100%');
                      },
                      child: Text('恢复默认亮度',
                          style: TextStyle(fontSize: 12.5, color: T.ac)),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 6),
            ],
          ),
        ),
      ),
    );
  }

  void _syncModeLabel() {
    final m = ThemeCtrl.mode.value;
    _modeLabel = m == ThemeMode.light ? '浅色' : m == ThemeMode.system ? '跟随系统' : '深色';
  }

  // 2026-12-04：默认平台。与首页筛选条共用 Store 里的同一个值，改这边首页立刻跟着变。
  // 弹窗样式照「公告」：居中圆角卡片 + 标题 + 右上关闭，内容一行一个平台。
  Future<void> _pickPlat() async {
    const plats = ['', 'PC', 'PC+安卓'];
    String label(String p) => p.isEmpty ? '全部' : (p == 'PC' ? 'PC 电脑' : '双端 PC+安卓');
    final picked = await showDialog<String>(
      context: context,
      barrierColor: Colors.black.withOpacity(0.55),
      builder: (c) => Dialog(
        backgroundColor: T.card,
        insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 44),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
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
                          Text('默认平台',
                              style: TextStyle(
                                  fontSize: 18, fontWeight: FontWeight.w700, color: T.tx)),
                          const SizedBox(height: 2),
                          Text('只影响首页游戏库，搜索仍搜全部',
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
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 14),
                child: Column(
                  children: [
                    for (var i = 0; i < plats.length; i++) ...[
                      if (i > 0) Divider(height: 1, color: T.line),
                      InkWell(
                        onTap: () => Navigator.of(c).pop(plats[i]),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(label(plats[i]),
                                    style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: plats[i] == _platPref
                                            ? FontWeight.w700
                                            : FontWeight.w400,
                                        color: plats[i] == _platPref ? T.tx : T.tx2)),
                              ),
                              if (plats[i] == _platPref)
                                Icon(Icons.check_rounded, size: 18, color: T.ac),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    await Store.setPlatPref(picked);
    if (mounted) setState(() => _platPref = picked);
  }

  Future<void> _pickTheme() async {
    final picked = await showModalBottomSheet<ThemeMode>(
      context: context,
      backgroundColor: T.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(18, 16, 18, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('外观', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              ),
            ),
            for (final e in [
              (ThemeMode.dark, '深色', '全黑背景，夜里看舒服'),
              (ThemeMode.light, '浅色', '白底深字，白天更清楚'),
              (ThemeMode.system, '跟随系统', '跟手机设置走'),
            ])
              ListTile(
                title: Text(e.$2, style: const TextStyle(fontSize: 15)),
                subtitle: Text(e.$3, style: TextStyle(fontSize: 12, color: T.tx3)),
                trailing: ThemeCtrl.mode.value == e.$1
                    ? const Icon(Icons.check, size: 18, color: T.ac)
                    : null,
                onTap: () => Navigator.pop(c, e.$1),
              ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
    if (picked != null) {
      await ThemeCtrl.set(picked);
      if (mounted) setState(_syncModeLabel);
    }
  }

  Widget _brightnessRow() {
    return Padding(
      padding: EdgeInsets.fromLTRB(14, 10, 14, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 27,
                height: 27,
                decoration: BoxDecoration(
                    color: Color(0xFF30D158), borderRadius: BorderRadius.circular(8)),
                child: Icon(Icons.brightness_6, size: 15, color: Colors.white),
              ),
              SizedBox(width: 11),
              Expanded(child: Text('屏幕亮度', style: TextStyle(fontSize: 14))),
              Text('拖动调节', style: TextStyle(fontSize: 12, color: T.tx3)),
            ],
          ),
          const SizedBox(height: 6),
          ValueListenableBuilder<double>(
            valueListenable: Dim.value,
            builder: (c, v, _) => SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 3,
                thumbShape: RoundSliderThumbShape(enabledThumbRadius: 8),
                overlayShape: SliderComponentShape.noOverlay,
                activeTrackColor: T.ac,
                inactiveTrackColor: T.card2,
                thumbColor: T.ac,
              ),
              child: Slider(
                min: 0,
                max: 0.6,
                value: v,
                onChanged: (x) => Dim.value.value = x,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _group(List<Widget> children) {
    final items = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        items.add(Divider(height: 0.5, thickness: 0.5, indent: 52, color: T.line));
      }
      items.add(children[i]);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Material(color: T.card, child: Column(children: items)),
    );
  }

  Widget _row(IconData ic, Color tint, String label, {String? value, VoidCallback? onTap}) => InkWell(
        onTap: onTap ?? () => Tip.show(context, '$label 还在做，先看别的'),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              Container(
                width: 27,
                height: 27,
                decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(8)),
                child: Icon(ic, size: 15, color: Colors.white),
              ),
              SizedBox(width: 11),
              Expanded(child: Text(label, style: TextStyle(fontSize: 14))),
              if (value != null && value.isNotEmpty)
                Text(value, style: TextStyle(fontSize: 12.5, color: T.tx3)),
              SizedBox(width: 6),
              Icon(Icons.chevron_right, size: 16, color: T.tx3),
            ],
          ),
        ),
      );

  Future<void> _clearCache() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => Dialog(
        backgroundColor: T.card,
        insetPadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 90),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('清除本地数据？',
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: T.tx)),
              const SizedBox(height: 8),
              Text('会清掉收藏和最近浏览记录，图片缓存也会重新下载；这个操作不能撤销。',
                  style:
                      TextStyle(fontSize: 12.5, height: 1.6, color: T.tx2)),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => Navigator.pop(c, false),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        decoration: BoxDecoration(
                          border: Border.all(color: T.line, width: 0.8),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Center(
                          child: Text('再想想',
                              style: TextStyle(
                                  fontSize: 13.5, color: T.tx2)),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => Navigator.pop(c, true),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFF375F).withOpacity(0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Center(
                          child: Text('确认清除',
                              style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFFFF375F))),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (ok != true) return;
    Tip.show(context, '正在清除…');
    await Store.clearAll();
    await Cache.clear();
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    setState(() {
      _favCount = 0;
      _recentCount = 0;
    });
    Tip.show(context, '缓存与收藏记录已清除');
  }

  Future<void> _showAnn() async {
    await showAnnouncements(context);
  }

  Widget _annItem(Map a) {
    final title = (a['title'] ?? '').toString().trim();
    final body = (a['body'] ?? '').toString();
    // 标题与弹层标题重名时不重复显示（站长曾把标题也写成「公告」）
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
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: T.line, width: 0.5))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showTitle) ...[
            Text(title, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: T.tx)),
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
                  onTap: () => _open(button['url']),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: T.ac.withOpacity(0.10),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.open_in_new, size: 13, color: T.ac),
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
                  onTap: () => _open(u),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: T.ac.withOpacity(0.10),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.open_in_new, size: 13, color: T.ac),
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

  Future<void> _showRecent() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const HistoryPage()),
    );
    _boot();
  }
}
