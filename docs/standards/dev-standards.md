# 开发标准 · 规范层（E1–E20）

> **应然**：写任何代码前先读本文件，一条都不能漏。环境/编码/路径/脚本那摊在全局
> `CLAUDE.md`；纪律（报技能/收尾验证）、版本与发布流程在 `AGENTS.md`。本文件只收
> 「写代码」这一层的硬规则。为什么、当时踩了什么坑，在 `docs/decisions/`（按主题）与
> `docs/changelog/`（按版本）——要查历史才去。
>
> 每条五段：**原则 → 落到哪 → 谁守门 → 例外与豁免 → 反模式**。强度口径见 `README.md` §2、§4；
> 矩阵里标 **自守** 的条目只有你在守——漂移高发点。

## 规则

### E1. 版本号 X.Y 用户定，AI 只改 Z（build 同步 +1）
- **原则**：版本号 `X.Y.Z+build`，`X.Y` 只有用户能改，AI 只能改 `Z`（`build` 同步 +1）；
  `app/pubspec.yaml` 的 `version` 与 `app/lib/core/app_info.dart` 的 `appVersion` 必须一致。
- **落到哪**：`app/pubspec.yaml:4`（唯一来源）+ `app/lib/core/app_info.dart:10`。
- **谁守门**：`app/test/app_info_test.dart`——**机器拦**：解析 `pubspec` 的 `version:` 抓两个数，
  `appVersion` 与 `appBuild` 分别对齐 `pubspec` 的版本与 `+build`（且 `build > 0`）。
- **例外与豁免**：`build` 单向流向 `app/android/app/build.gradle.kts` 的 `versionCode` / `versionName`；`X.Y` 的改动只发生在发版那一次，
  由用户拍板，AI 不许"顺手对齐"。
- **反模式**：擅自升 `X.Y`；或只改一处漏另一处（v0.6.6~0.6.9 漏改四轮，「我的」页版本号错、更新弹窗再也不弹）。

### E2. 改「今天归哪套」必须重排闹钟
- **原则**：排班结构一变（换其余时间 / 增删段 / 删方案 / 编辑保存 / 日历调班），立刻
  `AlarmService.replanAfterScheduleChange`（内部先 `advanceRecurringTodos` 再整链 `rescheduleAll`），
  不能只写库。
- **落到哪**：`features/alarm/alarm_service.dart` 的 `replanAfterScheduleChange`（先
  `advanceRecurringTodos(today: dateOnly(appNow()))` 再 `rescheduleAll(repo)`）。调用点：`calendar_screen.dart`、
  `overlay_schedules_section.dart`、`schedule_editor_screen.dart` 的 `_save`、
  `schedule_management_screen.dart` 的 `_replanAlarms`（删方案 / 换方案 / 换其余时间 / 增删段）、
  `home_shell.dart`、`supporter_screen.dart`。
- **谁守门**：**半机器**：`schedule_management_test` / `overlay_management_test` 等
  断言发往原生的 `reconcileNativeAlarms`（页面级）；盲区：新入口不在名单。
- **例外与豁免**：新建方案时 `_addSchedule` 自己不重排，靠随后的编辑器 `_save` 兜住——
  这条隐性依赖就是例外本身：**新入口必须在写完库后自己调一次**，别指望下游编辑器。
- **反模式**：只写库不重排（v0.12.1 真机：当天白班，19:30 响了「上夜班」的闹钟）。

### E3. saveSchedule 按 id 增量更新，不删光重建
- **原则**：保存排班必须**按 id 增量 upsert**，不删光再插——删光重建会换掉全部班次 id，
  按天改班（覆盖表）立刻指飞，且不报错。
- **落到哪**：`data/app_repository.dart` 的 `saveSchedule`：带 id 的班次 `update(shiftClassRows)..where(id.equals)`、
  没 id 的 `insert`、不在新列表里的删除并清悬空覆盖。
- **谁守门**：**自守**。
- **例外与豁免**：**周期/段表整组删了重建**（cycle / monthSegment）与**闹钟整组重写**（`shiftClassAlarms`）是允许的：
  这两类 id 不被任何外部表持有，重建不会指飞。允许的边界只有这两处，别把班次也归进"整组重建"。
