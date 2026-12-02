import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/comments_api.dart';
import 'theme.dart';
import 'tip.dart';

/// 留言板：求助帖评论区，与网页 qzt.html 的评论区共用同一份数据。
/// 楼层规则与网页一致：顶层按置顶 + 最新活动倒序，回复按时间正序挂在父评论下面。
class CommentsPage extends StatefulWidget {
  final bool autoFocus;
  const CommentsPage({super.key, this.autoFocus = false});
  @override
  State<CommentsPage> createState() => _CommentsPageState();
}

class _Thread {
  final AppComment root;
  final List<AppComment> replies;
  final DateTime? latest;
  const _Thread(this.root, this.replies, this.latest);
}

class _CommentsPageState extends State<CommentsPage> {
  static const _kNick = 'mrhx_comment_nick';
  static const _kMail = 'mrhx_comment_mail';

  final _sc = ScrollController();
  final _textFocus = FocusNode();
  final _nickCtl = TextEditingController();
  final _mailCtl = TextEditingController();
  final _textCtl = TextEditingController();

  List<AppComment> _list = [];
  Map<String, String> _nickOf = {};
  int _total = 0;
  int _loaded = 0;
  bool _loading = true;
  bool _more = false;
  bool _sending = false;
  String? _err;
  String? _replyToId;
  String? _replyToNick;
  String? _highlightId;

  @override
  void initState() {
    super.initState();
    _sc.addListener(_onScroll);
    _restoreIdentity();
    _load(reset: true);
    if (widget.autoFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _textFocus.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _sc.dispose();
    _textFocus.dispose();
    _nickCtl.dispose();
    _mailCtl.dispose();
    _textCtl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_sc.hasClients || _loading || _more) return;
    if (_loaded >= _total) return;
    if (_sc.position.pixels >= _sc.position.maxScrollExtent - 240) _load();
  }

  Future<void> _restoreIdentity() async {
    final p = await SharedPreferences.getInstance();
    final n = p.getString(_kNick) ?? '';
    final m = p.getString(_kMail) ?? '';
    if (!mounted) return;
    if (n.isNotEmpty) _nickCtl.text = n;
    if (m.isNotEmpty) _mailCtl.text = m;
  }

