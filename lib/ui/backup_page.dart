import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../services/store.dart';
import 'theme.dart';
import 'tip.dart';

/// 我的 → 备份与恢复
/// 2026-12-17：把收藏 / 最近浏览 / 本地快照导出成一个 JSON 文件（存手机里），
/// 换机、重装、清数据后用同一份文件导入即可补回来。
/// 合并规则：并集（只加不删），不会把手机上已有的收藏冲掉。
class BackupPage extends StatefulWidget {
  const BackupPage({super.key});
  @override
  State<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends State<BackupPage> {
  int _favs = 0;
  int _recent = 0;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final f = await Store.favs();
    final r = await Store.recent();
    if (mounted) {
      setState(() {
        _favs = f.length;
        _recent = r.length;
      });
    }
  }

  String _stamp() {
    final n = DateTime.now();
    String two(int x) => x.toString().padLeft(2, '0');
    return '${n.year}${two(n.month)}${two(n.day)}_${two(n.hour)}${two(n.minute)}';
  }

  /// 导出为 JSON 文件。安卓上 file_picker 的 saveFile(bytes:) 会弹系统「保存到…」对话框并直接写盘。
  Future<void> _export() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final data = await Store.exportBackup();
      final text = const JsonEncoder.withIndent(' ').convert(data);
      final bytes = Uint8List.fromList(utf8.encode(text));
      final name = 'tsinho_beifen_${_stamp()}.json';
      final out = await FilePicker.platform.saveFile(
        dialogTitle: '保存备份文件',
        fileName: name,
        bytes: bytes,
      );
      if (!mounted) return;
      if (out == null) {
        Tip.show(context, '已取消导出');
      } else {
        Tip.show(context, '已导出：${out.split('/').last}');
      }
    } catch (e) {
      if (mounted) Tip.show(context, '导出失败：$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// 从 JSON 文件恢复。并集合并（只加不删）。
  Future<void> _import() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final res = await FilePicker.platform.pickFiles(
        dialogTitle: '选择备份文件',
        type: FileType.any,
        withData: true,
      );
      if (res == null || res.files.isEmpty) {
        if (mounted) Tip.show(context, '已取消');
        return;
      }
      final f = res.files.first;
      List<int>? bytes = f.bytes;
      if (bytes == null && f.path != null) {
        // 个别机型 withData 不回字节，用 path 兜底
        bytes = await File(f.path!).readAsBytes();
      }
      if (bytes == null) {
        if (mounted) Tip.show(context, '读不到文件内容，请重试');
        return;
      }
      final decoded = jsonDecode(utf8.decode(bytes));
      final n = await Store.importBackup(decoded);
      await _refresh();
      if (mounted) {
        Tip.show(context, '已恢复：收藏 ${n['favs']} 款，浏览 ${n['recent']} 款');
      }
    } on FormatException catch (e) {
      if (mounted) Tip.show(context, '恢复失败：${e.message}');
    } catch (e) {
      if (mounted) Tip.show(context, '恢复失败：$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: T.bg,
      appBar: AppBar(
        backgroundColor: T.bg,
        elevation: 0,
        title: Text('备份与恢复', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, size: 18),
          onPressed: () => Navigator.maybePop(context),
        ),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(18, 6, 18, 40),
        children: [
          Container(
            padding: EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: T.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: T.line, width: 0.5),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('现在本机有：收藏 $_favs 款 · 最近浏览 $_recent 款',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                SizedBox(height: 6),
                Text('备份文件存在你自己的手机里（下载/文件管理）。换机或重装 APP 后，用「恢复」选同一个文件即可。',
                    style: TextStyle(fontSize: 12.5, color: T.tx3, height: 1.6)),
              ],
            ),
          ),
          SizedBox(height: 18),
          _btn(Icons.upload_file_rounded, '导出备份文件', _busy ? null : _export, primary: true),
          SizedBox(height: 10),
          _btn(Icons.file_download_outlined, '从备份文件恢复', _busy ? null : _import),
          SizedBox(height: 14),
          Text('恢复是按并集合并：只把备份里多出来的补进来，手机上已有的收藏不会被删。',
              style: TextStyle(fontSize: 12, color: T.tx3, height: 1.6)),
        ],
      ),
    );
  }

  Widget _btn(IconData ic, String label, VoidCallback? onTap, {bool primary = false}) => GestureDetector(
        onTap: onTap,
        child: Container(
          height: 50,
          decoration: BoxDecoration(
            color: primary ? T.ac : T.card,
            borderRadius: BorderRadius.circular(14),
            border: primary ? null : Border.all(color: T.line, width: 0.5),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(ic, size: 18, color: primary ? Colors.black : T.tx),
              SizedBox(width: 8),
              Text(label,
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: primary ? Colors.black : T.tx)),
            ],
          ),
        ),
      );
}
