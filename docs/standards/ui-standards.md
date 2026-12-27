# UI 标准 · 规范层（D18–D22）

> 动图标/颜色/间距/动效/令牌命名前先读本文件；历史在 `docs/decisions/ui-rules.md`、`docs/decisions/glass.md`。
> 五段式与强度见 `README.md` §2、§4。大表：`docs/decisions/ui-tokens-registry.md`、`docs/decisions/ui-standards-reference.md`（配对 §1 / 用法 §2 / 配字 §3 / 动效 §4 / 清单 §5）。
> 标「目标态，批次 N」的尚未落地，按「现状」办事。

### D18. 图标：单一图标集 + `_outlined` 一代 + `AppIcons` 名册
- **原则**：只用 Material Icons；默认 `_outlined` 一代，`_outline` / `_rounded` 为禁词，实心只表选中/已完成并与线形成对；不写 `fill:/weight:/grade:/opticalSize:`；产品层只写 `AppIcons.<角色>`（按用途），`Icons.*` 只许在 app_icons.dart；尺寸 `iconSm 16` / `iconMd 20` / `iconLg 24` + `iconXl 48`，配字按配字表；图标↔文字间距只用 `gapIconText 6` / `gapIconTextLg 10`；装饰图标 `excludeFromSemantics: true`，纯图标按钮用 `tooltip:`（`IconButton` 无 `semanticLabel` 参数）；`iconSm` 不单独承载关键动作；命中区按 D15。
- **落到哪**：已落地（批次 3；4b 加随字号）——`app/lib/core/app_icons.dart` 130 角色 / 130 码点（全 `static const`），46 文件迁 `AppIcons.<角色>`；`AppIcon` 与两档 `iconTheme` 开 `applyTextScaling`（D13，值与上限不变）；现状：`Icons.*` 仅 app_icons.dart、`_outline`/`_rounded` 0、`semanticLabel:` 0、`IconButton(` 23 全带 `tooltip:`。
- **谁守门**：`app/test/app_icon_guard_test.dart`——**机器拦（批次 3）**：扫四目录 + app_icons 禁 `Icons.`、`_outline`/`_rounded`/四轴、`IconButton` 必带 `tooltip:`、图标种数/文件数基线只减、`AppIcons` 全 const、禁其它图标包与 `IconData(`、裸 `GestureDetector` 包 `Icon`，带自证。Icon+Text 间隙**半机器**：`spaceXs` 棘轮 4；盲区：只认 Icon→SizedBox→Text 三行相邻。另 `design_tokens_test` 守图标尺寸字面量。
- **例外与豁免**：底栏 `lensIconPinch` 特例；单点例外 `// icon-guard-ignore: <理由>`。
- **反模式**：同一图标新旧两样（`_outline` vs `_outlined` 换码点）；图标比字大；纯图标按钮没 tooltip；引第二套图标字体。

### D19. 颜色角色成对、状态层、遮罩、对比度门槛
- **原则**：语义角色成对（底/其上内容/容器底/容器上内容）；危险色 `dangerSolid`（压深到白字 ≥4.5:1）、`onDanger`、`dangerInk`（浅底红字/图标 ≥4.5:1）；`warning`/`onWarning`/`warningContainer`/`onWarningContainer`；`scrim` = 黑色 45%（深浅同值，替换 black26/black87）；状态层（focus 0.10 / pressed 0.10 / dragged 0.16 / 禁用容器 0.12 / 禁用内容 0.38）做成令牌、**只给 Material 原生控件用**；玻璃件按下仍走 `pressScale 0.96` + 触觉、不叠底色；界面层禁 `withValues(alpha: 数字)`；门槛：正文 ≥4.5:1、大字 ≥3:1、非文字可交互（图标/边框/焦点环/开关/勾选框）≥3:1、`navInactiveForeground` 纳入 3:1（不过线调值、不开豁免）、禁用态与装饰分隔线不考核；不靠颜色单独传达状态；`ColorScheme` 只用白名单（primary/onPrimary/secondary/surface/onSurface/error/outline/outlineVariant/scrim），禁生成值。
- **落到哪**：已落地（批次 4a）——`core/design_tokens.dart` 新令牌实值见 `docs/decisions/ui-standards-reference.md` §1；`GlassActionButton.danger` 由 `dangerSolid` 派生、`GlassDeleteButton` 等 5 处红前景改 `dangerInk(context)`、`glass_dialog.dart` 遮罩 = `scrim`、`donate_sheet.dart` 白底前景 = `inkLight`、`app_theme.dart` 两档 `iconButtonTheme` 接状态层（仅 `IconButton`）；`ui_literals_guard_test` 基线 Colors 70 / alpha 210。未落地：`outline`/`outlineVariant`/`focusRing`（批次 5）、FilledButton/ListTile。
- **谁守门**：`color_contrast_pairs_test`（全部配对 + `navInactiveForeground` 3:1 + 主题 IconButton 映射）**机器拦（批次 4a）**；`ui_literals_guard_test`、`design_tokens_test`、`solid_accent_guard_test`、`contrast_audit_test`、`visual_invariant_test`——**半机器**（状态层只守主题映射）。
- **例外与豁免**：`inkFaint` 0.35、禁用态、装饰分隔线（具名豁免，D16）；`Colors.transparent` 合法；玻璃配方 alpha 冻结（D4）；淡红底仍用 `danger` 原料。
- **反模式**：`GlassActionVariant.danger` 白字配半透明红（浅色 0.70 端压白 3.30:1）碰运气；给 `navInactiveForeground` 开豁免代替调值；随手写 `withValues(alpha: 0.xx)`；浅色 warning 配深墨字。

