import 'package:flutter/material.dart';

import 'theme.dart';

/// APP 内「功能」「常见问题」两个静态页。
class InfoPage extends StatelessWidget {
  final String kind;
  const InfoPage({super.key, this.kind = 'features'});

  bool get _isFaq => kind == 'faq';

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
        title: Text(_isFaq ? '常见问题' : '功能',
            style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: T.tx,
                letterSpacing: -0.2)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 40),
        children: [_isFaq ? _faq(context) : _features()],
      ),
    );
  }

  Widget _features() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Tsinho 游戏库能做什么',
            style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: T.tx,
                letterSpacing: -0.4)),
        const SizedBox(height: 8),
        Text('找游戏、看详情、拿网盘链接、照着指南解压跑起来；出问题有求助帖和常见问题兜底。',
            style: TextStyle(fontSize: 13, height: 1.7, color: T.tx2)),
        const SizedBox(height: 18),
        for (var i = 0; i < _featuresData.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                for (var j = i; j < i + 2 && j < _featuresData.length; j++) ...[
                  if (j > i) const SizedBox(width: 10),
                  Expanded(child: _featureCard(_featuresData[j])),
                ],
                if (i + 1 >= _featuresData.length) const Spacer(),
              ],
            ),
          ),
      ],
    );
  }

  Widget _featureCard((String, String, String) f) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: T.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: T.line, width: 0.6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(f.$1, style: const TextStyle(fontSize: 18)),
          const SizedBox(height: 7),
          Text(f.$2,
              style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: T.tx)),
          const SizedBox(height: 4),
          Text(f.$3,
              style: TextStyle(fontSize: 11.5, height: 1.55, color: T.tx3)),
        ],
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
        Text('按「下载 → 解压 → 运行 → 更新 → 网络」五类整理，对着报错找；还没解决就去留言板说清楚卡在哪一步。',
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

const List<(String, String, String)> _featuresData = [
  ('📚', '游戏库', '首页每天更新，往下翻是往期合集；PC 与安卓分开标注，封面、体积、标签一眼看清。'),
  ('🔍', '搜索', '不用打全名，「特工17」「特工十七」「特工 17」都能搜到；搜不到就写进求助帖。'),
  ('🔥', '热门榜', '按站点下载点击量排序，不知道玩什么时先看这一页。'),
  ('📄', '详情页', '简介、解压码、多网盘与多平台下载链接都在这一页；链接失效会标灰。'),
  ('💬', '求助帖', '想要某一款、找不到资源，直接在留言板说；站长看到会补。'),
  ('⭐', '收藏与最近浏览', '收藏、最近看过的游戏都在「我的」里，换设备前先记下名字。'),
  ('🧭', '新手指南', '从找游戏到跑起来的 5 章教程，按阶段挂了 12 条常见报错。'),
  ('🧰', '游戏工具', '模拟器、汉化与改数据、解压、多线程下载、转区与运行库，按平台给下载按钮。'),
  ('🚀', '网盘不限速', '按网盘给的提速教程，按自家网速和账号权重选路线。'),
  ('🔄', '自动更新', '启动检查新版本，落后太多会强制更新；只换安装包，不动收藏。'),
  ('🌗', '深色 / 浅色', '「我的 → 外观」里切换，跟着系统或手动锁定都行。'),
  ('🔔', '公告', '站点维护、换域名、重要提醒都放在公告里，打开就能看到。'),
];

const List<(String, List<(String, String)>)> _faqData = [
  ('下载', [
    ('提示密码错误，但复制的就是解压码', '多数是 mp4 类型的资源：换手机下载，清晰度必须选原画。被转码过的文件，密码对也解不开，只能重下。'),
    ('提示文件损坏 / CRC 校验失败', '文件没下载完整，不是解压码问题。重下出错的那个分卷；没会员下载慢，看网盘不限速教程。'),
    ('下载下来是一张图片 / 打不开的视频', '后缀被故意改过，内容还是压缩包：把 jpg、mp4、psd 改成 .zip 或 .rar 再解。'),
    ('直接在百度网盘里解压，一直出错', '网盘内的在线解压必出错。先转存到自己网盘 → 下载到本机 → 用 WinRAR / RAR 解。'),
  ]),
  ('解压', [
    ('解到一半提示需要下一卷 / 缺少分卷', '带 part1 / 001 的是分卷，全部卷都要下载、放同一个文件夹，再解第一个。'),
    ('.lz4 / .enc 后缀，解压软件不认', '这两种是专用格式：用游戏工具里的 lz4 解压工具或 enc 解压工具。'),
    ('解压出来的文件名全是乱码', '不是文件坏了，是编码问题：在 WinRAR 解压窗口里把文件名编码选成日文（Shift-JIS）再解。'),
    ('解压到一半提示路径太长 / 失败', '压缩包放太深了。挪到短路径再解，比如 D:\\game\\，别放在桌面里套好几层文件夹。'),
  ]),
  ('运行', [
    ('打开游戏提示缺少 xxx.dll / 0xc000007b', '缺运行库：装 VC++ x64 和 x86，老游戏再补 DirectX；两个 VC++ 建议都装。'),
    ('游戏全是乱码 / 文字是方框 / 存档找不到', '日文游戏编码问题：用转区工具以日文模式启动，别去改系统区域设置。'),
    ('提示 RPGVXAce RTP is required', '缺 RPG 素材包：装游戏工具里 rpg 三件套那个 RTP，装完重开游戏。'),
    ('杀毒软件把游戏文件删了', '破解补丁常被误报：把游戏文件夹加入杀毒白名单再解压，否则文件会被悄悄删掉。'),
  ]),
  ('更新', [
    ('启动弹「需要更新后才能继续」', '版本低于强更线，点「立即更新」下载安装包覆盖安装即可；收藏和最近浏览不会丢。'),
    ('点更新后浏览器没反应 / 下载很慢', '主下载源走 GitHub，国内可能慢；APP 会自动探测备用源，全部失败会回退第一条，重试或换个网络。'),
  ]),
  ('网络与打不开', [
    ('页面打不开或加载很慢', '多半是网络：可以在站里下一个梯子，以后站点换入口也能进。'),
    ('系统浏览器 / UC 打不开本站', '用电脑的 Chrome、手机的 Via 或 X 浏览器；系统自带浏览器和 UC 会把本站拦掉。'),
    ('搜不到想要的游戏', '先换关键词（中文 / 英文 / 数字都试），还没有就写进求助帖，站长看到会补。'),
  ]),
];
