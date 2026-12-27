# UI 标准参考表（对比度配对表 / 间距圆角尺寸用法表 / 图标配字表 / 动效配方表 / 共享件完成清单）

> 2026-12-28 UI 标准化批次 1 草案（`docs/standards/ui-standards.md` D18–D22 的附表）。
> 数值是当前实现实测或推荐草案；标「草案，批次 4 实测校准」的以批次 4 落地后为准。改表不改规范，改规范必须同步这里。

## 1. 对比度配对表（D19，草案）

门槛：正文 ≥4.5:1；大字（≥24px regular 或 ≥18.66px bold）≥3:1；非文字可交互（图标/边框/焦点环/开关/勾选框）≥3:1；
禁用态与装饰分隔线不考核。`inkMuted(context)` 按 `onSurface@0.62` 合成后实测（浅 onSurface #1A1B20）。

| 配对 | 背景 | 前景 | 实测 | 门槛 | 状态 |
|---|---|---|---:|---:|---|
| 正文 / 卡片 | surfaceLight #FFFFFF | inkLight #111118 | — | 4.5 | 达标 |
| 正文 / 页面底 | bgLight #F5F6FA | inkLight #111118 | — | 4.5 | 达标 |
| inkMuted / 白 | #FFFFFF | onSurface@0.62 | 4.83 | 4.5 | 达标 |
| inkMuted / 页面底 | #F5F6FA | onSurface@0.62 | 4.70 | 4.5 | 达标 |
| inkFaint / 白 | #FFFFFF | onSurface@0.35 | 2.19 | 豁免 | 有意低于 AA |
| danger / 白（现状） | #FFFFFF | danger #E53935 | 4.23 | 4.5 | **不达标，批次 4 换 dangerSolid** |
| danger / 页面底（现状） | #F5F6FA | danger #E53935 | 3.91 | 4.5 | **不达标** |
| dangerSolid / 白（候选） | #FFFFFF | dangerSolid #E32B27 | 4.525 | 4.5 | 候选（按 0.92 端压白底 ≥4.52 口径重算） |
| dangerInk 浅 / 页面底 | #F5F6FA | #D9201C | 4.66 | 4.5 | 候选 |
| dangerInk 暗 / 卡片 | #16161E | #E74743 | 4.61 | 4.5 | 候选 |
| success / 白 | #FFFFFF | success #4ADE80 | 1.74 | 4.5 | 不达标 → `onSuccess` 取深色（#111118 上 10.79） |
| warning 亮 / 页面底 | #F5F6FA | #B45309 | 4.65 | 4.5 | 候选 |
| warning 亮 / 白 | #FFFFFF | #B45309 | 5.02 | 4.5 | 候选 |
| warning 暗 / 卡片 | #16161E | #F0A030 | 8.37 | 4.5 | 候选 |
| onWarning（深墨） / warning | #F2A93B | #1A1A1A | 8.71 | 4.5 | 候选 |
| onWarningContainer 亮 / warningContainer 亮 | #FFF4D6 | #5C3B00 | 9.21 | 4.5 | 候选 |
| navInactiveForeground 亮（0.55） / 页面底 | #F5F6FA | onSurface@0.55 | 3.75 | 3.0（非文字） | 过 3:1；正文口径不足（D19 纳入 3:1） |
| navInactiveForeground 暗（0.72） / 卡片 | #16161E | onSurface@0.72 | 7.67 | 3.0 | 过 |
| scrim（黑色 45%）压白 | #FFFFFF | #000000@0.45 → #8C8C8C | — | 不适用 | 遮罩 |

> 玻璃/半透明面不按透明色直接算：用 `contrast_audit_test` 采样审计 + `visual_invariant_test` 基线。
> 当前实测基线见 `work/notes/ui-std-batch1-progress.md` 与调研报告 §4.1 A5。

## 2. 间距 / 圆角 / 尺寸用法表（D20，草案）

**节奏档（7 档，只许用这些）**

| 令牌 | 值 | 场景 |
|---|---:|---|
| `spaceXs` | 4 | 极小内边距、紧凑标签内距 |
| `spaceSm` | 8 | 同组行间、控件之间、卡片内紧凑元素间 |
| `spaceMd` | 12 | 列表行上下、紧凑卡片内边距 |
| `spaceLg` | 16 | 页面左右、卡片内边距、列表行左右（最常用） |
| `spaceXl` | 20 | 大内边距、短距离留白（少用） |
| `space2xl` | 24 | 区块间、分组间距 |
| `space3xl` | 32 | 大区块分隔、页面级留白（少用） |

**光学档（4 档，必须写令牌，不进节奏允许集）**：`gapHair 2`（极小贴合）、`padChipV 3`（小胶囊上下内边距）、
`gapIconText 6`（iconMd 与文字）、`gapIconTextLg 10`（iconLg 与文字）。只用于一个控件内部两个元素，不用于板块分隔。

**圆角**：`radiusHair 2` 发丝/极小色块；`radiusS 12` 小控件/小卡片/chip；`radiusM 16` 卡片/按钮默认；
`radiusL 22` 大面板/玻璃胶囊/底栏类；`radiusXL 28` 弹窗/全屏面板；`pillOf(height)` 胶囊/开关轨道/分段滑块/细长条。
不许 `Radius.circular(AppTokens.space*)`；嵌套内层 ≤ 外层。

