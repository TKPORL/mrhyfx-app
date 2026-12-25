# Tsinho 游戏库 · Android

Flutter 客户端。数据来自站点仓库自动生成的 `app-games.json`，
公告/版本/群链接来自本仓库的 `announcements.json` / `version.json` / `app-links.json`。

## 出包
推送到 main 后，GitHub Actions 会自动构建，产物在 Actions 页面的 Artifacts 里（`app-release.apk`）。
本地开发：`flutter pub get && flutter run`。

## 外观
支持 深色 / 浅色 / 跟随系统，入口在「我的 → 外观」。
颜色集中在 `lib/ui/theme.dart` 的 `T`，通过 `T.light` 切换；**新增控件请用 `T.xxx`，不要写死颜色**，否则浅色模式下会看不见。

## 应用图标
源图 `assets/app_icon.png`（1024×1024），由 CI 里的 `flutter_launcher_icons` 生成各密度 mipmap（`android/` 不入库，所以不能在本地生成后提交）。
换图标 = 替换源图后推送。

## 详情页画幅（定稿）
统一 **3:4**（`AspectRatio(3/4)` + `BoxFit.cover`）：所有游戏封面同一比例、填满裁切，图片从状态栏下方开始。
这是站长 2026-11-23 确认的方案，别再改成 contain/原比例（会破坏列表整齐度）。

## 公告正文里的链接按钮

正文任意位置写 `【按钮文字】(https://完整网址)`，APP 会在原位渲染成可点击的小按钮，网址不显示、也不在底部重复。解析与渲染在 `lib/ui/announcement_body.dart`（`buildAnnouncementBody`），首页铃铛与「我的 → 公告」共用。
带标记时用 `Text.rich`（`SelectableText` 不支持 `WidgetSpan` 会报错）；无标记仍用 `SelectableText` 保留长按复制。旧公告的 `buttons` 字段继续兼容。

## 留言板（2026-11-30）

求助帖页顶部入口进入 `lib/ui/comments_page.dart`，读写网站 `comments` 表里 `url=/qzt.html` 的评论，与网页求助帖评论区是同一份数据（网页发的 APP 能看到，反之亦然）。

- 配置来自网站 `site.json` 的 `comments`（url / anonKey / enabled），`lib/services/comments_api.dart` 缓存 1 小时。
- 发表走 `rpc/guard_comment`，沿用网页防刷（30 秒 1 条、5 分钟 3 条、10 分钟禁重复相同内容）；邮箱必填，站长回复走现有邮件通知。
- 昵称/邮箱首次填写后存 shared_preferences（`mrhx_comment_nick` / `mrhx_comment_mail`）。
- 首屏 30 条，置顶优先、其余最新在前；滚到底自动加载更多，下拉刷新；点某条可回复（pid）。
- **楼层规则与网页一致**：顶层按「置顶 + 最新活动」倒序，回复按时间正序缩进挂在父评论下；分页首屏若从回复开始，会用 `fetchByIds` 补拉父评论，避免楼层散掉。
- 点「回复」会自动聚焦输入框、输入框提示「回复 @谁」，被回复那条高亮 3 秒。
- **不要改成按游戏 id 取评论**：网页评论按帖子页存，APP 详情页是单款游戏，会串台；以后要做每款游戏评论，另建表。

## 数据线路（2026-11-30）

`lib/services/api.dart` 对 `TKPORL/mrhyfx` 的 JSON 按「raw.githubusercontent.com → tkporl.github.io」依次尝试：raw 更新快但国内常被墙，Pages 与网站同域可达。`app-games.json`、`app-details/*.json`、`site.json` 都走这一套；`mrhyfx-app` 仓库仍只走 raw（Pages 不服务该仓库）。

## 页面与弹窗（2026-11-30）

