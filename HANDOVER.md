# HANDOVER · Tsinho 游戏库 APP

> 换 AI / 换会话先读这篇。这里记的是「为什么这么做」和「踩过的坑」，不是流水账。
> 配套：`README.md`（命令与目录）、`mkdocs` 无；站点仓库是另一个目录 `../mrhyfx`。

## 0. 站长偏好与沟通纪律（先看这节，比代码重要）

- 回复要短：先结论，≤5 行散文；别分节长报告、别铺垫。
- **提问 ≠ 授权改动**：他只是问就只回答，别顺手改；改界面/代码前先说清「改什么 / 为什么 / 影响 / 怎么验证 / 怎么回滚」，等他点头。
- 不擅自 commit / push / 新建目录 / 手打路径；删除走回收站，先列清单等确认。
- 「别弄些没有必要的」：不要空话、营销口号、emoji 堆砌、AI 味排版；页面要像人做的。
- 他说「发版」= 升 pubspec 的 `+N` + 写 `release:` 提交，CI 自动同步 `version.json`；**改一次就 +1 版本，同一版本号绝不重复发**（踩过，用户被迫重复安装）。
- 改动先攒着，等他说「发版」再统一发；不要「发一次、改一点、再发一次」。
- 他不熟 git，所有提交/推送由 AI 代做；路径含中文（`Tsinho文件夹`），不要手打路径、不要加空格。
- 站点仓库（`../mrhyfx`）的图片只保留线上，本地不保留；APP 仓库的 `assets/screens/` 是官网截图，例外。
- 文档必须跟着改：`../mrhyfx/AGENTS.md`、本文件、`../mrhyfx/【项目问题与改动台账·交接文档】20261014.md`；换对话靠这三份接上。
- 遇到「不懂 / 不确定」先问，不要按自己的理解硬改——他明确说过「你的想法跟我的可能不一样」。

## 1. 这是什么

Flutter 安卓 APP + 一个 GitHub Pages 官网下载页，数据来自黄油站 `mrhyfx`。

- 仓库：`github.com/TKPORL/mrhyfx-app`
- 官网：`https://tkporl.github.io/mrhyfx-app/`（仓库根目录 `index.html`，Pages 源 = main / root）
- 数据来源：`https://tkporl.github.io/mrhyfx/app-games.json` + `app-details/*.json`（站点 CI 生成）
- 公告/群链接/版本配置也在本仓库：`announcements.json`、`app-links.json`、`version.json`

## 2. 目录与关键文件

| 路径 | 作用 |
|---|---|
| `lib/ui/` | 页面：`home_shell`（壳 + 底部导航）、`library_page`、`hot_page`、`qzt_page`（求助帖）、`detail_page`、`me_page`、`comments_page`、`article_page`（指南/工具/下载三篇）、`info_page`（功能/常见问题）、`about_page`、`update_check` |
| `lib/services/` | `api`（数据拉取 + raw/Pages 双源）、`games_repo`、`store`（收藏/最近）、`app_stats`（埋点）、`app_meta`（版本号）、`theme_ctrl` |
| `assets/` | `avatar.webp`（logo/头像）、`screens/`（官网截图，**不打包进 APK**，pubspec 只声明了 avatar） |
| `index.html` | 官网下载页（独立 HTML，读同目录 `version.json` / `app-links.json`） |
| `.github/workflows/build.yml` | 构建 + 正式签名 + 挂 Release + 同步 version.json |
| `.github/workflows/gen-keystore.yml` | 一次性生成正式 keystore（手动触发） |
| `.github/patch_signing.py` | 把 `flutter create` 生成的模板从 debug 签名换成正式签名 |
| `.github/sync_version.js` | release 提交时同步 `version.json` |

## 3. 更新机制（重点）

**当前版本**：1.0.3（versionCode 4），2026-12-03 发布；下载走站长给的百度网盘分享链接（每版替换，见 `version.json.apk`）。

`version.json` 字段：

```json
{
  "version": "1.0.3",
  "minVersionCode": 4,
  "forceUpdate": true,
  "apk": "https://pan.baidu.com/s/1-zucttPhvO8-QmK_scDPgA?pwd=839m",
  "updateUrls": [],
  "updateMsg": "…",
  "notes": ["…"],
  "updated": "2026-12-03"
}
```

判定（`lib/ui/update_check.dart`）：