- **反模式**：清空再批量插入（覆盖表、待办引用、小组件快照会一起指飞）。

### E4. 改 Drift 表后必须重生成
- **原则**：改了表定义或迁移，跑 `dart run build_runner build`；**别带 `--delete-conflicting-outputs`**
  （build_runner 2.15.1 起已移除该参数、静默忽略，带上会让人以为"删过冲突"了）。
- **落到哪**：`app/lib/data/`（生成物 `app_database.g.dart` 入库，跟源码一起提交）。
- **谁守门**：**机器拦**：`ci.yml` 的「生成代码是否最新」重跑 `dart run build_runner build` 并
  `git diff --quiet -- lib/data/app_database.g.dart`（注释禁旧参数，脚本侧 0 残留）；盲区：只比这一个文件。
- **例外与豁免**：`app/pubspec.yaml` 约束 `^2.17.2`，锁文件实解析 **2.17.2**；`docs/superpowers/plans|specs`
  里的 21 处旧命令（12 份）是**历史档案，不改**（改了就是伪造当时的记录）。
- **反模式**：只改 `.drift.dart` 不重生成（表定义与迁移对不上）。

### E5. 日期/时钟走 appNow() + kAnchor
- **原则**：一切"现在几点/今天几号"走 `core/clock.dart` 的 `appNow()`；用例里再叠
  `test/support/fixed_clock.dart` 的 `kAnchor`（`2026-10-15`），不直接 `DateTime.now()` / `TimeOfDay.now()`。
- **落到哪**：`core/clock.dart`（`appNow`）+ `test/support/fixed_clock.dart`（`kAnchor` / `useFixedNow`）。
- **谁守门**：`clock_guard_test`（扫 `lib` + `test` + `tool`；放行 `appNow = DateTime.now` 这条还原写法）
  + `time_of_day_guard_test`（只管 `lib`）——机器拦。盲区：字符串插值里的调用会被剥壳器一起清掉。
- **例外与豁免**：`alarm_ringing_screen.dart` 的 `TimeOfDay.now()` 是刻意豁免（响铃页时钟必须真实时间）。
- **反模式**：直接 `DateTime.now()`——用例随真实月份漂移（2026-11-05 一次红 10 条）。

### E6. 开工先报技能；收尾过 verification-before-completion
- **原则**：动第一行代码前说「这次用 X、Y，因为……」；说「好了/全绿」前必须有**本回合原始输出**作证据
  （测试尾行 `+N`、analyze 的 issues 计数、`curl` 回来的 JSON）。
- **落到哪**：每轮开工/收尾（`AGENTS.md` 技能纪律）；`scripts/verify-done.sh`（commit 前 analyze 必绿，
  `--full` 加全套测试）。
- **谁守门**：`scripts/verify-done.sh` 由 `.claude/settings.json` 的 PreToolUse 钩子经 `scripts/pretooluse-gate.sh` 触发——**半机器**：
  包装脚本读 stdin JSON 的 `tool_input.command`，只在真执行 `git commit`/`git tag` 时跑 `--full`（`"if"` 键被忽略，已删）；
  失败 `exit 2` 才真拦截；`git tag` 过闸后再跑 `scripts/consolidate-memory.sh`。「报技能」**自守**。
- **例外与豁免**：`gates-template/verify-done.sh` 是**参数化模板**（`ANALYZE_CMD`/`TEST_CMD`/`WORKDIR`/
  `CODE_DIRS`/`DOC_DIRS`），`scripts/verify-done.sh` 是**硬编码实装**（`toolchain/PUB_CACHE/TMP/遥测`）——
  两者分化是**有意设计**（`gates-template/README.md:4,22-24,36-37`），不是漂移，别去"对齐"它。
  **陷阱**：`gates-template/install.sh:18-19` 会无条件 `cp`，在别的项目里跑会覆盖实装版。
- **反模式**：「我记得跑过了」当证据；该用 TDD/系统化排障却没触发 skill（v0.12.8~0.12.10 三轮 skill 调用 0 次）。

