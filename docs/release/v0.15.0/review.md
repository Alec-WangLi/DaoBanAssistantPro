# 正式版独立审查 · v0.15.0

## 0. 审查范围

- 版本：v0.15.0（上一个正式版 tag `v0.14.0` → 本次；`v0.14.1~v0.14.32` 为测试版，0.14.3 从未提交）
- 提交范围：`git log --oneline v0.14.0..HEAD` 共 **93 条**（31 个测试版的功能提交 + `chore(release)` 清单提交 + 文档提交，HEAD `df4c388`）
- 另含**工作区未提交的 v0.15.0 发布准备改动**：`git status --short` 共 56 项（36 项已修改、20 项未跟踪 / 目录），即版本号、更新日志、l10n 帮助文案、promo 工装、scripts、文档与配图
- 审查时间：2026-12-20（+08:00）
- 审查者：独立只读 subagent（Claude Code，未参与本版开发，只读代码 / 文档 / 提交记录；仅写入本文件）
- 审查对象：`HEAD df4c388` + 工作区未提交改动；`dist/倒班助手Pro-v0.15.0.apk`（mtime 2026-12-19 23:41:49，晚于最后源码改动 23:06:07）
- 过程说明：本报告对上述工作区快照生效。关键文件 SHA-256 前 12 位如下，若之后再改，对应结论需重核：

```
c2d86130f0be  app/pubspec.yaml
72775e7c84ac  app/lib/core/app_info.dart
52ecfa74d83b  app/lib/features/profile/app_dialogs.dart
919af1a0f0bf  app/lib/core/l10n.dart
662b8d211359  README.md
470b60e99afa  PRODUCT_SPEC.md
b67c4e45dcd5  site/index.html
1ce14c67a490  docs/changelog/v0.15.md
4afcdfed98a2  app/tool/promo/render_promo_test.dart
```

- APK：包名 `com.daoban.shiftassistantpro`，`versionName=0.15.0`、`versionCode=248`、minSdk 26；SHA-256 `D28D0BB2B48D99FE5AAAB8379E8495D55D6DD760BD00D6A558E9C3B87491F2D1`（与 `tools/gh/release-notes-v0.15.0.md:34` 一致）；大小 25,140,027 字节（23.98 MiB）。

## 1. 必查项（逐条给结论 + 证据）