  Future<void> _load({bool reset = false}) async {
    if (reset) {
      if (_list.isEmpty) _loading = true;
    } else {
      if (_more) return;
      setState(() => _more = true);
    }
    try {
      final data = await CommentsApi.fetch(
        offset: reset ? 0 : _loaded,
        limit: 30,
      );
      var next = reset
          ? <AppComment>[...data.list]
          : <AppComment>[..._list, ...data.list];
      // 分页首屏可能从回复开始，父评论在更早的位置——按 pid 补拉，楼层才不会散
      final have = next.map((c) => c.id).toSet();
      final missing = next
          .map((c) => c.pid)
          .whereType<String>()
          .where((p) => !have.contains(p))
          .toSet()
          .toList();
      if (missing.isNotEmpty) {
        final extra = await CommentsApi.fetchByIds(missing);
        if (extra.isNotEmpty) next = [...next, ...extra];
      }
      if (!mounted) return;
      setState(() {
        _list = next;
        _nickOf = {for (final c in next) c.id: c.nick};
        _total = data.total;
        _loaded = reset ? data.list.length : _loaded + data.list.length;
        _loading = false;
        _more = false;
        _err = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _more = false;
        _err = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  void _startReply(AppComment c) {
    setState(() {
      _replyToId = c.id;
      _replyToNick = c.nick;
      _highlightId = c.id;
    });
    _textFocus.requestFocus();
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted && _highlightId == c.id) {
        setState(() => _highlightId = null);
      }
    });
  }

  Future<void> _send() async {
    final nick = _nickCtl.text.trim();
    final mail = _mailCtl.text.trim();
    final text = _textCtl.text.trim();
    if (nick.isEmpty) {
      Tip.show(context, '请先填个昵称');
      return;
    }
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(mail)) {
      Tip.show(context, '请填写常用邮箱，站长回复会发到这里');
      return;
    }
    if (text.isEmpty) {
      Tip.show(context, '写点什么再发吧');
      return;
    }
    setState(() => _sending = true);
    try {
      await CommentsApi.post(
        nick: nick,
        email: mail,
        content: text,
        pid: _replyToId,
      );
      final p = await SharedPreferences.getInstance();
      await p.setString(_kNick, nick);
      await p.setString(_kMail, mail);
      if (!mounted) return;
      _textCtl.clear();
      setState(() {
        _replyToId = null;
        _replyToNick = null;
        _highlightId = null;
      });
      FocusScope.of(context).unfocus();
      await _load(reset: true);
      if (mounted && _sc.hasClients) _sc.jumpTo(0);
      if (mounted) Tip.show(context, '留言已发送');
    } catch (e) {
      if (mounted) Tip.show(context, e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  String _rel(DateTime? t) {
    if (t == null) return '';
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return '刚刚';
    if (d.inHours < 1) return '${d.inMinutes} 分钟前';
    if (d.inDays < 1) return '${d.inHours} 小时前';
    if (d.inDays < 7) return '${d.inDays} 天前';
    final m = t.month.toString().padLeft(2, '0');
    final day = t.day.toString().padLeft(2, '0');
    return '${t.year}-$m-$day';
  }

  String _parentNick(String? pid) {
    if (pid == null) return '';
    return _nickOf[pid] ?? '';
  }

  List<_Thread> _buildThreads() {
    final byId = {for (final c in _list) c.id: c};
    final children = <String, List<AppComment>>{};
    final roots = <AppComment>[];
    for (final c in _list) {
      final p = c.pid;
      if (p != null && byId.containsKey(p)) {
        children.putIfAbsent(p, () => []).add(c);
      } else {
        roots.add(c);
      }
    }

    DateTime? latestOf(AppComment r) {
      var t = r.createdAt;
      void walk(String id) {
        for (final c in children[id] ?? const <AppComment>[]) {
          final ct = c.createdAt;
          final cur = t;
          if (ct != null && (cur == null || ct.isAfter(cur))) t = ct;
          walk(c.id);
        }
      }

      walk(r.id);
      return t;
    }

    final threads = roots.map((r) {
      final flat = <AppComment>[];
      void walk(String id) {
        final list = [...(children[id] ?? const <AppComment>[])];
        list.sort((a, b) {
          final x = a.createdAt;
          final y = b.createdAt;
          if (x == null && y == null) return 0;
          if (x == null) return -1;
          if (y == null) return 1;
          return x.compareTo(y);
        });
        for (final c in list) {
          flat.add(c);
          walk(c.id);
        }
      }

      walk(r.id);
      return _Thread(r, flat, latestOf(r));
    }).toList();

    threads.sort((a, b) {
      final pin = (b.root.pinned ? 1 : 0) - (a.root.pinned ? 1 : 0);
      if (pin != 0) return pin;
      final x = a.latest;
      final y = b.latest;
      if (x == null && y == null) return 0;
      if (x == null) return 1;
      if (y == null) return -1;
      return y.compareTo(x);
    });
    return threads;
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
          '留言板',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: T.tx,
            letterSpacing: -0.2,
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(child: _body()),
          _composer(),
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading && _list.isEmpty) {
      return Center(child: CircularProgressIndicator(color: T.ac));
    }
    if (_err != null && _list.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_err!,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: T.tx2, height: 1.6)),
              SizedBox(height: 14),
              GestureDetector(
                onTap: () => _load(reset: true),
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 18, vertical: 9),
                  decoration: BoxDecoration(
                    color: T.ac.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text('重试',
                      style: TextStyle(
                          fontSize: 13,
                          color: T.ac,
                          fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (_list.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.chat_bubble_outline_rounded, size: 30, color: T.tx3),
            SizedBox(height: 10),
            Text('还没有留言，来求第一个游戏吧',
                style: TextStyle(fontSize: 13, color: T.tx3)),
          ],
        ),
      );
    }
    final threads = _buildThreads();
    return RefreshIndicator(
      color: T.ac,
      backgroundColor: T.card,
      onRefresh: () => _load(reset: true),
      child: ListView.separated(
        controller: _sc,
        physics: AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        padding: EdgeInsets.fromLTRB(16, 2, 16, 14),
        itemCount: threads.length + 2,
        separatorBuilder: (_, __) => SizedBox(height: 1),
        itemBuilder: (c, i) {
          if (i == 0) return _header();
          if (i == threads.length + 1) return _footer();
          return _threadView(threads[i - 1]);
        },
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: EdgeInsets.only(bottom: 6, top: 2),
      child: Row(
        children: [
          Icon(Icons.forum_outlined, size: 14, color: T.ac),
          SizedBox(width: 6),
          Expanded(
            child: Text(
              '求助帖评论区 · 共 $_total 条 · 站长回复会发到邮箱',
              style: TextStyle(fontSize: 11.5, color: T.tx3),
            ),
          ),
        ],
      ),
    );
  }

  Widget _footer() {
    if (_more) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: 14),
        child: Center(
          child: SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 1.6, color: T.ac),
          ),
        ),
      );
    }
    if (_loaded >= _total) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: Text('到底了', style: TextStyle(fontSize: 11.5, color: T.tx3)),
        ),
      );
    }
    return SizedBox(height: 20);
  }

  Widget _threadView(_Thread th) {
    return Container(
      margin: EdgeInsets.only(bottom: 6),
      padding: EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: T.line, width: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _item(th.root),
          if (th.replies.isNotEmpty)
            Padding(
              padding: EdgeInsets.only(left: 18, top: 2),
              child: Container(
                decoration: BoxDecoration(
                  border: Border(left: BorderSide(color: T.line, width: 2)),
                ),
                padding: EdgeInsets.only(left: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children:
                      th.replies.map((c) => _item(c, reply: true)).toList(),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _item(AppComment c, {bool reply = false}) {
    final replyNick = _parentNick(c.pid);
    final hl = _highlightId == c.id;
    final av = reply ? 26.0 : 34.0;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      margin: EdgeInsets.only(top: reply ? 2.0 : 0.0),
      padding: EdgeInsets.symmetric(horizontal: 8, vertical: reply ? 6.0 : 9.0),
      decoration: BoxDecoration(
        color: hl ? T.ac.withOpacity(0.10) : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: av,
            height: av,
            decoration: BoxDecoration(
              color: T.ac.withOpacity(0.12),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                c.nick.isEmpty ? '匿' : c.nick.substring(0, 1).toUpperCase(),
                style: TextStyle(
                  fontSize: reply ? 11.5 : 13.5,
                  fontWeight: FontWeight.w700,
                  color: T.ac,
                ),
              ),
            ),
          ),
          SizedBox(width: reply ? 8 : 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              c.nick,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: reply ? 12.5 : 13.0,
                                fontWeight: FontWeight.w600,
                                color: T.tx,
                              ),
                            ),
                          ),
                          if (c.pinned) ...[
                            SizedBox(width: 6),
                            Container(
                              padding: EdgeInsets.symmetric(
                                  horizontal: 5, vertical: 1),
                              decoration: BoxDecoration(
                                color: T.tx3.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text('置顶',
                                  style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w600,
                                      color: T.tx3)),
                            ),
                          ],
                          if (c.isAdmin) ...[
                            SizedBox(width: 6),
                            Container(
                              padding: EdgeInsets.symmetric(
                                  horizontal: 5, vertical: 1),
                              decoration: BoxDecoration(
                                color: T.ac.withOpacity(0.14),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text('站长',
                                  style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                      color: T.ac)),
                            ),
                          ],
                        ],
                      ),
                    ),
                    SizedBox(width: 8),
                    Text(_rel(c.createdAt),
                        style: TextStyle(fontSize: 10.5, color: T.tx3)),
                  ],
                ),
                if (replyNick.isNotEmpty)
                  Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: Text('回复 @$replyNick',
                        style: TextStyle(fontSize: 10.5, color: T.tx3)),
                  ),
                SizedBox(height: 4),
                Text(
                  c.content,
                  style: TextStyle(
                    fontSize: reply ? 13.0 : 13.5,
                    height: 1.55,
                    color: T.tx,
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: GestureDetector(
                    onTap: () => _startReply(c),
                    behavior: HitTestBehavior.opaque,
                    child: Padding(
                      padding: EdgeInsets.only(top: 4, left: 12, bottom: 2),
                      child: Text('回复',
                          style: TextStyle(fontSize: 11.5, color: T.tx3)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _composer() {
    return Container(
      decoration: BoxDecoration(
        color: T.sheet,
        border: Border(top: BorderSide(color: T.line, width: 0.6)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(14, 8, 14, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_replyToNick != null)
                Padding(
                  padding: EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      Icon(Icons.reply_rounded, size: 14, color: T.ac),
                      SizedBox(width: 5),
                      Expanded(
                        child: Text('回复 @$_replyToNick',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11.5, color: T.ac)),
                      ),
                      GestureDetector(
                        onTap: () => setState(() {
                          _replyToId = null;
                          _replyToNick = null;
                        }),
                        behavior: HitTestBehavior.opaque,
                        child: Padding(
                          padding: EdgeInsets.all(2),
                          child: Icon(Icons.close_rounded,
                              size: 15, color: T.tx3),
                        ),
                      ),
                    ],
                  ),
                ),
              Row(
                children: [
                  SizedBox(width: 88, child: _field(_nickCtl, '昵称')),
                  SizedBox(width: 8),
                  Expanded(
                    child: _field(_mailCtl, '邮箱（站长回复发这里）',
                        keyboardType: TextInputType.emailAddress),
                  ),
                ],
              ),
              SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: _field(
                      _textCtl,
                      _replyToNick != null ? '回复 @$_replyToNick' : '想求什么游戏？',
                      minLines: 1,
                      maxLines: 4,
                      focusNode: _textFocus,
                    ),
                  ),
                  SizedBox(width: 8),
                  GestureDetector(
                    onTap: _sending ? null : _send,
                    child: Container(
                      height: 40,
                      padding: EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: T.ac.withOpacity(_sending ? 0.5 : 1.0),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        child: _sending
                            ? SizedBox(
                                width: 15,
                                height: 15,
                                child: CircularProgressIndicator(
                                    strokeWidth: 1.8, color: Colors.black),
                              )
                            : Text('发送',
                                style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.black)),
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
  }

  Widget _field(
    TextEditingController ctl,
    String hint, {
    int minLines = 1,
    int maxLines = 1,
    TextInputType? keyboardType,
    FocusNode? focusNode,
  }) {
    return TextField(
      controller: ctl,
      focusNode: focusNode,
      minLines: minLines,
      maxLines: maxLines,
      keyboardType: keyboardType,
      textInputAction:
          maxLines > 1 ? TextInputAction.newline : TextInputAction.next,
      style: TextStyle(fontSize: 13, color: T.tx, height: 1.4),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(fontSize: 12.5, color: T.tx3),
        isDense: true,
        filled: true,
        fillColor: T.card2.withOpacity(0.62),
        contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}