### E7. 扫源码/扫文档的断言，先剥注释与代码块
- **原则**：所有 `contains` 式护栏，必须先在剥掉注释/字符串/围栏代码块的副本上扫，否则注释里提一句、
  或文档"举例说明"就喂绿。**剥壳本身要被自证**：剥过头会恒绿，所以护栏要带一条"接缝仍在"的断言
  和一条"扫到的文件数 > 下限"的兜底。
- **落到哪**：`test/support/source_scan.dart:38` 的 `blankNonCode()`（22 个测试在用）+
  `scripts/link_check.py`（已剥围栏代码块）。
- **谁守门**：模板即护栏——新写护栏照抄三条式（扫 → 剥 → 自证）；`clock_guard_test.dart:72/:78-79` 是范本
  （"剥壳过头会恒绿" + `scanned > 50` 兜底）。
- **例外与豁免**：扫生成物、扫二进制、扫 `docs/` 的表格不算在内（没有"举例"歧义）。
- **反模式**：扫含注释的原文（一次误报 6 条，全是被人写出来讲解 markdown 的写法）。

### E8. 改 UI 后跑视觉工装出图
- **原则**：动了 UI/视觉/布局，跑 `flutter test tool/visual/` 出图看，不只靠单测。
- **落到哪**：`app/tool/visual/`（`render_screens_test.dart` 是"屏单 × 变体"矩阵，`visual_harness.dart` 是工装本体）。
- **谁守门**：**自守**（`.github/workflows/visual.yml` 只有定时任务 + `workflow_dispatch`，
  `continue-on-error: true`，不进 PR 门禁）。
- **例外与豁免**：**条数不许写进文档**。矩阵是"92 条屏单 × 若干变体"，`testWidgets` 只有 6 个、展开后上千条；
  要数字就认尾行 `+N`。（历史教训：文档写"当前 1284 条"，一次加屏就过期。）
- **反模式**：只跑单测就说「改好了」（令牌守门看不出布局/观感问题）。

### E9. 发布分支纪律 + latest.json 只同步本次通道
- **原则**：测试版只在 `beta` 做/发，`main` 只在发正式版时 `--no-ff` 合并；发完只把「本次发布那个通道」
  写回 main 的 `latest.json`（+`updatedAt`），**别整份覆盖**。
- **落到哪**：`scripts/release.ps1`——第 8 步 `:415-459`（latest.json，add/commit/push 查 `$LASTEXITCODE`）、
  **第 8b 步 `:461`**、通道判定 `:478`、`Add-Member -Force` `:517`（另一通道原样保留，`:468` 记 v0.11.0 事故）。
- **谁守门**：脚本自做（签名硬拦：`:194`/`:214`/`:247`/`:253`/`:260` 全部 `throw`，`:259` 是
  `$expectedCertSha256` 常量闸，只有 `-SkipSignCheck` 放行；`:178` 已把签名段移出 `-SkipVerify` 之外）；
  发完 `curl main/latest.json` 核对 **自守**。
- **例外与豁免**：`2>&1` 只在 `git`/`gh` 的**结果判定**处禁用；`release.ps1` 里 `:495/:505/:507/:592` 的 `2>&1`
  是有意例外（`:493` 用 `Continue`）。步骤号 `[4/6]`(`:151`) 与 `[8/8]`(`:440`) 自相矛盾（待修文案，不影响流程）。
- **反模式**：整份覆盖 main 的清单（v0.11.0 的 stable 被 beta 旧值打回 0.10.0）。

### E10. 不跑 dart format；不并发跑 flutter test
- **原则**：不要 `dart format`（工具链 tall style，一跑重排整文件、几百行无关 diff）；
  同一台机器不许同时跑两份 `flutter test`（抢 `build/test_cache/`，不是报错而是某几条莫名红）。
- **落到哪**：全仓库（无 `.editorconfig`、`analysis_options.yaml` 无 `formatter` 段、CI 0 处 format 检查）。
- **谁守门**：**自守**。本地包装脚本（`tools/` 已 gitignore）只设 `PATH`/`PUB_CACHE`/`TMP`，**没有锁**。
- **例外与豁免**：手工对齐单行的缩进可以；`app/lib/features/calendar/schedule_management_screen.dart:376-378`
  与 `:525-527` 就是"两种缩进被有意保留"的证据（没跑过格式化）。
