# UI 令牌登记表（草案 · UI 标准化批次 1）

> 2026-12-28 建立，对应 `docs/standards/ui-standards.md` D22。**这是登记表，不是第二份真相**：
> 批次 5 建 `token_registry_guard_test`（源码公开字段 ↔ 本表双向核对）后，改令牌必须同步改本表。
> 列：分节 / 令牌 / 类型 / 层（L0 原始值、L1 语义角色、L2 组件配方）/ 形态（const、派生、getter）/ 用途 / 配对。
> 「用途」以 `core/design_tokens.dart` 的注释为准，本草案不重抄；「since」在批次 5 守卫落地时补齐。

## 1. 既有令牌（`AppTokens` 公开成员，133 个）

| 分节 | 令牌 | 类型 | 层 | 形态 | 配对 / 备注 |
|---|---|---|---|---|---|
| 圣诞外观（支持者专属，v0.14.16） | `christmasLook` | ChristmasLook | L0 | const | — |
| 圣诞外观（支持者专属，v0.14.16） | `christmasDefaultLook` | ChristmasLook | L0 | const | — |
| 圣诞外观（支持者专属，v0.14.16） | `christmasPalette` | ChristmasPalette? | L0 | getter | — |
| 颜色：中性背景 + 文字（明/暗各一套） | `bgLight` | Color | L0 | const | — |
| 颜色：中性背景 + 文字（明/暗各一套） | `bgDark` | Color | L0 | const | — |
| 颜色：中性背景 + 文字（明/暗各一套） | `surfaceLight` | Color | L0 | const | — |
| 颜色：中性背景 + 文字（明/暗各一套） | `surfaceDark` | Color | L0 | const | — |
| 颜色：中性背景 + 文字（明/暗各一套） | `inkLight` | Color | L0 | const | — |
| 颜色：中性背景 + 文字（明/暗各一套） | `inkDark` | Color | L0 | const | — |
| 颜色：中性背景 + 文字（明/暗各一套） | `inkMutedLight` | Color | L0 | const | 批次 5 删除或并入角色 |
| 颜色：中性背景 + 文字（明/暗各一套） | `inkMutedDark` | Color | L0 | const | 批次 5 删除或并入角色 |
| 语义色 | `danger` | Color | L1 | const | 现状配白 4.23 不达标；批次 4 换 `dangerSolid`/`onDanger`/`dangerInk` |
| 语义色 | `success` | Color | L1 | const | `onSuccess` 取深色（配白 1.74） |
| 语义色 | `holiday` | Color | L1 | const | — |
| 语义色 | `noteMark` | Color | L1 | const | — |
| 统计图表（v0.13.17，v0.13.19 精修） | `chartOvertime` | Color | L1 | const | — |
| 统计图表（v0.13.17，v0.13.19 精修） | `chartLeave` | Color | L1 | const | — |
| 统计图表（v0.13.17，v0.13.19 精修） | `chartBlank` | Color | L1 | const | — |
| 统计图表（v0.13.17，v0.13.19 精修） | `chartUnscheduled` | Color | L1 | const | — |
| 统计图表（v0.13.17，v0.13.19 精修） | `chartRing` | double | L2 | const | — |
| 统计图表（v0.13.17，v0.13.19 精修） | `chartSegmentGap` | double | L2 | const | — |
| 统计图表（v0.13.17，v0.13.19 精修） | `chartTrack` | Color | L1 | 派生 | — |
| 统计图表（v0.13.17，v0.13.19 精修） | `tabularFigures` | List<FontFeature> | L2 | const | — |
| 圆角 | `radiusHair` | double | L0 | const | — |
| 圆角 | `radiusS` | double | L0 | const | — |
| 圆角 | `radiusM` | double | L0 | const | — |
| 圆角 | `radiusL` | double | L0 | const | — |
| 圆角 | `radiusXL` | double | L0 | const | — |
| 圆角 | `pillOf` | BorderRadius | L0 | 派生 | — |
| 间距：两套刻度 | `spaceXs` | double | L0 | const | — |
| 间距：两套刻度 | `spaceSm` | double | L0 | const | — |
| 间距：两套刻度 | `spaceMd` | double | L0 | const | — |
| 间距：两套刻度 | `spaceLg` | double | L0 | const | — |
| 间距：两套刻度 | `spaceXl` | double | L0 | const | — |
| 间距：两套刻度 | `space2xl` | double | L0 | const | — |
| 间距：两套刻度 | `space3xl` | double | L0 | const | — |
| 间距：两套刻度 | `gapHair` | double | L0 | const | — |
| 间距：两套刻度 | `padChipV` | double | L0 | const | — |
| 间距：两套刻度 | `gapIconText` | double | L0 | const | — |
| 间距：两套刻度 | `gapIconTextLg` | double | L0 | const | — |
| 玻璃模糊 sigma | `blurCard` | double | L2 | const | — |
| 玻璃模糊 sigma | `blurPanel` | double | L2 | const | — |
| 玻璃模糊 sigma | `navRefractSigma` | double | L2 | const | — |
| 时长（非弹簧过渡） | `durFast` | Duration | L0 | const | — |
| 时长（非弹簧过渡） | `durMed` | Duration | L0 | const | — |
| 时长（非弹簧过渡） | `durSlow` | Duration | L0 | const | — |
| 时长（非弹簧过渡） | `durRingEnter` | Duration | L0 | const | — |
| 时长（非弹簧过渡） | `durGlassIn` | Duration | L0 | const | — |
| 时长（非弹簧过渡） | `durGlassOut` | Duration | L0 | const | — |
| 时长（非弹簧过渡） | `durSceneLight` | Duration | L0 | const | — |
| 时长（非弹簧过渡） | `durCelebration` | Duration | L0 | const | — |
| Q 弹弹簧 + 缩放 | `qSpring` | SpringDescription | L0 | const | — |
| Q 弹弹簧 + 缩放 | `pressScale` | double | L0 | const | — |
| Q 弹弹簧 + 缩放 | `pillGrow` | double | L0 | const | — |
| Q 弹弹簧 + 缩放 | `lensLiftOmega` | double | L2 | const | — |
| Q 弹弹簧 + 缩放 | `lensLiftZeta` | double | L2 | const | — |
| Q 弹弹簧 + 缩放 | `lensDropOmega` | double | L2 | const | — |
| Q 弹弹簧 + 缩放 | `lensDropZeta` | double | L2 | const | — |
| Q 弹弹簧 + 缩放 | `lensSlideOmega` | double | L2 | const | — |
| Q 弹弹簧 + 缩放 | `lensSlideZeta` | double | L2 | const | — |
| Q 弹弹簧 + 缩放 | `lensStretchOmega` | double | L2 | const | — |
| Q 弹弹簧 + 缩放 | `lensStretchZeta` | double | L2 | const | — |
| Q 弹弹簧 + 缩放 | `lensIconPinch` | double | L2 | const | — |
| Q 弹弹簧 + 缩放 | `lensIconPush` | double | L2 | const | — |
| Q 弹弹簧 + 缩放 | `lensIconRingSigma` | double | L2 | const | — |
| Q 弹弹簧 + 缩放 | `lensRingWidth` | double | L2 | const | — |
| Q 弹弹簧 + 缩放 | `lensRingCoreWidth` | double | L2 | const | — |
| Q 弹弹簧 + 缩放 | `lensHaloWidth` | double | L2 | const | — |
| Q 弹弹簧 + 缩放 | `lensHaloBlur` | double | L2 | const | — |
| Q 弹弹簧 + 缩放 | `lensHaloInnerWidth` | double | L2 | const | — |
| Q 弹弹簧 + 缩放 | `lensHaloInnerBlur` | double | L2 | const | — |
| Q 弹弹簧 + 缩放 | `lensGlowWidth` | double | L2 | const | — |
| Q 弹弹簧 + 缩放 | `lensGlowBlur` | double | L2 | const | — |
| Q 弹弹簧 + 缩放 | `lensLitOmega` | double | L2 | const | — |
| Q 弹弹簧 + 缩放 | `lensLitZeta` | double | L2 | const | — |
| Q 弹弹簧 + 缩放 | `lensUnlitOmega` | double | L2 | const | — |
| Q 弹弹簧 + 缩放 | `lensUnlitZeta` | double | L2 | const | — |
| Q 弹弹簧 + 缩放 | `lensRingFullSpeed` | double | L2 | const | — |
| Q 弹弹簧 + 缩放 | `lensMaxStep` | Duration | L2 | const | — |
| Q 弹弹簧 + 缩放 | `lensLiftWidth` | double | L2 | const | — |
| Q 弹弹簧 + 缩放 | `lensVelocityRef` | double | L2 | const | — |
| Q 弹弹簧 + 缩放 | `lensStretch` | double | L2 | const | — |
| Q 弹弹簧 + 缩放 | `lensSquash` | double | L2 | const | — |
| Q 弹弹簧 + 缩放 | `lensHoldDelay` | Duration | L2 | const | — |
| 排版：角色令牌 | `ringClock` | TextStyle | L0 | const | — |
| 排版：角色令牌 | `pageTitle` | TextStyle | L0 | const | — |
| 排版：角色令牌 | `bigNumber` | TextStyle | L0 | const | — |
| 排版：角色令牌 | `dialogTitle` | TextStyle | L0 | const | — |
| 排版：角色令牌 | `sectionTitle` | TextStyle | L0 | const | — |
| 排版：角色令牌 | `cellDate` | TextStyle | L0 | const | — |
| 排版：角色令牌 | `cellDateSm` | TextStyle | L0 | const | — |
| 排版：角色令牌 | `cellShift` | TextStyle | L0 | const | — |
| 排版：角色令牌 | `titleStrong` | TextStyle | L0 | const | — |
| 排版：角色令牌 | `labelStrong` | TextStyle | L0 | const | — |
| 排版：角色令牌 | `rowPrimary` | TextStyle | L0 | const | — |
| 排版：角色令牌 | `rowSecondary` | TextStyle | L0 | const | — |
| 排版：角色令牌 | `labelSecondary` | TextStyle | L0 | const | — |
| 排版：角色令牌 | `microStrong` | TextStyle | L0 | const | — |
| 排版：角色令牌 | `microLabel` | TextStyle | L0 | const | — |
| 排版：角色令牌 | `microText` | TextStyle | L0 | const | — |
| 排版：角色令牌 | `tinyLabel` | TextStyle | L0 | const | — |
| 排版：角色令牌 | `scaled` | TextStyle | L0 | 派生 | — |
| 图标尺寸：三档 | `iconSm` | double | L0 | const | — |
| 图标尺寸：三档 | `iconMd` | double | L0 | const | — |
| 图标尺寸：三档 | `iconLg` | double | L0 | const | — |
| 图标尺寸：三档 | `solidAccent` | Color | L1 | 派生 | — |
| 图标尺寸：三档 | `accentGradient` | LinearGradient | L1 | 派生 | — |
| 真实饱和度：玻璃后面那层背景的处理 | `glassSaturation` | ColorFilter | L2 | const | — |
| 玻璃配方（统一，两档：glassTint 胶囊/按钮、glassSurface 卡片/面板） | `glassTint` | List<Color> | L2 | 派生 | — |
| 玻璃配方（统一，两档：glassTint 胶囊/按钮、glassSurface 卡片/面板） | `glassSurface` | List<Color> | L2 | 派生 | — |
| 玻璃配方（统一，两档：glassTint 胶囊/按钮、glassSurface 卡片/面板） | `glassBorder` | Color | L2 | 派生 | — |
| 玻璃配方（统一，两档：glassTint 胶囊/按钮、glassSurface 卡片/面板） | `glassTintEmphasis` | List<Color> | L2 | 派生 | — |
| 玻璃配方（统一，两档：glassTint 胶囊/按钮、glassSurface 卡片/面板） | `glassBorderEmphasis` | Color | L2 | 派生 | — |
| 玻璃配方（统一，两档：glassTint 胶囊/按钮、glassSurface 卡片/面板） | `glassChipTint` | List<Color> | L2 | 派生 | — |
| 玻璃配方（统一，两档：glassTint 胶囊/按钮、glassSurface 卡片/面板） | `glassChipBorder` | Color | L2 | 派生 | — |
| 玻璃配方（统一，两档：glassTint 胶囊/按钮、glassSurface 卡片/面板） | `glassChipShadow` | Color | L2 | 派生 | — |
| 玻璃配方（统一，两档：glassTint 胶囊/按钮、glassSurface 卡片/面板） | `glassChipInk` | Color | L2 | getter | — |
| 玻璃配方（统一，两档：glassTint 胶囊/按钮、glassSurface 卡片/面板） | `glassRimProbe` | List<Color> | L2 | 派生 | — |
| 玻璃配方（统一，两档：glassTint 胶囊/按钮、glassSurface 卡片/面板） | `glassRimProbeWidth` | double | L2 | 派生 | — |
| 玻璃配方（统一，两档：glassTint 胶囊/按钮、glassSurface 卡片/面板） | `navLensProtrude` | double | L2 | const | — |
| 玻璃配方（统一，两档：glassTint 胶囊/按钮、glassSurface 卡片/面板） | `lensLiftRatio` | double | L2 | const | — |
| 玻璃配方（统一，两档：glassTint 胶囊/按钮、glassSurface 卡片/面板） | `lensRimRefCapsuleH` | double | L2 | const | — |
| 玻璃配方（统一，两档：glassTint 胶囊/按钮、glassSurface 卡片/面板） | `lensEdgeFade` | double | L2 | const | — |
| 玻璃配方（统一，两档：glassTint 胶囊/按钮、glassSurface 卡片/面板） | `glassHighlight` | List<Color> | L2 | 派生 | — |
| 玻璃配方（统一，两档：glassTint 胶囊/按钮、glassSurface 卡片/面板） | `glassHighlightStop` | double | L2 | 派生 | — |
| 玻璃配方（统一，两档：glassTint 胶囊/按钮、glassSurface 卡片/面板） | `glassShadow` | BoxShadow | L2 | 派生 | — |
| 文字明度：两档 | `inkMutedAlpha` | double | L1 | const | — |
| 文字明度：两档 | `inkFaintAlpha` | double | L1 | const | — |
| 文字明度：两档 | `inkMuted` | Color | L1 | 派生 | — |
| 文字明度：两档 | `inkFaint` | Color | L1 | 派生 | — |
| 文字可读性 | `contrastRatio` | double | L1 | 派生 | — |
| 文字可读性 | `inkFor` | Color | L1 | 派生 | — |
| 文字可读性 | `onSolid` | Color | L1 | 派生 | — |

