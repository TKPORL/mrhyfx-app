import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/game.dart';

class Store {
  static SharedPreferences? _p;
  static Future<SharedPreferences> get _prefs async =>
      _p ??= await SharedPreferences.getInstance();

  static Future<Set<int>> favs() async {
    final p = await _prefs;
    final raw = p.getString('favs');
    if (raw == null) return {};
    try {
      return (jsonDecode(raw) as List).map((e) => (e as num).toInt()).toSet();
    } catch (_) {
      return {};
    }
  }

  static Future<void> saveFavs(Set<int> v) async {
    final p = await _prefs;
    await p.setString('favs', jsonEncode(v.toList()));
  }

  static Future<List<int>> recent() async {
    final p = await _prefs;
    final raw = p.getString('recent');
    if (raw == null) return [];
    try {
      return (jsonDecode(raw) as List).map((e) => (e as num).toInt()).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> pushRecent(int id) async {
    final current = await recent();
    final list = <int>[id, ...current.where((item) => item != id)];
    final p = await _prefs;
    await p.setString('recent', jsonEncode(list));
  }

  static Future<void> setRecent(List<int> v) async {
    final p = await _prefs;
    await p.setString('recent', jsonEncode(v));
  }

  // ===== 2026-12-17：收藏 / 最近浏览「只留不删」+ 本地快照 =====
  // 以前 id 对不上就从本地删掉（reconcile 里 retainAll），站长改个标题或换张封面就全丢。
  // 现在：① 本地存快照（下架了也能显示、能看详情）② id 变了按 page+标题 / page+封面 找回新 id
  // （网页上改了游戏，APP 里还是同一个游戏，只是内容跟着变）③ 怎么都找不到也保留。

  static String coverName(String url) {
    final s = url.split('?').first;
    final i = s.lastIndexOf('/');
    return i >= 0 ? s.substring(i + 1) : s;
  }

  static Future<Map<String, dynamic>> snapshots() async {
    final p = await _prefs;
    final raw = p.getString('game_snap');
    if (raw == null || raw.isEmpty) return <String, dynamic>{};
    try {
      final v = jsonDecode(raw);
      return v is Map ? v.cast<String, dynamic>() : <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  static Future<void> _saveSnaps(Map<String, dynamic> m) async {
    final p = await _prefs;
    await p.setString('game_snap', jsonEncode(m));
  }

  static Map<String, dynamic> _mergeSnap(Map<String, dynamic>? old, Map<String, dynamic> nw) {
    final out = <String, dynamic>{};
    if (old != null) out.addAll(old);
    out.addAll(nw);
    // 列表数据是轻量的（intro/code/links 都为空）→ 新值空就保留旧值
    if ((nw['intro'] ?? '').toString().isEmpty && (old?['intro'] ?? '').toString().isNotEmpty) {
      out['intro'] = old!['intro'];
    }
    if ((nw['code'] ?? '').toString().isEmpty && (old?['code'] ?? '').toString().isNotEmpty) {
      out['code'] = old!['code'];
    }
    final nl = (nw['links'] as List?) ?? const [];
    final ol = (old?['links'] as List?) ?? const [];
    if (nl.isEmpty && ol.isNotEmpty) out['links'] = ol;
    final ns = (nw['shots'] as List?) ?? const [];
    final os = (old?['shots'] as List?) ?? const [];
    if (ns.isEmpty && os.isNotEmpty) out['shots'] = os;
    if ((nw['linkPc'] ?? '').toString().isEmpty && (old?['linkPc'] ?? '').toString().isNotEmpty) {
      out['linkPc'] = old!['linkPc'];
    }
    if ((nw['linkMobile'] ?? '').toString().isEmpty && (old?['linkMobile'] ?? '').toString().isNotEmpty) {
      out['linkMobile'] = old!['linkMobile'];
    }
    return out;
  }

  /// 把一条游戏写进本地快照（浅字段覆盖；详情字段空着就保留旧值）
  static Future<void> putSnapshot(Game g) async {
    if (g.id == 0) return;
    final m = await snapshots();
    final k = '${g.id}';
    final ov = m[k];
    final old = ov is Map ? ov.cast<String, dynamic>() : null;
    m[k] = _mergeSnap(old, g.toJson());
    await _saveSnaps(m);
  }

  /// 快照还原成 Game（已下架 / 已改名的旧收藏靠它显示）
  static Future<Map<int, Game>> snapshotGames() async {
    final m = await snapshots();
    final out = <int, Game>{};
    for (final k in m.keys) {
      final v = m[k];
      if (v is! Map) continue;
      try {
        final g = Game.fromJson(v.cast<String, dynamic>());
        if (g.id != 0) out[g.id] = g;
      } catch (_) {}
    }
    return out;
  }

  static Future<Set<int>> syncFavs(List<Game> all) async {
    final cur = await favs();
    if (cur.isEmpty || all.isEmpty) return cur;
    final out = (await _syncIds(cur.toList(), all)).toSet();
    await saveFavs(out);
    return out;
  }

  static Future<List<int>> syncRecent(List<Game> all) async {
    final cur = await recent();
    if (cur.isEmpty || all.isEmpty) return cur;
    final out = await _syncIds(cur, all);
    await setRecent(out);
    return out;
  }

  /// 把本地 id 列表对齐到最新全量列表：
  ///   1) id 还在 → 刷新快照
  ///   2) id 不在了 → 按 page+标题 / page+封面 找回新 id（改标题、换封面的情况）
  ///   3) 还是找不到 → 原样保留（站长删了也留在收藏 / 浏览里，用快照显示）
  static Future<List<int>> _syncIds(List<int> ids, List<Game> all) async {
    final byId = <int, Game>{};
    final byTitle = <String, Game>{};
    final byCover = <String, Game>{};
    for (final g in all) {
      byId[g.id] = g;
      byTitle['${g.page}|${g.title}'] = g;
      byCover['${g.page}|${coverName(g.cover)}'] = g;
    }
    final snaps = await snapshots();
    var dirty = false;
    final out = <int>[];
    final seen = <int>{};
    for (final id in ids) {
      Game? hit = byId[id];
      if (hit == null) {
        final sv = snaps['$id'];
        if (sv is Map) {
          final s = sv.cast<String, dynamic>();
          final p = (s['page'] ?? '').toString();
          final t = (s['title'] ?? '').toString();
          final c = coverName((s['cover'] ?? '').toString());
          hit = byTitle['$p|$t'] ?? byCover['$p|$c'];
        }
      }
      final nid = hit?.id ?? id;
      if (!seen.add(nid)) continue; // 两个旧 id 指向同一个游戏 → 只留一条
      out.add(nid);
      if (hit != null) {
        final ov = snaps['$id'];
        final old = ov is Map ? ov.cast<String, dynamic>() : null;
        snaps['$nid'] = _mergeSnap(old, hit.toJson());
        if (nid != id) snaps.remove('$id'); // 旧 id 的快照搬走，避免同一款出现两条
        dirty = true;
      }
    }
    if (dirty) await _saveSnaps(snaps);
    return out;
  }

  // ===== 2026-12-17：备份 / 恢复（导出为一个 JSON 文件；换机、重装、清数据后能补回来）=====
  static const String backupApp = 'tsinho_gamebox';
  static const int backupVer = 1;

  /// 导出：收藏 + 最近浏览 + 本地快照
  static Future<Map<String, dynamic>> exportBackup() async {
    return <String, dynamic>{
      'app': backupApp,
      'kind': 'backup',
      'v': backupVer,
      'exportedAt': DateTime.now().toIso8601String(),
      'favs': (await favs()).toList(),
      'recent': await recent(),
      'game_snap': await snapshots(),
    };
  }

  /// 恢复：并集合并（不删现有收藏/浏览），返回合并后的数量。
  /// 文件格式不对时抛 FormatException，由调用方提示。
  static Future<Map<String, int>> importBackup(dynamic data) async {
    if (data is! Map) throw const FormatException('不是有效的备份文件');
    if (data['app'] != backupApp || data['kind'] != 'backup') {
      throw const FormatException('不是 Tsinho 游戏库的备份文件');
    }
    List<int> toInts(dynamic raw) {
      final out = <int>[];
      if (raw is List) {
        for (final e in raw) {
          if (e is num) {
            out.add(e.toInt());
          } else {
            final v = int.tryParse('$e');
            if (v != null) out.add(v);
          }
        }
      }
      return out;
    }

    // 收藏：并集
    final curFavs = await favs();
    curFavs.addAll(toInts(data['favs']));
    await saveFavs(curFavs);

    // 最近浏览：现有顺序在前，导入里没见过的追加在后
    final curRecent = await recent();
    final seen = curRecent.toSet();
    final mergedRecent = <int>[...curRecent];
    for (final id in toInts(data['recent'])) {
      if (seen.add(id)) mergedRecent.add(id);
    }
    await setRecent(mergedRecent);

    // 快照：导入的当旧值、现有的当新值（现有非空字段优先）
    final curSnap = await snapshots();
    final inSnap = data['game_snap'];
    if (inSnap is Map) {
      for (final e in inSnap.entries) {
        final k = '${e.key}';
        final v = e.value;
        if (v is! Map) continue;
        final cur = curSnap[k];
        final oldMap = v.cast<String, dynamic>();
        if (cur is Map) {
          curSnap[k] = _mergeSnap(oldMap, cur.cast<String, dynamic>());
        } else {
          curSnap[k] = oldMap;
        }
      }
      await _saveSnaps(curSnap);
    }
    return {'favs': curFavs.length, 'recent': mergedRecent.length};
  }

  static Future<String?> stamp() async => (await _prefs).getString('data_stamp');
  static Future<void> setStamp(String v) async => (await _prefs).setString('data_stamp', v);

  // 2026-12-04：首页平台筛选（'' 全部 / 'PC' / 'PC+安卓'）。
  // 首页筛选条与「我的 → 默认平台」共用这一个值，改哪边两边都同步。
  static Future<String> platPref() async => (await _prefs).getString('home_plat') ?? '';
  static Future<void> setPlatPref(String v) async => (await _prefs).setString('home_plat', v);

  static Future<void> clearAll() async {
    final p = await _prefs;
    await p.remove('favs');
    await p.remove('recent');
    await p.remove('game_snap');
  }

  static Future<String?> avatarPath() async => (await _prefs).getString('avatar');
  static Future<void> setAvatarPath(String v) async => (await _prefs).setString('avatar', v);

  static Future<String> name() async => (await _prefs).getString('name') ?? 'Tsinho';
  static Future<void> setName(String v) async => (await _prefs).setString('name', v);
}