| # | 检查项 | 命令 / 依据 | 结论 |
|---|---|---|---|
| 1 | 版本号两处一致 | `app/pubspec.yaml:4` → `version: 0.15.0+248`；`app/lib/core/app_info.dart` → `appVersion = '0.15.0'`、`appBuild = 248`；全量 `flutter test` 内 `app_info_test` 通过 | ✅ 一致 |
| 2 | 用例基线 | 本机 `bash tools/flutter-test.sh` 尾行 `01:26 +1717: All tests passed!`；`.github/workflows/ci.yml:72` → `EXPECTED_TESTS: '1717'`（本版未增删用例，与 v0.14.32 同数） | ✅ 一致 |
| 3 | analyze 干净 | 本机 `cd app && flutter analyze` → `No issues found! (ran in 8.9s)`（涵盖 `app/tool/promo`） | ✅ 0 issue |
| 4 | Kotlin / 清单改动 | `git diff --stat v0.14.0..HEAD -- app/android/app/src/main/kotlin` = 4 文件 +196/−46（`AlarmRingService.kt` / `AlarmSound.kt` 渐响与 WakeLock 重入 / `MainActivity.kt` / `WidgetRenderer.kt` 相邻月淡出）；`AndroidManifest.xml`（`singleTask` 去 `taskAffinity`，v0.14.10）；`build.gradle.kts`（`compileSdk = 37`）；`values`/`values-en` strings 各 +5~6 条；**工作区未提交改动不涉及 `app/android`**。`android-lint.yml` 每次 push `beta`/`main` 自动跑 `:app:lintDebug`，但本轮**未在本地跑 lintDebug**，也未能联网核对最近一次 CI 结论（GitHub 匿名 API 限流），见记录 3 | ⚠️ 有改动，本轮未本地复核 |
| 5 | 迁移 / 表结构 | `app/lib/data/app_database.dart:484` → `schemaVersionNumber = 23`（v0.14.0 tag 上是 18）；`onUpgrade` 含 `from < 19 / < 20 / < 21 / < 23`（`shift_day_notes` 之前各段不动）；`app/test/migration_v18_to_v19_test.dart` … `migration_v22_to_v23_test.dart` 均在 1717 内通过 | ✅ 覆盖 |
| 6 | 用户可见文案走 L10n（E12） | 工作区 `l10n.dart` 改动全部是 `t(zh, en)` 成对（`statsSourceManual`「临时班次」、帮助页渐响 / 外观设置入口 / 圣诞外观入口 / 更新通道口径）；更新日志是既有中英双常量；`changelog_window_test` 机械校验（10 条、首条 = `appVersion`、严格递减、中英版本号列表一致、无 markdown）通过 | ✅ 合规 |
| 7 | 日期 / 时钟走 `appNow()`（E5） | 本版未提交的 `app/lib` 改动只有 `l10n.dart` / `app_dialogs.dart` / `app_info.dart`，不含新的时钟调用；v0.14.1~0.14.32 引入的日期 / 时钟用例在 1717 内全部通过 | ✅ 合规 |
| 8 | 未提交的临时改动 | `git status --short` **不干净（56 项）** —— 这是 v0.15.0 发布准备在等待「真机点测 + 用户同意」的预期状态，**不是忘了提交**（用户明确要求同意后才 commit / merge / tag）。其中 5 个 `generated_*` 文件 `git diff --ignore-space-at-eol` 为空（只有 LF/CRLF 差异） | ⚠️ 预期未提交（见记录 1、2） |
| 9 | 文档同步 | `site/index.html:202` 更新日志 prepend v0.15.0 正式版；`PRODUCT_SPEC.md:1/3/21` 抬头 v0.15.0、`schemaVersion 23`（:148）；`docs/changelog/v0.15.md` 新增、`releases.md` 15 条、`version-history.md` 末尾补 0.15.0；中英更新日志窗口 10 条（v0.15.0 + 0.14.24~0.14.32，v0.14.23 滚出）；`site_copy_test` 通过；`README.md` 文案 / 新配图（均存在）/ 动图 WebP 存在。**例外：README 两处内嵌视频 URL 404（发现 1）；README 下载行合并到 main 的坑（发现 3）** | ⚠️ 除发现 1 外同步 |
| 10 | 发版资产 | `aapt2 dump badging`：`versionCode='248' versionName='0.15.0'`、minSdk 26；`apksigner verify --print-certs`：证书 SHA-256 `265d09b28fd06b1985b7a091adebd7ae978ee5763e7708b5afac71efcedce893`（与 v0.14.0 审查一致）；`sha256sum` 与 release notes 一致；`tools/gh/release-notes-v0.15.0.md` 存在且非占位稿；`docs/release/v0.15.0/`（coolapk-body / xhs-note）与 `docs/v0.15.0-update-post.md`、`docs/coolapk-post.md` 已升 v0.15.0；`dist/coolapk/v0150-post/` 素材齐；`latest.json`（beta）stable 0.13.0 / prerelease 0.14.32 属 beta 正常状态（main 上是 stable 0.14.0 / prerelease 0.14.29）。**release notes 有一句数据库事实错误（发现 2）** | ⚠️ 资产正确，发布说明需改一句 |

本次实际跑过的检查命令（节选）：

