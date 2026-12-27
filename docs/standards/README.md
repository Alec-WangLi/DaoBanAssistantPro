# 规范层 · 入口

> 本目录是**应然层**：现在必须怎么做。**事实**在代码里，**为什么**在 `docs/decisions/` 与
> `docs/changelog/`（要查历史才去，别当必读）。
>
> 四份文件，只有这四份：
> - `README.md`（本文件）——怎么用这套东西、谁守门、怎么改它。
> - `design-principles.md`——动 UI / 视觉 / 玻璃 / 触觉 / 动效读它，编号 **D1–D17**（D4–D12、D14、D16 原文已搬 `docs/decisions/`，原位留指针）。
> - `ui-standards.md`——图标 / 颜色与状态 / 间距圆角尺寸 / 动效阴影描边 / 令牌登记，编号 **D18–D22**；大表在 `docs/decisions/ui-tokens-registry.md`、`docs/decisions/ui-standards-reference.md`。
> - `dev-standards.md`——写任何代码、跑任何门禁读它，编号 **E1–E20**。

## 1. 三层分工与裁决顺序

| 层 | 在哪 | 回答什么 | 什么时候读 |
|---|---|---|---|
| 事实 | `app/lib`、`app/test`、`app/tool` | 现在是什么 | 开工一条命令拿现场，**不通读** |
| 规范 | 本目录 | 必须怎么做 | 写代码 / 动 UI 之前 |
| 决策 | `docs/decisions/`（按主题）、`docs/changelog/`（按版本） | 为什么这样、当时踩了什么坑、什么路已被否掉 | 只在要判重、要推翻结论时挑一个文件读 |

**冲突裁决顺序**（自上而下，先命中先算）：

1. **决策层里"已否决"的结论 > 规范层**。规范写"该这样"、决策层记着"这样试过，实测否掉了" ——
   按决策层办（带证据的那条），并回来改规范。
2. **规范层内部冲突 → 更具体的赢**。专用条目（D5 液态档）压通用条目（D1 令牌）；页面级例外压全局口径。
3. **代码与规范冲突 → 不许默认"以代码为准"**。先判是代码漂移还是规范过期：有测试/实测证据
   证明现有做法更对的，改规范并留一条证据；否则改代码。两边都不许"就这样吧"。

## 2. 每条规则的写法（五段，缺一段就是没写完）

**原则 → 落到哪 → 谁守门 → 例外与豁免 → 反模式**

- **谁守门**只许三种强度，且必须点名具体文件与它断言了什么：
  - **机器拦**：`test/<名>_test.dart` / `scripts/<名>.py`，不通过就红。要写清**它断言了什么**，
    而不是只写"有测试"。
  - **半机器**：有护栏但只覆盖一部分。**必须写清盲区**（哪一类改动它拦不住）——这是本规范层
    最容易被写成谎话的地方，写成"机器拦"而实际只守一半，等于教 agent 闭眼过。
  - **自守**：机器不拦，只有人守。全目录的自守条目集中在 §4，**那是漂移高发区**。
- **例外与豁免**单独成段，不再塞进"反模式"。豁免一律**具名可查**：豁免注释必须带理由
  （`// design-tokens-ignore: <理由>`）、白名单必须每条写为什么（见 D16）。
- **反模式**写"错在哪、历史上怎么栽的"，一句话一个，不要写成散文。

## 3. 编号与引用

- 设计 `D1…D22`，工程 `E1…E20`。全局唯一、**不复用、不重排**；废弃条目标 `~~D8~~（并入 D9）`，编号留着。
- 提交信息、代码注释、评审意见统一写 `D5` / `E11`。例：
  `// 液态档判据只许在名单内（D5）`。
- 新增条目前提：**至少有一条可复现的核查动作**（护栏测试，或一条能贴进报告的命令 + 期望输出）。
  连核查动作都写不出来的，是口号，不进规范层。

## 4. 守门矩阵（谁是机器、谁是人）