- **反模式**：收尾前 `dart format`「顺手格式化」；起测试前不清点 `dart.exe`/`flutter_tester` 进程
  （2026-11-06：全套 38s→10min、calendar_day_cell_test 挂两条，单跑全绿）。

### E11. 测试条数只增不减；EXPECTED_TESTS 同步
- **原则**：`flutter test`（即 `app/test/`）条数只增不减；改了条数同步 `.github/workflows/ci.yml` 的
  `EXPECTED_TESTS`（beta 填 beta 的值、main 填 main 的值）。
- **落到哪**：`.github/workflows/ci.yml` 的 `EXPECTED_TESTS`（两分支各自一个值、当前不同；改一边记得另一边）。
- **谁守门**：CI 守卫——统计法 `:196-211`：`set -o pipefail` → `flutter test --reporter expanded 2>&1 | tee` →
  取 `^[0-9]{2}:[0-9]{2} \+[0-9]+` 的最后一条 → 严格相等比较——**机器拦**。
- **例外与豁免**：删测试必须同时下调 `EXPECTED_TESTS` 并在提交信息里写为什么删（"只增不减"是默认，不是铁律）。
- **反模式**：按缩进 `grep -c '^  testWidgets('` 清点条数（缩进不一，数出 0 或漏一半）——看尾行 `+N`。

### E12. 用户可见文案一律走 L10n
- **原则**：用户能看到的每一句中文/英文都必须走 `core/l10n.dart`：单个短串用 `t('…')`（或 `L10n.xxx` getter），
  成对数据用 `L10nText('中文','English')`（双语数据表）。**禁止**：可达 UI 里的裸中文字面量、
  以及内联 `L10n.isEn ? '…' : '…'` 三元（加第三种语言时必失守）。
- **落到哪**：三条路**不许混**：①整句话 → `L10nText('中文','English')` 表（`domain/shift_templates.dart`、
  `features/profile/help_content.dart`）②要拼装/带参数的句子 → `core/l10n.dart` 的 `static String fn`
  （如 `shift_rotation.dart` 的 `defaultSchedule` 里 9 处 `L10n.t(`）③单个短串 → `t('…')`。
  语言只有 **zh/en 两种**（`L10nText`）；英文缺译文**有意不回退中文**（`L10nText.value`）。
- **谁守门**：`i18n_guard_test` 扫 `lib/`（剥壳后）——`Text(` 的第一个位置参数与实参列表里的具名参数位
  （`TextSpan(text:)` / `Tooltip(message:)` / `hintText:`）不许是裸中文字面量，**带自证用例**——**半机器**。
  盲区：拼接文案、插值里嵌字面量、`tool/` 与 `test/` 不扫。
- **例外与豁免**（**不算违规**）：①日志（`appendLog`/`logInfo`）；②量具（量行高/宽用的占位串，
  如 `calendar_screen.dart` 的 `_oneLineHeight`）；③双语数据表本身（`L10nText`）。
  合法的中文具名参数走 `// i18n-ignore: <理由>`（同一行或紧邻上一行，理由为空不算数，lib 内 3 处）。
- **反模式**：写「先这样，回头统一国际化」——回头就是永远（v0.14.1 前一直零护栏）。

### E13. await 之后还要碰 context/setState 才检 mounted；静默降级必须写明理由
- **原则（mounted）**：`await` 之后**还要用** `setState` / `context` / `ScaffoldMessenger`，先
  `if (!mounted) return;`（`State` 内）或 `if (!context.mounted) return;`（拿 `context` 时）；弹层的
  builder 闭包同样算（弹层可以在写库/选时间的窗口里被手势关掉）。**没有后续 context 依赖的 `await` 不必检**
  —— 全库 `mounted` 149 处 vs `await` 817 处，逐 await 加会全线误报。
- **原则（异常）**：插件/HTTP/原生回调这类**副作用调用允许静默降级**：抓住 → 返安全默认值 → 写原生日志，
  **不 rethrow、不弹窗**。但 `catch` 里必须写清"为什么静默"——实测 `lib` 内 catch 块 123 处、
  其中 **41 处是空块**、`rethrow` 仅 2 处（刻意上抛）；
  新代码要求带注释（复核脚本本地一次性，不入库）。