```bash
git log --oneline v0.14.0..HEAD | wc -l        # 93
git status --short | wc -l                     # 56（36 M + 20 ??）
bash tools/flutter-test.sh                     # → 01:26 +1717: All tests passed!
cd app && flutter analyze                      # → No issues found! (ran in 8.9s)
aapt2 dump badging "dist/倒班助手Pro-v0.15.0.apk"         # → 0.15.0 / 248
apksigner.bat verify --print-certs "dist/倒班助手Pro-v0.15.0.apk"  # → 265d09b2…ce893
sha256sum "dist/倒班助手Pro-v0.15.0.apk"       # → d28d0bb2…1f2d1
curl.exe -s -L -m 20 -o /dev/null -w "%{http_code}" <README 两条 user-attachments URL>  # → 404 / 404
curl.exe -s -o /dev/null -w "%{http_code}" https://github.com/Alec-WangLi/DaoBanAssistantPro  # → 200（同机网络正常）
curl.exe -s -o /dev/null -w "%{http_code}" <一个有效 user-attachments 对照 URL>  # → 302（有效资产是 302）
python -c "ast.parse(...)"                     # 7 个 scripts/*.py 语法通过；PIL 打开 5 张 v0150-*.png + shot-christmas/v0150-xmas.webp 尺寸正常
```

## 2. 风险面（本版改了什么，可能漏什么）

- **改动模块**：v0.15.0 是 0.14.1~0.14.32 三十一个测试版的收口，随版交付的代码包括：附加排班 / 临时班次 / 组合模板（schema 18 → 23 五段迁移，新表 `ScheduleOverlayRows` / `ShiftOverlayAlarmOverrides` / `ShiftManualShiftRows` + 若干新列）；班次闹钟锚点 / 自定义闹钟标题与按班次重复 / 渐响（Kotlin `AlarmSound.kt` / `AlarmRingService.kt` 原生链路）；「我的」页收短 + 「外观设置」子页；圣诞外观（自绘挂件 / 落雪 Ticker / 264dp 夜景贺卡 / 2.6 秒过场，碰 `core/widgets`、`core/theme`、多页宿主）；横屏双栏、360×780 六行、特大字号；桌面月历小组件相邻月淡出（Kotlin `WidgetRenderer.kt`）；节假日 2027 + 两个开源上游；`singleTask`；`compileSdk 37`。工作区未提交改动只有版本号 / 更新日志 / l10n 帮助文案 / promo 工装 / scripts / 文档与配图。
- **这类改动的历史踩坑**：`docs/decisions/data.md`（迁移只加不删、按 `from` 判表是否存在）、`alarm.md`（锚点三档落点、改排班后必须重排）、`ui-rules.md`（圣诞挂件宿主白名单、`viewInsets`、状态栏）、`widget.md`（RemoteViews 只 inflate 一次）、`glass.md`（shader uniform、透镜）、`release.md`（8b 步只改本次通道；README 下载行与 `latest.json` 同时改；正式版门面）。
- **本次最可能漏测的路径**：
  1. **真机 UI 点测尚未完成**（25102RKBEC 已 `adb install -r` 覆盖安装 0.14.32→0.15.0，但锁屏 PIN 未解锁）—— 0.14.x 的界面 / 闹钟 / 圣诞外观 / 附加排班在 0.15.0 包上的整体回归靠这一步；
  2. 真机从 **v0.14.0（schema 18）一步升到 v0.15.0（schema 23）**的跨级迁移路径：有逐级用例 `migration_v18_to_v19 … v22_to_v23`，但未见一条「v18 库直接开 23」的用例或真机实测；
  3. Kotlin 侧渐响（20 秒 ramp + `Playback.stop`）、WakeLock 重入、通知 `BigTextStyle` 在各 OEM ROM（尤其小米后台弹出 / 锁屏显示）上的实际表现，只能真机看；
  4. Android Lint（NewApi）本轮未本地复核（CI 自动跑）；
  5. promo 工装（`app/tool/promo` 3 个文件）与 3 个新 Python 脚本本轮未重跑，只做了静态检查与生成物核对。

## 3. 发现