**共享件高度 / 尺寸（目标态，批次 4 令牌化）**

| 令牌 | 值 | 现状 |
|---|---:|---|
| `tapTargetMin` | 48 | D15 新值；替换 `height: 44` / `minHeight: 44` |
| `sizePillCompact` | 36 | `GlassPill` 紧凑入口（6 处调用） |
| `sizePill` | 40 | `GlassPill` 默认 |
| `sizePillTall` | 44 | `GlassPill(height: 44)` 3 处 |
| `sizeSegment` | 44 | `GlassSegment` 默认；38/34/40 三个特例并回 44（批次 4） |
| `sizeButton` | 56 | `GlassButton` 默认 + `radiusM` |
| `sizeButtonCompact` | 48 | 编辑页 `_saveButtonHeight`（调用点值） |
| `sizeActionBar` | 56 | 操作条 3 处 |
| `sizeNavCapsule` / `sizeNavCapsuleShort` | 64 / 52 | `features/home/glass_nav_bar.dart` |
| `dialogMaxWidth` | 420 | `glass_dialog.dart` |
| `iconXl` | 48 | 收编 4 处 `iconLg * 2` |

**布局常量（`core/layout.dart`，不改值不搬类）**：`kNavCapsuleInset 96`、`kFloatingActionInset 160`、`kFloatingBarInset 84`、
`kFloatingSaveInset 92`、`kNavCapsuleMaxWidth 440`、`maxContentWidth 720`、断点 360/480/720。

## 3. 图标配字表（D18，草案）

| 图标档 | 配的文字角色 | 场景 |
|---|---|---|
| `iconSm 16` | `rowSecondary 13` / `labelSecondary 13` / `micro* 12` / `tinyLabel 11` | 只与文字同行 |
| `iconMd 20` | `rowPrimary 14` / `labelStrong 14` / `titleStrong 16` | 控件内默认（`AppIcon` 默认） |
| `iconLg 24` | `titleStrong 16` / `sectionTitle 18` / `dialogTitle 20` / `pageTitle 28` | 页面级行、顶栏、导航、弹窗、空态 |
| `iconXl 48` | 空态/大图 | 收编 `iconLg * 2` 4 处 |

间距：`gapIconText 6`（iconMd 与文字）/ `gapIconTextLg 10`（iconLg 与文字）。
风格：`_outlined` 一代（`_outline` 85 处、`_rounded` 4 处 → 0）；实心只表达选中/已完成/实心面。
语义：装饰 `excludeFromSemantics: true`；纯图标按钮 `tooltip:`（23 个 `IconButton` 当前 `tooltip:` 仅 7 行，批次 3 补全，文案走 L10n）；
`semanticLabel` 只用于 `Icon`/`AppIcon`；`iconSm` 不单独承载关键动作。

## 4. 动效配方表（D21，草案）

| 曲线令牌 | 值 | 现状 |
|---|---|---|
| `curveEnter` | `Curves.easeOutCubic` | 现有 11 次 |
| `curveExit` | `Curves.easeInCubic` | 现有 3 次 |
| `curveOvershoot` | `Curves.easeOutBack` | 现有 9 次（Q 弹） |
| `curveFade` | `Curves.easeOut` | 现有 1 次 |
| `curveStandard` | `Cubic(0.2, 0, 0, 1)` | 新增，只给新组件 |
| `curveEmphasizedDecel` | `Cubic(0.05, 0.7, 0.1, 1)` | 新增，只给新组件 |
| `curveEmphasizedAccel` | `Cubic(0.3, 0, 0.8, 0.15)` | 新增，只给新组件 |

用途配方：浮层进场 `durGlassIn 300` + `curveEnter`；退场 `durGlassOut 200` + `curveExit`；短反馈 `durFast 120` + `curveFade`；
常规过渡 `durMed 220` + `curveStandard`；慢位移 `durSlow 340` + `curveEnter`；一次性过场 `durCelebration 2600`（不回程）；
响铃入场 `durRingEnter 650`；场景点亮 `durSceneLight 720`。弹簧体系（`qSpring`、6 组 `lens*`、`lensHoldDelay`、`lensMaxStep`）不动（D9）。
`disableAnimations`：过场不播、落雪静态、非弹簧过渡直切。

描边 / 阴影（目标态，批次 4）：`strokeHair 1` / `strokeThick 2`；`elevCard` / `elevFloating` / `elevDialog` + `glassShadow` 并入。

## 5. 共享件完成清单（E20）

新共享件（`core/widgets/`、`core/glass/`）上线前逐项过：
1. 只用令牌、无字面量（D1）；
2. 明暗 / 圣诞 / 省电三档都过（D4）；
3. 进视觉工装屏单（D8）；
4. 有守卫测试（E16）；
5. 触控 ≥ 48dp（D15）；
6. 图标走 `AppIcons`（D18）；
7. 高度等尺寸走 `AppSizes` 令牌（D20）；
8. 有用途注释与文件头（E15）。