1. 启动后拉 `version.json`（`Api.json(Api.appRepo, …)`），失败静默。
2. `forceUpdate && minVersionCode > kAppVersionCode` → 不可关闭的强更弹窗。
3. 否则 `version` 字符串更高 → 可关闭的「发现新版本」提示。
4. 点下载：`apk` + `updateUrls` 合并去重，逐条 `Range: bytes=0-0` 探测（3 秒、判 `text/html`），全挂回退第一条，再 `launchUrl` 打开浏览器。

版本号来源：CI 从 `pubspec.yaml` 的 `version: x.y.z+N` 注入 `APP_VERSION` / `APP_VERSION_CODE`，APP 里是 `app_meta.dart` 的 `kAppVersion` / `kAppVersionCode`。

**固定下载地址** `releases/latest/download/app-release.apk` 永远指向最新 Release，不需要每次改配置。

## 4. 发版流程（2026-12-03 定，务必遵守）

1. 改完东西，**pubspec 的 `+N` 加 1**（如 `1.0.3+4` → `1.0.4+5`）。
2. commit message 以 **`release: x.y.z`** 开头，push 到 main。
3. Actions 构建 → 正式签名 → 打 tag 挂 Release → **CI 自动把 `version.json` 的 `version` / `minVersionCode` 改成 pubspec 的版本**（`sync_version.js`，带 `[skip ci]`）。
4. `notes` / `forceUpdate` / `updateMsg` 仍手写在 `version.json`，改这些**不用发版**。
5. 用户端：旧版启动会弹更新，点一次覆盖安装。

要点：

- **改一次代码就 +1 版本**；同一版本号绝不重复发（2026-12-03 踩过：同版本重建导致用户重复安装）。
- CI 只在 `release:` 提交里同步 `version.json`；`build.yml` 的 `paths-ignore` 忽略 `version.json`，防循环。
- 发版后看 Actions：`同步 version.json` 那步是否绿、`version.json` 是否真的变了。

## 5. 签名（正式 keystore）

- 一次性生成：Actions 里手动跑 `gen-keystore`，产物 `keystore-base64.txt` 下载后**长期保存**（站长手里）。
- GitHub Secrets 4 条：`KEYSTORE_BASE64` / `KEYSTORE_PASSWORD` / `KEY_ALIAS` / `KEY_PASSWORD`。
- 密码与 alias 由站长保存；**keystore 丢了就永远无法覆盖升级**。
- `build.yml` 每次构建：解码 keystore 到 `android/release.jks` → `patch_signing.py` 替换模板签名 → `apksigner verify` 打印指纹。
- 2026-12-03 之前用的是 debug 签名，换成正式签名后旧用户必须**卸载重装一次**；之后都是同一 key，可覆盖。

## 6. 构建踩过的坑

| 现象 | 原因 | 处理 |
|---|---|---|
| `429 Too Many Requests`（maven） | Maven Central 限流 | `build.yml` 已加阿里云镜像，仍失败就重跑 |
| `SigningConfig with name 'release' not found` | 判断条件被模板里的 `signingConfigs.getByName("debug")` 误命中，跳过插入 | 判断改成 `create("release")`（`patch_signing.py`） |
| `flutter_svg` 构建失败 | 加了依赖后 `flutter build` 编译错 | 已回退；示意图改文字说明，不再引 SVG 库 |
| 同版本号重建 | 发版后又改代码 | 按第 4 节，改一次 +1 版本 |
| 关于页显示远端版本 | `about_page` 读 `version.json` | **未修**，见待办 |

## 7. 官网下载页（index.html）

- 纯静态，浅色、居中大标题、跑马灯截图（`assets/screens/` 6 张真实截图）。
- 版本号读同目录 `version.json`，群链接读 `app-links.json`；下载按钮固定 `releases/latest`。
- 页面不要写内部说明（「和 APP 内同步」这种是给站长看的，不上页面）。
- 截图标签在图片**上方居中**，随跑马灯移动，不要压在图里。

## 8. 待办 / 已知问题

1. **`about_page` 版本显示**：现在读远端 `version.json`，会显示「最新版本」而不是「安装包版本」；应改成 `kAppVersion`（改代码 → 下次发版带上）。
2. 指南页顶部步骤卡跳转：01/02 能跳，03/04 和两张快捷卡点了没反应（站长已说「算了」，未修；要修建议 `scrollable_positioned_list`）。
3. `assets/screens/` 6 张图约 1.4MB，只用于官网页；pubspec 没声明，不会进 APK。