- **落到哪**：正例 `profile_screen.dart`、`schedule_management_screen.dart` 的 `_addSchedule`；
  反例 `custom_alarm_dialog.dart:236-237`（`await showGlassTimePicker` 后直接 `setState`）；
  静默降级范本 `features/alarm/alarm_service.dart`（原生侧在部分机型必抛，噪音日志会淹没真故障）。
- **谁守门**：**自守**（无护栏；`unawaited(` 全库仅 `core/haptics.dart` 一处，说明"有意不等待"本就少见）。
- **反模式**：`catch (_) {}` 一把梭而不写理由（读代码的人分不清"刻意降级"与"漏了"）；
  或反过来给 817 个 `await` 全加 `if (!mounted)`，把守则变成噪声。

### E14. 单文件 ≤800 行（非生成物），超了先拆
- **原则**：一个 `.dart` 文件超过 **800 行**就说明它至少有 3 件事；要么当次拆，要么在下面的台账里登记
  "为什么先不拆 + 拆法"。**台账只减不增**：新增超限文件必须在同一个提交里说明理由，否则评审驳回。
- **落到哪**：`app/lib`（生成物 `data/app_database.g.dart` 不受限，它跟表定义走；`design_tokens.dart` 的边光配方已拆到 `core/capsule_edge_tokens.dart`）。
- **谁守门**：**自守**（没有行数护栏；`wc -l` 一眼可见，评审时点名）。
- **例外与豁免（既存台账，13 件，只减不增）**：
  | 文件 | 行数（2026-12-21 实测） | 已知拆法 |
  |---|---|---|
  | `features/calendar/calendar_screen.dart` | 3877 | ①`_infoCard` 抽 `info_card_view.dart` ②`_syncBlockFlight/_onFlightTick/_stopFlight` 抽 `block_flight.dart` ③网格/日格抽 `calendar_grid.dart` |
  | `features/calendar/schedule_editor_screen.dart` | 2648 | 按卡拆：`_classesCard` / `_cycleCard`+`_monthlyBody` / `_crewCard`+`_followHolidayCard`，控制器留壳 |
  | `features/alarm/alarm_service.dart` | 2167 | 调度决策与原生通道分家 |
  | `data/app_repository.dart` | 2153 | 按聚合拆（schedule / todo / alarm / override） |
  | `core/l10n.dart` | 1924 | 纯静态表：按族拆文件（`l10n_perm.dart` / `l10n_widget.dart` / `l10n_help.dart`），零风险 |
  | `core/glass/liquid_lens.dart` | 1404 | 已按绘制/物理分层，暂不动 |
  | `features/schedule/schedule_screen.dart` | 1120 | 编辑器与列表分离 |
  | 余 6 件（暂不动） | `app_database` 1017 · `seasonal_ornament_frames` 911 · `alarm_screen` 857 · `stats_screen` 844 · `profile_screen` 832 · `shift_template_picker_screen` 816 | 按域 / 按卡拆 |

  **行数是实测快照，不是契约**（§5.2）。判据只有两条：「是否 >800」与「台账件数只减不增」。
  下次动工时先做 `l10n` 拆族（零风险）。
- **反模式**：往已经 3000 行的文件里再塞一个特性（`calendar_screen.dart` 已有两条 banner 在往里加）。

### E15. 注释写"为什么"；文件头写全路径；不拿 TODO 记账
- **原则**：注释一律**中文**，写"为什么这么做、踩过什么坑、这里的契约是什么"，不写"这行在做什么"。
  文件头第一行写**完整相对路径**（`// app/lib/core/clock.dart`），让 grep 与 patch 都对得上。
  **这条按目录分级**：`app/test`（211/247）与 `app/tool`（13/14）是硬要求；`app/lib` 只有 68/143 有，
  新写的 lib 文件要求带、存量不追。
  **不许裸写计数**：注释里的"全 app N 处"要么改成"见 `xxx_test` 的名单"，要么由测试断言（反例见 D17）。
  **不用 `TODO/FIXME` 记账**——本仓库欠账由散文注释 + `docs/decisions/` 承载（实测 lib/test 里
  `TODO|FIXME|HACK|XXX` 共 **0** 处，保持它）。