**其它令牌类**

| 类 / 文件 | 成员 | 层 | 用途 |
|---|---|---|---|
| `NavTokens`（`core/nav_tokens.dart`） | `navFill` / `navBorder` / `navForeground` / `navInactiveForeground` | L2 | 底部悬浮导航胶囊角色；`navInactiveForeground` 暗 0.72 / 亮 0.55 纳入 3:1（D19） |
| `CapsuleEdgeTokens`（`core/capsule_edge_tokens.dart`） | `capsuleEdge*` 11 个常量 + `capsuleEdgeRim` / `capsuleEdgeShadow` / `capsuleEdgeWarm` / `capsuleEdgeCool` | L2 | 胶囊边光配方 |
| `ChristmasPalette`（`core/seasonal_tokens.dart`） | `kChristmasFrost` / `kChristmasFestive` / `kChristmasPlayful`（`bg*` / `blob*` / `glassTint*` / `rim*` / `snow*` / `accent*` / `sceneText` / `berry*` / `pine*`） | L2 | 圣诞档调色板；`berry`/`pine` 只上挂件 |
| `kShiftPalette`（`core/shift_palette.dart`） | `kShiftPalette`（16 颗）/ `kShiftChipTintAlpha` 0.14 / `kShiftChipStrokeAlpha` 0.45 / `kShiftCard*` 4 颗卡底 / `kShiftColorBar` 1.3501 | L1 | 班次色盘（D11）；16 颗不动 |
| `AppLayout` + 顶层常量（`core/layout.dart`） | `kNavCapsuleInset` 96 / `kFloatingActionInset` 160 / `kFloatingBarInset` 84 / `kFloatingSaveInset` 92 / `kNavCapsuleMaxWidth` 440 / `maxContentWidth` 720 / 断点 360·480·720 | L2 | 底部避让与内容限宽 |
| `AppColors`（`core/theme/app_colors.dart`） | `primary` / `sky` / `teal` / `orange` / `rose` / `accentPalette` / `shiftDay` / `shiftNight` / `shiftAfterNight` / `shiftRest` / `bgBlob` | L0 | **历史残留**：班次色 4 个与 `shift_palette.dart` 重复；批次 5 清理（D22） |

