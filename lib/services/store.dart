import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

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

  static Future<Set<int>> reconcileFavs(Iterable<int> validIds) async {
    final current = await favs();
    final valid = validIds.toSet();
    current.retainAll(valid);
    await saveFavs(current);
    return current;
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

  static Future<List<int>> reconcileRecent(Iterable<int> validIds) async {
    final current = await recent();
    final valid = validIds.toSet();
    final seen = <int>{};
    final cleaned = current.where((id) => valid.contains(id) && seen.add(id)).toList();
    await setRecent(cleaned);
    return cleaned;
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
  }

  static Future<String?> avatarPath() async => (await _prefs).getString('avatar');
  static Future<void> setAvatarPath(String v) async => (await _prefs).setString('avatar', v);

  static Future<String> name() async => (await _prefs).getString('name') ?? 'Tsinho';
  static Future<void> setName(String v) async => (await _prefs).setString('name', v);
}