- **落到哪**：`core/clock.dart:1-19`（病历式文件头范本）、`test/time_of_day_guard_test.dart:6-17`、
  `calendar_screen.dart:51-60`（"量行高必须 merge 环境样式，否则矮 7dp，v0.11.12 栽过"）。
- **谁守门**：**自守**。
- **例外与豁免**：只给测试用的钩子放文件尾并注释说明（现存 `schedule_editor_screen.dart:2544/2549/2555`
  的 `cycleChipKey`/`monthRowDayKey`/`monthRowDeleteKey`、`l10n.dart:51/:54` 的 `debugDateFormatCache*`）；
  新增这类符号优先用 `@visibleForTesting`。
- **反模式**：写 `// TODO: 优化`（这个仓库不认，谁写的谁修）；英文段落式注释（没中文注释的基本只有路径头与 `// ignore:` 指令）。

### E16. 测试按"一文件一行为"分工，护栏用三条式模板
- **原则**：测某个 lib 文件的行为，文件名用 `stem_test.dart`（与 lib 同名）；测**跨文件契约**
  （护栏、视觉矩阵、可访问性）用行为命名（`*_guard_test` / `no_bare_text_button_test` / `text_fit_guard_test`）。
  新用例优先前者。护栏测试一律三条式：**扫 → 剥 → 自证**（见 E7）。
- **落到哪**：`app/test/`（241 个 `*_test.dart` 平铺；71 个与 lib 同 stem（29%）、**170 个按行为命名（71%）**
  —— 所以这是**分工**，不是强制：测单个文件的内部行为用 `stem_test`，测跨文件契约用行为名）+
  `test/support/` 六个 helper：
  `calendar_test_support.dart`（15 个测试用）、`source_scan.dart`（22 个）、`fixed_clock.dart`（44 个）、
  `plugin_channels.dart`（7 个，挂空 MethodChannel）、`cjk.dart`（3 个）、`migration_fixtures.dart`（15 个）。
- **谁守门**：**自守**。配套约定：护栏测试文件名含 `_guard`（现存 18 个，其中 16 个带"剥壳自证"断言，
  缺的是 `recurring_native_guard_test` 与 `widget_fixed_cards_guard_test`）。
- **例外与豁免**：既能当"一文件一行为"又能当契约的，归契约命名；`support/` 里只放**被 3 个以上测试**
  复用的东西（一次性 helper 留在用例文件内）。测试启动样板（`ProviderScope` + `SharedPreferences.setMockInitialValues`）
  目前 60 个用例文件各写一遍——新写的请先看有没有现成的 `_pumpApp`/`_pumpCalendar`，别再造第四份。
- **反模式**：`skip:` 挂红（实测 0 处，保持）；`// ignore: avoid_print` 越摊越多（现存 10 处全在
  会打印诊断的探针/护栏里，是例外不是许可）。

### E17. 仓库卫生：worktree 与派生产物不进仓库
- **原则**：临时工作树开在**仓库外**（`..\_wt-*`），用完 `git worktree remove`；`build/`、
  `visual-baseline-*`、抓图输出等派生产物不留在工作树里。单文件 > 300 KB 入库必须在
  `docs/decisions/evidence/` 里写清用途（照 `2026-11-06-date-audit` 的表格格式）。
- **落到哪**：`.gitignore` + `git worktree list`（开工清点时顺手看一眼）。
- **谁守门**：**自守**（`.gitignore` 不排除 `.claude/worktrees/`；本机只靠 `.git/info/exclude:7` 遮着，**该文件不入库** ——
  别人 clone 下来立刻就看见那 780 MB，而你能看见的 `git status` 永远是干净的）。
  **`git worktree prune` 不回收**：目录还在就不会被 prune（`--dry-run` 无输出即证明），只能用 `git worktree remove`。
- **例外与豁免**：**同时存在 ≤3 个** worktree，且不许建在仓库目录内（`..\_wt-*`）；只有在主 checkout 里能出发布包
  （worktree 里的构建会被 debug 证书签名，见 `AGENTS.md`）；证据目录允许留原始日志，但单文件 ≤300 KB、超了只搬关键行。