## 2. 新增语义色（D19，已落地批次 4a）

| 令牌 | 层 | 值 | 用途 | 配对 / 对比度 |
|---|---|---|---|---|
| `dangerSolid` | L1 派生 | `solidAccent(danger)` → #DB211C | 实心危险面（`GlassActionButton.danger` 渐变由它派生） | `onDanger` 白 ≥4.5（0.92 端压白 4.55） |
| `onDanger` | L1 派生 | `onSolid(dangerSolid)` → 白 | 危险实心面上的字/图标 | `dangerSolid` ≥4.5 |
| `dangerGradient` | L1 派生 | 浅 [1.0, 0.92] / 深 [0.85, 0.55]，由 `dangerSolid` 派生 | 危险按钮渐变 | 停靠点压白/bgDark ≥4.5 |
| `dangerInkLight` / `dangerInkDark` / `dangerInk(context)` | L1 | 浅 #D9201C（4.66）/ 暗 #E74743（4.61） | 浅底红字 / 红图标（`GlassDeleteButton` 与 5 处前景） | ≥4.5 |
| `warningLight` / `warningDark` / `warning(context)` | L1 | 亮 #B45309（4.65）/ 暗 #F0A030（8.37） | 提醒 / 非阻塞 | `onWarning` ≥4.5 |
| `onWarningLight` / `onWarningDark` / `onWarning(context)` | L1 | 亮白（5.02）/ 暗 #1A1A1A（8.10） | warning 面上的字/图标（**分档**：深墨压亮 warning 仅 3.47） | ≥4.5 |
| `warningContainerLight` / `warningContainerDark` / `warningContainer(context)` | L1 | 亮 #FFF4D6 / 暗 #3D2A08 | 警告容器底 | `onWarningContainer` |
| `onWarningContainerLight` / `onWarningContainerDark` / `onWarningContainer(context)` | L1 | 亮 #5C3B00（9.21）/ 暗 #FFE0A6（10.74） | 警告容器上的字 | ≥4.5 |
| `scrim` | L1 | `Color(0x73000000)` 黑色 45%（深浅同值） | 弹窗 / 弹层遮罩（替换 black26/black87） | 不适用 |
| `stateFocusAlpha` / `statePressedAlpha` / `stateDraggedAlpha` | L1 | 0.10 / 0.10 / 0.16（M3 latest，只给 Material 原生控件） | 交互状态层；`stateLayerFor(ink, states)` / `stateLayer(context, states)` | — |
| `disabledContainerAlpha` / `disabledContentAlpha` / `disabledContainer(context)` / `disabledContent(context)` | L1 | 0.12 / 0.38（禁用不考核对比度） | 禁用态（`app_theme.dart` IconButton 禁用内容 0.38） | — |
| `outline` / `outlineVariant` / `focusRing` | L1 | 未定（需 ≥3:1） | 可交互控件边框 / 分隔线 / 焦点环 | **待批次 5**（无实测值，不编造） |
| alpha 令牌 | L1 | 现存 52 个不同 alpha 值收编（D2） | 界面层禁 `withValues(alpha: 数字)` | 批次 5 |

