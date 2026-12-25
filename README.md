# Tsinho 游戏库（Android）

Tsinho 黄油站的安卓客户端：每天更新的黄油游戏库，详情页给多个网盘与平台链接，配新手指南、游戏工具和自动更新。

- 官网页（下载最新版）：https://tkporl.github.io/mrhyfx-app/
- 主站：https://tkporl.github.io/mrhyfx/ · 备用站：https://tkporl.github.io/hyfxdyx/
- 最新版本：v1.0.12（versionCode 13）
- 安装包：约 25 MB，安卓 7.0+；下载地址见 `version.json` 的 `apk`（百度网盘分享文件夹，每个版本都放同一个链接）

## 功能

- **游戏库**：全部游戏封面网格，可按平台（PC / PC+安卓）、类型（SLG、RPG、ADV、ACT、汉化、动态、沙盒、NTR、其他）、关键词筛选，默认平台可在「我的」设置
- **热门**：按热度排序的游戏榜
- **求助帖**：与网页求助贴 `qzt.html` 同一份评论数据，可发帖、回复、看补档进度
- **详情页**：封面、介绍、标签、大小、平台；多条下载链接先弹窗选择（百度网盘 / UC 网盘等）
- **收藏 / 最近浏览**：本地保存，换标题、换封面、被删也保留（快照兜底）；支持导出 / 导入备份（JSON）
- **站内文章**：新手指南、游戏 / 解压工具、网盘不限速教程（原生渲染，不跳网页；多链接工具先选版本）
- **外观**：深色 / 浅色 / 跟随系统；屏幕亮度调节（只影响 APP 画面）
- **公告**：首页铃铛 + 「我的 → 公告」，正文支持 `【按钮文字】(网址)` 渲染成按钮
- **自动更新**：启动拉 `version.json`，强制更新 / 可选更新；下载走网盘链接

## 更新与发版（给维护者）

- 版本号：`pubspec.yaml` 的 `version: x.y.z+N`（`+N` 即整数 versionCode）；**改代码就 +1 版本号**，同一版本号不重复发
- 测试包：`feat:` / `fix:` 提交 → push → GitHub Actions 出 APK（Artifacts 里 `tsinho-gamebox-apk`）
- 正式发版：commit 以 `release: x.y.z` 开头 → CI 构建 → 自动同步 `version.json` 的 `version` / `minVersionCode`；`notes` / `forceUpdate` / `updateMsg` 手写在 `version.json`
- `version.json` 的 `apk` 固定不动（同一百度网盘文件夹），只改版本号与文案
- 官网页 `index.html` 读同目录 `version.json` 与 `app-links.json`，下载按钮自动取 `apk`
- 群链接、公告在 `app-links.json` / `announcements.json`（后台通过 GitHub API 直接写这些文件，本地可能没有副本 → **不要 `git add -A` / `git add .`**，只 add 明确路径）
- 数据来源：`TKPORL/mrhyfx` 的 `app-games.json`、`app-details/*.json`，线路 raw.githubusercontent.com → tkporl.github.io 依次尝试
- 代码结构：`lib/ui/`（页面：`home_shell` 壳 + 底部四栏 游戏库 / 热门 / 求助帖 / 我的；`library_page`、`hot_page`、`qzt_page`、`detail_page`、`comments_page`、`article_page`、`me_page` 等）、`lib/services/`（`api`、`games_repo`、`store`、`img_cache`、`comments_api`、`update_check` 等）、`lib/models/game.dart`
- 主题色集中在 `lib/ui/theme.dart` 的 `T`，新增控件用 `T.xxx` 不要写死颜色
- 签名为正式 keystore（Secrets：`KEYSTORE_BASE64` / `KEYSTORE_PASSWORD` / `KEY_ALIAS` / `KEY_PASSWORD`）；`android/` 目录由 CI 现场生成，不入库

## 版权声明

本项目（包括代码、页面设计、模板、脚本及原创文案等原创内容）的版权归作者 Tsinho 所有。

未经作者明确授权，任何个人或组织不得擅自复制、修改、转载、重新发布、镜像部署、转售或用于其他商业用途。

本项目可能包含第三方资源（如图片、游戏资料等），其版权归原作者或相应权利人所有，不属于本声明所主张的原创内容。如相关权利人认为内容侵犯其合法权益，请联系作者处理。

对于侵犯本项目原创内容版权的行为，作者保留依法追究相关责任及要求停止侵权、删除相关内容的权利。