| 级别 | 位置 | 问题 | 处置 |
|---|---|---|---|
| 阻断 | `README.md:31`、`README.md:35` | 两处 `<video src="https://github.com/user-attachments/assets/8d8258f8-…">` 与 `…/4b2a3e1e-…">` 均返回 **HTTP 404**（`curl GET` 返回纯文本 `Not Found`）。对照：同机 `https://github.com/Alec-WangLi/DaoBanAssistantPro` 返回 200；一个真实有效的 user-attachments 资产返回 302。即 README 首页（GitHub 默认分支渲染）会挂两个打不开的视频框；`docs/changelog/v0.15.md` 却把「内嵌 MP4（user-attachments）」记为交付物 | 发布前把两段本地视频 `dist/video/daoban-shiftassistantpro-v0.15.0-update-1080x1920.mp4`（2.09 MB）与 `…-v0.15.0-demo-1080x1920.mp4`（4.53 MB）上传到可公开访问的地址并替换两条 URL，或直接删掉两段 `<video>`。修完只需复查这两行，不必全量重审 |
| 建议 | `tools/gh/release-notes-v0.15.0.md:36` | 写着「这一版没有数据库表结构变更，直接从旧版本覆盖安装即可，原有数据保留」—— 对**上一个正式版 v0.14.0** 而言不成立：`git show v0.14.0:app/lib/data/app_database.dart` 是 `schemaVersionNumber = 18`，本版是 23，覆盖安装会走 18→23 五段迁移（新建 `ScheduleOverlayRows` / `ShiftOverlayAlarmOverrides` / `ShiftManualShiftRows` 与若干列，纯新增，旧数据保留；逐级迁移用例已过）。「原有数据保留」是对的，但「没有表结构变更」是事实错误，且该文件会原文成为 GitHub Release 说明 | 发布前改成「从 v0.14.0 覆盖安装会自动迁移数据库（schema 18 → 23，只新增表与列），原有数据保留」。该文件在 gitignore 的 `tools/` 下，不入库，需手工改 |
| 建议 | `README.md:193`（合并到 main 的发布步骤） | 当前 beta 下载行是「最新 **正式版 v0.14.0**、**测试版 v0.15.0**」（beta 上 `site_copy_test` 要求测试版号 == `appVersion`，不能提前改）。正式版流程下 `release.ps1` 在 main 上跑，8b 步被 `if ($branchNow -ne 'main')` 跳过（`scripts/release.ps1:456`），而 main 的 `latest.json` prerelease 仍是 0.14.32。合并后 main 上 `site_copy_test` 要求 stable == 0.15.0 且 pre == latest.json prerelease(0.14.32)，两项都不满足 → **main CI 红**，且首页会显示一个从未发过的「测试版 v0.15.0」。与 v0.14.0 发版时抓到的是同一类坑（`docs/changelog/v0.14.md` ⑪） | 合并到 main 时（或在 main 的发布提交里）把下载行改成「最新 **正式版 v0.15.0**、**测试版 v0.14.32**」，再打 tag / 跑 `release.ps1`；beta 上保持「测试版 v0.15.0」不动 |
| 记录 | 真机 25102RKBEC | 已 `adb install -r` 覆盖安装 0.14.32→0.15.0，UI 点测因锁屏 PIN 未解锁尚未完成；且用户明确要求「手机测试好、我同意后再发正式版」——目前尚未 commit / merge / tag。按事实记录，**不是缺陷**，而是发版前置条件 | 真机点测 + 用户放行后再做发布提交；本报告的「可以发」判断以这两项为前提 |
| 记录 | `app/linux/flutter/generated_plugin_registrant.cc` 等 5 个 `generated_*` 文件 | `git status` 显示 M，但 `git diff --ignore-space-at-eol` 为空（只有 LF/CRLF 差异），属长期脏文件（见 memory） | 发版提交不要把行尾噪音当功能改动；按既有习惯处理即可 |
| 记录 | Android Lint | v0.14.4 / v0.14.10 / v0.14.23 / v0.14.28 改过 Kotlin / 清单 / Gradle；本轮未本地跑 `gradlew :app:lintDebug`，也未能联网核对 `android-lint.yml` 最近结果（GitHub API 匿名限流） | 建议合并前确认 beta 最新 push 的 android-lint 为绿，或本地补跑一次 |
| 记录 | promo 工装 / scripts | `app/tool/promo/*` 3 个文件与 7 个 `scripts/*.py` 本轮未重跑：已确认 `flutter analyze` 覆盖到 `tool/` 为 0 issue、7 个 py 脚本 `ast.parse` 通过、新配图能打开且尺寸符合预期（`v0150-*.png` 1400 宽、`v0150-*.webp` 480 宽、`shot-*.png` 564×1067） | 下次重出 promo 图 / 视频时即为实测；不影响本次发版 |
| 记录 | 更新日志归纳 | 正式版条目 9 条归纳 31 个测试版，日常小项（如 0.14.15 标题框长高、0.14.12 白压白对比度、0.14.4 导出日期）未逐条写入；`docs/changelog/v0.14.md` 保留逐条细节 | 可接受，无需改 |
| 记录 | 「您」称呼口径 | 新写的 `tools/gh/release-notes-v0.15.0.md:12` 与 `docs/release/v0.15.0/xhs-note-v0150.txt:12` 有「更懂你的班」用了「你」；与既有 README / 官网通篇用「你」的文案口径一致，且不是 issue / PR / 酷安回帖 | 不要求本版改；若统一口径是长期规则再单列处理 |
| 记录 | 正式版仓库门面 | GitHub 仓库描述 / topics、发完后 curl 线上 main 的 `latest.json` 与 README 下载行（`AGENTS.md` 要求）本轮未核（API 限流 / 尚未发） | 按既有发版清单在发布后执行 |