### D20. 间距·圆角·尺寸用法
- **原则**：间距只认 7 个节奏档 `{4,8,12,16,20,24,32}`，场景按用法表；光学 4 档（`gapHair 2` / `padChipV 3` / `gapIconText 6` / `gapIconTextLg 10`）只用于控件内部两个元素、不进允许集、`0` 不放行；圆角只用 `radiusHair 2` / `radiusS 12` / `radiusM 16` / `radiusL 22` / `radiusXL 28` + `pillOf(height)`（胶囊/开关轨道/分段滑块/细长条唯一写法），不许「间距令牌当半径」，嵌套内层 ≤ 外层；共享件高度令牌化（GlassPill 40/36/44 / GlassSegment 44 / GlassButton 56 / compact 48 / 操作条 56 / 底栏 64·52 / 弹窗宽 420；`GlassSegment` 三特例 38/34/40 已并回 44，4b）；页面底部避让与内容限宽只引 `core/layout.dart` 常量。
- **落到哪**：`docs/decisions/ui-standards-reference.md` §2；`core/design_tokens.dart`；`core/layout.dart`；现状：`GlassSegment(` 12（无 height 特例）；已拆 `AppSizes`/`AppMotion`。
- **谁守门**：`design_tokens_test._spacingOk` 已升为节奏档集合 `{1}∪{4,8,12,16,20,24,32}`（从 `AppTokens.rhythmScale` 派生）+ 扩扫 5 项（`EdgeInsetsDirectional` / `spacing:` / `SizedBox.square` / `SizedBox.fromSize` / `BorderSide(width:)`）——**半机器（已落地，批次 2）**；控件高度字面量扫描与计数棘轮（批次 4）；「用哪档」的语义正确性自守。
- **例外与豁免**：不在 7+4 档里的值归控件尺寸令牌或具名常量（`// design-tokens-ignore: <理由>`）；自定义部件参数不在扫描网内。
- **反模式**：把 28/36/40/44/56/120 硬塞进间距档；`Radius.circular(AppTokens.spaceXs)` 越权；把 8 个调用点的默认 44 改成 40。

### D21. 动效、阴影、描边
- **原则**：曲线令牌化——现有 4 种原样起名（`curveEnter`=easeOutCubic、`curveExit`=easeInCubic、`curveOvershoot`=easeOutBack、`curveFade`=easeOut，零视觉改动）+ 3 条 M3 标准曲线（`curveStandard`、`curveEmphasizedDecel`、`curveEmphasizedAccel`，值见 §4）只给新组件；新代码禁 `Curves.*` 字面量；时长用 `dur*` 令牌（UI 交互 ≤300ms 默认，>500ms 只给品牌/过场具名例外）；`disableAnimations` 下过场不播、落雪静态、非弹簧过渡直切；弹簧体系不动（D9）；描边 `strokeHair 1` / `strokeThick 2`，阴影收编 `elevCard` / `elevFloating` / `elevDialog` + `glassShadow` 并入（目标态，批次 4）；触觉按 D6。
- **落到哪**：`docs/decisions/ui-standards-reference.md` §4；`core/app_motion.dart`；现状：`Curves.` 已清零、`BoxShadow(` 20 处、`glassShadow` 2 处。
- **谁守门**：`ui_literals_guard_test` 守 `Curves\.` 为 0 与 `Duration(seconds:)` 具名豁免——**半机器（已落地，批次 2）**；`BoxShadow(` / `Border.all(width: 数字)` 需令牌或具名豁免（批次 4）；`disableAnimations` 靠工装。
- **例外与豁免**：`pageTransitionsTheme` 段；底栏 `lensIconPinch`；`animated_background.dart` 26s 循环与 `home_shell.dart` 3s 重试为非 UI 时长。
- **反模式**：把 easeOutBack 直接换成新曲线改观感；为动效引 Animate 库或照搬 M3 弹簧。

### D22. 令牌登记与命名（元治理）
- **原则**：每个公开令牌在登记表有且仅有一条记录（L0 原始 / L1 语义 / L2 组件）；命名：颜色角色 `^(on)?[a-z][A-Za-z]*(Container)?$`、状态 `state*` / `disabled(Container|Content)`、图表 `chart[A-Z].*`、既有前缀 `icon*/space*/gap*/pad*/radius*/dur*/ink*Alpha` 与 17 个 TextStyle 白名单；禁值名与按尺寸命名；新名不缩写（旧名不改）；改/删名进 `removedTokens` 并保留一版别名；新令牌必须带用途注释；ThemeExtension 只在批次 3 后做薄适配器、只包随主题变的语义色；旧名清理：`AppColors` 残留、`inkMutedLight/Dark`、`glassShadow`。
- **落到哪**：`docs/decisions/ui-tokens-registry.md`（草案：`AppTokens` 公开成员 + `NavTokens`/`CapsuleEdgeTokens`/`ChristmasPalette`/`kShiftPalette`/`AppLayout` 常量 + AppIcons 角色[目标态]）；`core/design_tokens.dart`；`core/theme/app_colors.dart`。
- **谁守门**：批次 5 建 token_registry_guard_test（源码公开字段 ↔ 登记表双向核对；命名正则白名单；`removedTokens` 键必须留别名或在案）——**机器拦（目标态）**；`scripts/standards_check.py` 核规范层路径、矩阵行数与四份合计 ≤56 KiB；登记表内容是否写对 = **自守**。
- **例外与豁免**：`danger`/`success`/`holiday`/`noteMark`/`chart*` 同名既是值又是角色（既有例外，登记表标 L1）；旧名不改。
- **反模式**：登记表当第二份真相不设双向守卫；为了「标准化」批量改名；新令牌没用途注释。