## 3. 新增尺寸 / 动效 / 图标令牌（D18–D21）

**拆分（E14）**：批次 2 已落地（2026-12-28）—— `AppMotion`（`core/app_motion.dart`）拿走全部时长 / 曲线 /
弹簧 / 透镜常量（44 个既有成员原值原注释搬入 + 3 条新曲线 + 3 条新时长），`AppSizes`
（`core/app_sizes.dart`）拿尺寸 / 触达 / 描边；`design_tokens.dart` 793 → 566 行。`AppTokens` 类名与
文件名不改；`AppIcons` 单独文件批次 3 已建（`core/app_icons.dart`，130 角色）。下表「状态」列：已落地 = 批次 2/3 完成；待落地 = 批次 4。

### 3.1 已落地（批次 2，零视觉改动）

| 类 | 令牌 | 值 | 用途 | 状态 |
|---|---|---|---|---|
| `AppMotion` | `curveEnter` / `curveExit` / `curveOvershoot` / `curveFade` | `Curves.easeOutCubic` / `easeInCubic` / `easeOutBack` / `easeOut` | 现有 4 种曲线原样命名；lib 内 23 行 / 32 次已同值替换 | 已落地 |
| `AppMotion` | `curveStandard` / `curveEmphasizedDecel` / `curveEmphasizedAccel` | `Cubic(0.2,0,0,1)` / `Cubic(0.05,0.7,0.1,1)` / `Cubic(0.3,0,0.8,0.15)` | M3 标准曲线，只给新组件 | 已落地 |
| `AppMotion` | `durSnackShort` / `durSnackLong` | 2s / 5s | 提示条停留（`glass_snackbar.dart`） | 已落地 |
| `AppMotion` | `durAmbientCycle` | 26s | 流动背景循环周期（`animated_background.dart`） | 已落地 |
| `AppMotion` | `durFast/Med/Slow/RingEnter/GlassIn/GlassOut/SceneLight/Celebration`、`qSpring`、`pressScale`、`pillGrow`、`lens*` 33 个（含 `lensLiftRatio`/`lensRimRefCapsuleH`/`lensEdgeFade`/`lensMaxStep`/`lensHoldDelay`） | 原值 | 从 `AppTokens` 原值原注释搬入；引用已全仓改 `AppMotion.*` | 已落地 |
| `AppSizes` | `tapTargetMin` | 48 | 命中区下限（D15）；4b 起 `HitTarget` 不占布局地用于共享件可点入口（含语义矩形） | 已落地 |
| `AppSizes` | `iconXl` | 48 | 大图标（收编 4 处 `iconLg * 2`），批次 3 已换用 | 已落地 |
| `AppSizes` | `sizePillCompact` / `sizePill` / `sizePillTall` | 36 / 40 / 44 | GlassPill 紧凑入口（6 处）/ 默认 / 高胶囊（3 处） | 已落地（同值） |
| `AppSizes` | `sizeSegment` | 44 | GlassSegment 默认；4b 起 38/34/40 特例已并回 | 已落地 |
| `AppSizes` | `fontScaleMax` | 1.5 | D13 字号/图标总倍率上限（4b） | 已落地 |
| `AppSizes` | `sizeButton` / `sizeButtonCompact` | 56 / 48 | GlassButton 默认 / 编辑页保存胶囊 | 已落地（同值） |
| `AppSizes` | `sizeActionBar` | 56 | 操作条（闹钟 / 排班管理） | 已落地（同值） |
| `AppSizes` | `sizeNavCapsule` / `sizeNavCapsuleShort` | 64 / 52 | 底栏胶囊（常规 / 短屏） | 已落地（同值） |
| `AppSizes` | `dialogMaxWidth` | 420 | 弹窗最大宽 | 已落地（同值） |
| `AppSizes` | `strokeHair` / `strokeThick` | 1 / 2 | 描边宽度（本批只定义，换用在批次 4） | 已定义 |
| `AppTokens` | `rhythmScale` | `[4,8,12,16,20,24,32]` | 节奏档全集，`design_tokens_test._spacingOk` 从这里派生 | 已落地 |
| `AppIcons` | 130 角色 | `core/app_icons.dart` | const IconData 语义名册（D18，130 角色 / 130 码点）；`Icons.*` 只许在 app_icons.dart | 已落地（批次 3） |