- **入库大件白名单（三类）**：①`docs/images/` ②`docs/release/*/images/`（发布 GIF/PNG）③`app/test/fonts/`
  （两个 otf，`ui-rules.md:38` 刻意入库）。现状：被跟踪的 >300 KB 文件 **47 个 / 44.4 MB**（`docs/images` 30、
  `docs/release` 14、`app/test/fonts` 2、生成物 `app/lib/data/app_database.g.dart` 1；最大 `v0120-archive.gif` 4.8 MB）；新增当次写理由。
- **同一脚本只许一份**：与项目无关的三件（`consolidate-memory.sh`、`pretooluse-gate.sh`、`pretooluse_gate.py`）
  `gates-template/` 与 `scripts/` 字节一致；`onboard.sh` / `verify-done.sh` 是模板 vs 实装（E6 例外）。
- **反模式**：当前实例——`.claude/worktrees/ecstatic-gates-be8970`（分支 `beta-0.11.16`，提交 `5b54852`）**780 MB**
  在仓库里躺了几周，里面还有 `app/build/` 与 `visual-baseline-*`。

### E18. 新代码先答「落点四问」
- **原则**：写文件之前先答四问：①只有这一页用 → 留在 `features/<域>/` 同目录（私有 `_xxx.dart`）
  ②第二页也要用 → 进 `core/widgets/` ③是纯逻辑、不带 Widget → 独立文件（`core/` 或 `domain/`）
  ④是页面 → `features/<域>/<name>_screen.dart`。**`domain/` 不许 import `features/`**。
- **落到哪**：`lib/features` 现 17 屏（`*_screen.dart`）+ 39 个其它件；`lib/core/widgets` 35 件；
  `AGENTS.md` 目录图只描述职责。
- **谁守门**：**自守**（没有目录归属断言；`domain/` 反向依赖由编译期循环兜住）。
- **例外与豁免**：`test/support/` 与 `tool/visual/` 是测试专用落点，不进 lib 判据。
- **反模式**：把一次性 widget 塞进 `core/widgets` —— 下一个 agent 会当它是公共件，改它时怕改坏。

### E19. 抽件不改行为；同一算式只许一处
- **原则**：「抄到第三处就抽」：同一段配方/算式出现第三次必须抽成具名函数再复用；**抽出时只搬不改**
  （数值一个不动），行为一改就另开一次改动并写明理由。
- **落到哪**：`core/layout.dart` 的 `AboveCapsuleLocation`（"抄到第三处就抽"的原始出处）；`alarm_service.dart` 的
  `planShiftAlarms` / `mergeShiftAlarmPlans` 等顶层纯函数（为能单测而抽）；`liquid_lens_controller.dart:11-14`（"数值一个没改"）；`day_summary.dart:3`、
  `glass_title_row.dart:8-9`。
- **谁守门**：**自守**（重复检测没有机器判据，`jscpd` 类工具未接入）。
- **例外与豁免**：为保"两档逐像素不变"而刻意保留的省电/液态两套分支（见 D4）不算重复。
- **反模式**：抽件时顺手"优化"了数值 → 视觉 diff 说不清是哪次改动造成的（D4 那第四套手抄配方就是这么来的，抄出去就再没回去）。

### E20. 共享件完成清单
- **原则**：新共享件（进 `core/widgets/` 或 `core/glass/` 的公共件）上线前逐项过清单：只用令牌、无字面量；
  明暗 / 圣诞 / 省电三档都过；进视觉工装屏单（D8）；有守卫测试；触控 ≥ 48dp（D15）；图标走 `AppIcons`（D18）；
  高度等尺寸走 `AppSizes` 令牌（D20）；有用途注释与文件头（E15）。
- **落到哪**：`core/widgets/` 与 `core/glass/` 共享件；清单本体见 `docs/decisions/ui-standards-reference.md` §5。
- **谁守门**：**自守**（人工评审清单）；现有 `visual_coverage_test`、`design_tokens_test` 只覆盖其中几条。
- **例外与豁免**：只给单页用的私有件不进清单（E18 落点四问第 ① 条）。
- **反模式**：新共享件把高度/颜色下放给调用点；只过默认档就上线。