| 编号 | 规则一句话 | 护栏 | 强度 |
|---|---|---|---|
| D1 | 令牌唯一来源，界面层不写字面量；间距 7 节奏档 + 光学 4 档令牌 | `test/design_tokens_test.dart` | 半机器（4 目录；节奏档 + 扩扫已落地；`Duration(seconds:)` 见 D21；三元 fontWeight、letterSpacing 不扫） |
| D2 | 层级只靠字号/字重/明度；图标兜底色 = onSurface；alpha 全进令牌 | `design_tokens_test`（禁 alpha 字面量）+ 角色令牌 + `theme_icon_ink_test`（两档 iconTheme 与裸 Icon 解析） | 半机器（`navInactiveForeground` 在扫描网外、3:1 为批次 4 目标态；图标用例只钉主题与「关于」页） |
| D3 | 白字压实心主色按需压到刚过 AA（危险红走 D19） | `design_tokens_test`（4.5 判）+ `glass_segment_ink_test` / `recurring_month_grid_ink_test`（渲真件读字色）+ `solid_accent_guard_test`（调用点扫描） | 半机器（盲区：填色存在局部变量里、`LinearGradient` 的停靠点；`TextStyle.color` 不在此列） |
| D4 | 玻璃两档；省电档结构/交互一字不变 | `glass_tier_test`（结构 + 反方向像素 + **中性纯色底两档逐像素相同**）+ `glass_white_on_white_test`（白底描边可辨识） | 机器拦（盲区：只验 `GlassBlur` 那一层，`GlassPanel` 的配方差异仍靠 D1 的令牌守；白底只盖四处） |
| D5 | 液态档判据只许定义处 + 6 个文件；另三个档位标志各有各的范围 | `liquid_scope_guard_test` | 机器拦（四个标志各一张范围表 + 常驻证据；改动必须同时改表与证据） |
| D6 | 触觉三档、不重复震 | `haptics_guard_test` + `haptics_commit_points_test` | 机器拦 |
| D7 | 可编辑暗示只用三种视觉语言 | `editable_affordance_test`（按页钉） | 半机器（新页面不在名单内） |
| D8 | 新界面必须进视觉工装屏单 | `visual_coverage_test`（每个 `*_screen.dart` 的类名必须出现在屏单源码的**代码**里） | 半机器（盲区：只认以 `Screen` 结尾的顶层类；弹层宿主与命令式弹层不在其列） |
| D9 | 弹簧两条方向分开、离散格式扫数 | `liquid_lens_test` | 半机器（只钉 Lift/Drop 不对称；Lit/Unlit 未钉） |
| D10 | 玻璃不采样玻璃；uniform 0 不是你的 | `glass_refraction_test` | 机器拦 |
| D11 | 班次色可读性 = 描边对比度 ≥1.3501 | `shift_palette_test`（16 颗 × 4 卡底） | 机器拦 |
| D12 | 正文禁截断；单行溢出只许 ellipsis | `tool/visual/text_fit_guard_test.dart` | 机器拦 |
| D13 | 字号 = 系统字号 × App 字号档，上限 1.5×（草案） | `app_font_size_test` | 机器拦（当前整层替换；公式与上限 = 目标态，批次 4） |
| D14 | 24 小时制写死，1440 显示 `24:00` | `shift_rotation` 相关用例 | 半机器 |
| D15 | 命中区 48dp，视觉尺寸与命中区分离 | `press_feedback_guard_test` 等 | 半机器（当前断言 44dp；48dp = 目标态，批次 4） |
| D16 | 豁免必须具名可查 | `design_tokens_test` 的豁免解析 + 评审 | 半机器 |
| E1 | 版本号 X.Y 用户定，AI 只改 Z | `app_info_test` | 机器拦（`appVersion` 与 `appBuild` 都对齐 pubspec） |
| E2 | 改"今天归哪套"必须重排闹钟 | `schedule_management_test` 等（页面级钉 `reconcileNativeAlarms`） | 半机器（新入口不在名单） |
| E3 | saveSchedule 按 id 增量 upsert | 无 | 自守 |
| E4 | 改 Drift 表后必须重生成 | `ci.yml`「生成代码是否最新」 | 机器拦（只比 app_database.g.dart） |
| E5 | 日期/时钟走 `appNow()` + `kAnchor` | `clock_guard_test` + `time_of_day_guard_test` | 机器拦（扫 `lib` / `test` / `tool`；放行 `appNow = DateTime.now` 这条还原写法。盲区：字符串插值里的调用被剥壳器一起清掉） |
| E6 | 开工报技能；收尾过 verification | `scripts/verify-done.sh` | 半机器（"报技能"自守） |
| E7 | 扫源码/扫文档先剥注释与围栏 | `test/support/source_scan.dart` | 机器拦（模板可复用） |
| E8 | 改 UI 后跑视觉工装出图 | 无 | 自守 |
| E9 | 发布分支纪律；latest.json 只同步本次通道 | `scripts/release.ps1` 第 8b 步 | 机器拦（发完核对自守） |
| E10 | 不跑 dart format；不并发跑 flutter test | 无 | 自守 |
| E11 | 测试条数只增不减，EXPECTED_TESTS 同步 | `.github/workflows/ci.yml` | 机器拦 |
| E12 | 用户可见文案走 L10n | `i18n_guard_test`（`Text(` 首位参 + 具名参数位，带自证） | 半机器（盲区：拼接、插值、`tool/` 与 `test/`） |
| E13 | await 后必检 mounted；catch 不许空吞 | 无 | 自守 |
| E14 | 单文件 ≤800 行（非生成物） | 无（台账在条目内） | 自守 |
| E15 | 注释中文、写"为什么"、文件头写全路径 | 无 | 自守 |
| E16 | 测试按 `stem_test` / 行为命名分工 | 无 | 自守 |
| E17 | 仓库卫生：worktree 与派生产物 | `.gitignore` | 自守（`prune` 不回收，只能 `remove`） |
| D17 | 弹层只走三入口；破坏性动作红（D19）+ 具名确认 | `glass_overlay_guard_test` | 半机器（红与对比度由 `color_contrast_pairs_test` 守，批次 4a） |
| E18 | 新代码先答落点四问 | 无 | 自守 |
| E19 | 抽件不改行为；同一算式只许一处 | 无 | 自守 |
| D18 | 图标单一集 + `_outlined` 一代 + `AppIcons` 名册 | `test/app_icon_guard_test.dart` + `design_tokens_test` | 机器拦（批次 3；Icon+Text 间隙半机器：`spaceXs` 棘轮 4） |
| D19 | 颜色角色成对、状态层、scrim 0.45、对比度门槛 | `color_contrast_pairs_test` + `ui_literals_guard_test` | 半机器（批次 4a；`outline`/`focusRing`、FilledButton/ListTile 未落地） |
| D20 | 间距 7 节奏档 + 光学 4 档令牌；圆角/尺寸用法表 | `design_tokens_test` + `AppSizes` | 半机器（已落地批次 2；控件高度扫描 = 批次 4） |
| D21 | 曲线令牌化；描边/阴影阶梯；`disableAnimations` | `ui_literals_guard_test` | 半机器（曲线/时长已落地批次 2；描边/阴影 = 批次 4；`disableAnimations` 靠工装） |
| D22 | 令牌登记表、命名白名单、`removedTokens` | token_registry_guard_test 待建；`scripts/standards_check.py` | 机器拦（目标态，批次 5；登记表内容自守） |
| E20 | 共享件完成清单（令牌/三档/屏单/守卫/48dp/图标） | 无 | 自守 |