### 3.2 待落地（批次 4）

| 令牌 | 层 | 值 | 用途 | 批次 |
|---|---|---|---|---|
| `elevCard / elevFloating / elevDialog` | L2 | 配方（收编 BoxShadow 20 处 + glassShadow） | 阴影阶梯 | 4 |

## 4. 命名规则（D22）

1. 颜色角色 `^(on)?[a-z][A-Za-z]*(Container)?$`；状态 `state(Hover|Focus|Pressed|Dragged|Selected)` / `disabled(Container|Content)`；图表 `chart[A-Z].*`；既有前缀 `icon*/space*/gap*/pad*/radius*/dur*/ink*Alpha` 与 17 个 TextStyle 白名单。
2. 禁值名（`blue500` / `red` / `white`）与按尺寸命名的字号；新名不缩写（写 `background` 不写 `bg`；旧名不改）。
3. 派生函数（`pillOf` / `solidAccent` / `onSolid` / `inkFor` / `contrastRatio` / `scaled` / `glass*`）在表里标「派生」，写清输入输出与为什么不是常量。
4. 别名而非改名：旧字段不动；同值新角色用 const 别名，明暗两值或派生值做成 context 函数。
5. 新令牌必须带一句用途注释。

## 5. 改名 / 删除登记 `removedTokens`（草案，批次 5 落地）

| 旧名 | 新名 / 处置 | 状态 |
|---|---|---|
| `AppColors.shiftDay/shiftNight/shiftAfterNight/shiftRest` | 删（与 `kShiftPalette` 重复） | 待批次 5 |
| `inkMutedLight` / `inkMutedDark` | 删除或并入角色（`inkMuted(context)`） | 待批次 5 |
| `glassShadow` | 并入阴影令牌 `elevCard` / `elevFloating` / `elevDialog` | 待批次 4 |
| `_outline` / `_rounded` 图标名 | → `_outlined` 一代 + `AppIcons.<角色>` | 已落地批次 3 |

> 登记表是草案：`since` 列与逐条用途说明在批次 5 守卫测试落地时补齐（届时由 `token_registry_guard_test` 做源码 ↔ 表双向核对）。