## 4. 结论

- [ ] 可以发正式版
- [x] 有阻断项，修完重审（阻断 1 条：`README.md:31/35` 两条内嵌视频 URL 404；修完只需复查那两行，不必全量重审；两条建议也建议同批处理）
- [ ] 有未修项，用户已拍板带进本版（记录原话）：

补充：按用户明确要求，**即使在代码与资产层面修完阻断项，也必须等「真机 UI 点测完成」且「用户本人同意」之后**，才能执行 commit / merge / tag / 发布——这两项前置条件目前均未完成（真机已覆盖安装 0.15.0，锁屏 PIN 未解锁）。

签名：独立只读审查 subagent（Claude Code）· 2026-12-20

---

## 5. 处置记录（2026-12-20，开发方）

- **阻断（README 两处 `<video>` 404）**：已移除。`user-attachments` 经 API 上传的资产只对上传者鉴权可见（带 token 302、匿名 404），不能用于公开 README；README「🎞 动起来看」保留 6 段 24 位色动图 WebP 内嵌播放，并注明同场景另有竖屏 MP4（随更新贴与发布素材提供）。`docs/changelog/v0.15.md` / `AGENTS.md` 里的「内嵌 MP4（user-attachments）」表述同步改正。复查：`grep -n user-attachments README.md` 无结果。
- **建议 1（release notes schema 描述）**：已改为「数据库会从 v0.14.0 自动升级（schema 18 → 23，只新增表与列），原有排班、待办与设置保留」。
- **建议 2（合并 main 时 README 下载行）**：保留到合并 main 的发布步骤处理：beta 上保持「正式版 v0.14.0、测试版 v0.15.0」；合并 main 后、打 tag 前改为「正式版 v0.15.0、测试版 v0.14.32」。
- **真机点测（解锁后补做）**：25102RKBEC 上已覆盖安装 0.15.0，启动后旧数据与圣诞外观保留；逐页点过「我的」→「外观设置」（含圣诞外观入口）、「排班管理」、「关于」页（v0.15.0、酷安 / 小红书反馈入口）、「版本更新」弹窗（v0.15.0 归纳条目正常）。在「支持者专属」临时打开「附加排班」后，「排班管理」出现 3 个既有附加排班（六班三倒 / 按月排班 / 白夜休休·四班两倒），日历顶部出现排班筛选 chip，格子与信息卡逐条显示多班次与锚点闹钟（「前一天 23:00」等）；验证后已把开关恢复为原来的关闭状态。实况图验证：`scripts/make_live_photos.py --raw` 生成的 `MVIMG_20261219_overlay_MP.jpg` 推到相册后，小米相册显示「动态照片」徽标与播放键，MediaStore 已收录（840×1800）；测完已删除推送的测试文件（含上一轮遗留的 9 个测试文件），原文件与用户数据未动。
