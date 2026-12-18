import 'package:flutter/material.dart';

import 'theme.dart';

/// APP 内「常见问题」静态页（2026-12-18：去掉「功能」页，FAQ 重写——去掉「更新」类，
/// 只留用户真正会遇到的：下载 / 解压 / 运行 / 找游戏 / 收藏与换机）。
class InfoPage extends StatelessWidget {
  final String kind;
  const InfoPage({super.key, this.kind = 'faq'});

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
        title: Text('常见问题',
            style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: T.tx,
                letterSpacing: -0.2)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 40),
        children: [_faq(context)],
      ),
    );
  }

  Widget _faq(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('出问题先看这里',
            style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: T.tx,
                letterSpacing: -0.4)),
        const SizedBox(height: 8),
        Text('按「下载 → 解压 → 运行 → 找游戏 → 收藏」五类整理，对着症状找；还没解决就去「求助帖」留言说清楚卡在哪一步。',
            style: TextStyle(fontSize: 13, height: 1.7, color: T.tx2)),
        for (final sec in _faqData) ...[
          Padding(
            padding: const EdgeInsets.only(top: 20, bottom: 8),
            child: Row(
              children: [
                Container(
                  width: 3,
                  height: 13,
                  decoration: BoxDecoration(
                      color: const Color(0xFFE5484D),
                      borderRadius: BorderRadius.circular(2)),
                ),
                const SizedBox(width: 7),
                Text(sec.$1,
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: T.tx)),
              ],
            ),
          ),
          for (final qa in sec.$2) _faqCard(qa.$1, qa.$2),
        ],
      ],
    );
  }

  Widget _faqCard(String q, String a) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 12),
      decoration: BoxDecoration(
        color: T.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: T.line, width: 0.6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                margin: const EdgeInsets.only(top: 1),
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF1E6),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Center(
                  child: Text('?',
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFC2410C))),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(q,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        height: 1.45,
                        color: T.tx)),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Padding(
            padding: const EdgeInsets.only(left: 26),
            child: Text(a,
                style: TextStyle(fontSize: 12.5, height: 1.7, color: T.tx2)),
          ),
        ],
      ),
    );
  }
}

const List<(String, List<(String, String)>)> _faqData = [
  ('下载', [
    ('点「获取下载」后，按钮没反应 / 打不开', 'APP 会依次试几条线路，偶尔全失败就再点一次；还是不行换个网络（切 Wi-Fi / 流量），或在浏览器里打开网页版点。'),
    ('下载很慢 / 没会员', '网盘限速是常态。看「我的 → 网盘不限速」里的教程，按自家网速选一条；有会员的下载会快很多。'),
    ('链接点开是一堆「学习资料」，不是游戏', '那是网盘链接的伪装。里面的视频 / 压缩包就是游戏，认准要下的文件，别管其他无关的。'),
    ('提示密码错误，但复制的就是解压码', '多数是 mp4 类型的资源：换手机下载，清晰度必须选原画。被转码过的文件，密码对也解不开，只能重下。'),
    ('提示文件损坏 / CRC 校验失败', '文件没下载完整，不是解压码问题。重下出错的那个分卷；没会员下载慢，看网盘不限速教程。'),
    ('下载下来是一张图片 / 打不开的视频', '后缀被故意改过，内容还是压缩包：把 jpg、png、mp4、psd 改成 .zip 或 .rar 再解。'),
    ('在网盘里直接解压，一直报错', '网盘不能在线解：先转存到自己网盘 → 下载到本机 → 用 WinRAR / RAR 解。'),
  ]),
  ('解压', [
    ('找不到解压码 / 「解压码」按钮不显示', '游戏详情页底部有「解压码」按钮，点一下自动复制；没有按钮的游戏，解压码写在详情页的「说明」里，在说明里找。'),
    ('解压码复制出来带了多余的字', '复制时把备注、空格也带上了。手动只留密码本身（比如「解压码：xxx」里的 xxx）再试一次。'),
    ('解到一半提示需要下一卷 / 缺少分卷', '带 part1 / 001 的是分卷，全部卷都要下载、放同一个文件夹，再解第一个。'),
    ('.lz4 / .enc 后缀，解压软件不认', '这两种是专用格式：去「我的 → 游戏工具」（或网站「游戏/解压工具」页）下 lz4 解压工具 / enc 解压工具。.enc 先解出 zip，再解那个 zip。'),
    ('解压出来的文件名全是乱码', '不是文件坏了，是编码问题：在 WinRAR 解压窗口里把文件名编码选成日文（Shift-JIS）再解。'),
    ('解压到一半提示路径太长 / 失败', '压缩包放太深了。挪到短路径再解，比如 D:\\game\\，别放在桌面里套好几层文件夹。'),
    ('手机怎么解压 / 改后缀', '用手机下载，清晰度选「原画」→ 用 MT 管理器长按改后缀（mp4 改 zip）→ 用 RAR 打开解压到当前文件夹。'),
  ]),
  ('运行', [
    ('打开游戏提示缺少 xxx.dll / 0xc000007b', '缺运行库：装 VC++ x64 和 x86，老游戏再补 DirectX；两个 VC++ 建议都装。'),
    ('游戏全是乱码 / 文字是方框 / 存档找不到', '日文游戏编码问题：用转区工具以日文模式启动，别去改系统区域设置。'),
    ('提示 RPGVXAce RTP is required', '缺 RPG 素材包：装游戏工具里 rpg 三件套那个 RTP，装完重开游戏。'),
    ('杀毒软件把游戏文件删了', '破解补丁常被误报：把游戏文件夹加入杀毒白名单再解压，否则文件会被悄悄删掉。'),
    ('手机能玩电脑游戏吗', '能：装 Winlator 跑 exe；吉里吉里 / ONS / Tyranor 这类按游戏类型在「游戏工具」的模拟器组里挑。'),
  ]),
  ('找游戏', [
    ('搜不到想要的游戏', '先换关键词（中文 / 英文 / 数字都试），还没有就写进求助帖，站长看到会补。'),
    ('想要某一款 / 资源失效了', '去「求助帖」留言写清楚游戏名（能附上原名 / 封面更好），站长看到会补。'),
  ]),
  ('收藏与换机', [
    ('收藏 / 最近浏览会不会自己消失', '不会自动删。收藏和浏览记录只存在手机本地，不会因为网页改标题、换封面就丢（会按帖子+标题自动对上新版本）。'),
    ('换手机 / 重装 APP 收藏会没吗', '会，记录只在本机。换机前到「我的 → 备份与恢复」导出备份文件，新手机装好 APP 后导入即可（只加不删）。'),
    ('收藏清理 / 清除缓存', '「我的 → 清除缓存」会把收藏和浏览一起清掉，清之前先在「备份与恢复」导一份。'),
  ]),
];