- 公告：`showAnnouncements` 改居中 `Dialog`（原底部弹层），首页铃铛与「我的 → 公告」共用同一实现。
- 站内页面：`lib/ui/web_page.dart` 用 `webview_flutter` 打开 `tkporl.github.io` 的页面（公告里的站内链接仍走这里），非本站链接仍走系统浏览器。
- 原生文章：`lib/ui/article_page.dart` 读网站生成的 `app-articles.json`（指南 / 工具 / 下载三篇），「我的」在最近浏览下面三个入口，不再跳网页。块类型 `p/h2/h3/ul/tip/faq/table/pills/tools`，文本支持 `**粗体**` 与 `[文字](网址)`。
- 工具/下载卡：`tools` 块每项带 `icon`、`desc`、`btns`（`main` 橙 / `alt` 绿 / `dead` 灰不可点），与网页一致的「立刻下载 / 安卓版 / iOS 版 / 链接已失效」；下载页同款。
- 详情下载：`Game.links` 有多条时，`_pickLink()` 弹「选择下载方式」面板；只有一条直接打开。
- 最近浏览：`lib/ui/history_page.dart` 独立页，替代 `me_page` 的底部弹窗。
- 详情介绍：数据到达时用 `AnimatedSize + AnimatedSwitcher` 淡入展开，不再瞬间出现。
- 新依赖：`webview_flutter: ^4.8.0`。

## 更新检查（2026-12-02）

- 启动后拉 `version.json`（本仓库根目录），字段：`{version, minVersionCode, forceUpdate, apk, updateUrls[], updateMsg, notes[], updated}`。
- 判定：`forceUpdate && minVersionCode > kAppVersionCode` → 不可关闭强更；否则 `version` 更高 → 可关闭提示。
- `kAppVersion` / `kAppVersionCode` 由 CI 从 `pubspec.yaml` 的 `version: x.y.z+N` 注入（`+N` 即整数版本号）。
- 下载：`apk` 与 `updateUrls` 合并去重，逐条 Range 探测（单条 3 秒、判 `text/html`），全挂回退第一条。
- 下载地址：百度网盘分享链接（每版由站长提供；换版要同步 `version.json`、`index.html`、站点 `assets/js/app-card.js`、`scripts/gen.js` 的公告按钮）。
- 发布：`pubspec.yaml` 的 `version` 里 `+N` 加 1 → push → Actions 出包并建 Release → 后台「APP 管理 → 版本更新」填版本号、强更线、APK 地址、备用源、提示文案、是否强制 → 保存。

## 发版纪律（2026-12-03 定）

- **改一次代码就 +1 版本号**（pubspec 的 `+N`），同一个版本号不重复发；发版之后不再往同版本里塞改动。
- **`version.json` 由 CI 自动同步**（2026-12-03 起）：commit message 以 `release:` 开头时，构建成功后自动把 `version` / `minVersionCode` 写成 pubspec 的版本；`notes` / `forceUpdate` / `updateMsg` 仍手写在 `version.json` 里。
- 防循环：CI 提交带 `[skip ci]`，`build.yml` 的 `paths-ignore` 忽略 `version.json`；push 失败会 `pull --rebase` 重试一次。
- 改动先攒着，等站长说「发版」再统一升版本、构建、写 `version.json`；避免「发一次、改一点、再发一次」。
- 每次发版只让用户装一次：写 `release: x.y.z` 提交（pubspec 的 `+N` 加 1）→ 构建 → CI 自动同步 `version.json`。

## 提交纪律（务必遵守）
后台是通过 GitHub API 直接写 `announcements.json` / `version.json` / `app-links.json` 的，**本地没有这些文件的副本**。
所以在本地提交时 **绝对不要用 `git add -A` / `git add .`**——它会把「远端有、本地没有」的三份配置当成删除提交，导致后台数据凭空消失（2026-11-24 踩过，`e895ad7` 删掉了 announcements.json）。
只 add 明确路径，例如 `git add lib/ui/detail_page.dart`。


## 版权声明

本项目（包括代码、页面设计、模板、脚本及原创文案等原创内容）的版权归作者 Tsinho 所有。

未经作者明确授权，任何个人或组织不得擅自复制、修改、转载、重新发布、镜像部署、转售或用于其他商业用途。

本项目可能包含第三方资源（如图片、游戏资料等），其版权归原作者或相应权利人所有，不属于本声明所主张的原创内容。如相关权利人认为内容侵犯其合法权益，请联系作者处理。

对于侵犯本项目原创内容版权的行为，作者保留依法追究相关责任及要求停止侵权、删除相关内容的权利。