**自守条目共 11 条**（E3、E8、E10、E13、E14、E15、E16、E17、E18、E19、E20），
按"每条上线前必须人工过一遍"处理；任何一条想要护栏，先补护栏，再把它从这里删掉 —— **矩阵是台账，
不是奖状**。

## 5. 维护纪律

1. **改规范 = 改三处**：条目正文 + §4 矩阵行 + `AGENTS.md` 的引用（若路径或读法变了）。漏一处即为漂移。
2. **数字不钉死**。条数、屏数、调用点数一律写"认 `flutter test` 尾行 `+N`"或"以本文 §4 为准"。
   历史教训：文档钉死"当前 1242 条""视觉工装 1284 条"，一次改动就让整句话变成假话。
3. **加条目要比改代码更难**。新条目必须带：一条可复现核查动作、至少 3 处现有证据（证明它已是惯例）、
   一段"违反它会怎样"。
4. **每版发版前或每季度**做一次规范审计：逐条核对矩阵强度，证据落
   `docs/decisions/evidence/<YYYY-MM-DD>-standards-audit/README.md`（照 `2026-11-08-standards-audit` 的格式：
   判定表 + 漂移清单 + 复现命令 + 日期与对应提交）。审计发现的漂移当次修完，不留到下次。
5. **规范层体积红线**：四份文件合计 **≤ 56 KB**（2026-11-08 审计后实测以 `standards_check.py` 输出为准；2026-12-28 批次 1 由三份重排为四份、总数不变）。
   每版审计时复核一次；超了说明在写历史，把细节搬去 `docs/decisions/`。
6. **护栏自检**：`python scripts/standards_check.py`——断言四份文件里引用的每个路径都真实存在、
   §4 矩阵的行数与条目数一致（D/E 编号不缺不重）。改完规范层跑一次，红了就是写了不存在的东西。

## 6. 现状与待办（2026-11-26 复核）

证据：`docs/decisions/evidence/2026-11-26-standards-audit/README.md`。

2026-11-08 登记的那批待补护栏已全部补完（v0.14.1 + v0.14.2 两轮），§4 强度已同步。
2026-12-28 批次 1 新增 D18–D22 与 E20；批次 2 已落地 AppMotion/AppSizes、节奏档 + 扩扫、两份新守卫；批次 3 已落地，批次 4–5 仍标目标态。
三类新护栏（`solid_accent_guard` / `clock_guard` / `glass_tier`）的盲区写在 §4 对应行，**别当成「全守住了」**。下次审计直接从 §4 的强度标记查起。
