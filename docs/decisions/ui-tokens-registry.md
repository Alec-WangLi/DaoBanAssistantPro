# UI 令牌登记表（受检表 · 已与源码对齐 2026-12-28，批次 5）

> 对应 `docs/standards/ui-standards.md` D22。**本表不是第二份真相**：`app/test/token_registry_guard_test.dart`
> 做双向核对（源码公开成员 ↔ 本表），改令牌必须同步改本表；命名白名单与 `removedTokens` 也在那份守卫里。
> 列：分节 / 令牌 / 类型 / 层（L0 原始值、L1 语义角色、L2 组件配方）/ 形态（const、final、getter、派生）/ 用途。
> 「用途」取自 `core/*.dart` 的文档注释首句；本表按 `###` 小节对应源文件，守卫按小节解析。

## 1. 既有令牌

### 1.1 `AppTokens`（`app/lib/core/design_tokens.dart`）

| 分节 | 令牌 | 类型 | 层 | 形态 | 用途 / 备注 |
|---|---|---|---|---|---|
| 圣诞外观（支持者专属，v0.14.16） | `christmasLook` | ChristmasLook | L0 | 字段 | — |
| 圣诞外观（支持者专属，v0.14.16） | `christmasDefaultLook` | ChristmasLook | L0 | const | 正式版启用哪一档 |
| 圣诞外观（支持者专属，v0.14.16） | `christmasPalette` | ChristmasPalette? | L0 | getter | getter：按 christmasLook 取调色板 |
| 颜色：中性背景 + 文字（明/暗各一套） | `bgLight` | Color | L0 | const | — |
| 颜色：中性背景 + 文字（明/暗各一套） | `bgDark` | Color | L0 | const | — |
| 颜色：中性背景 + 文字（明/暗各一套） | `surfaceLight` | Color | L0 | const | — |
| 颜色：中性背景 + 文字（明/暗各一套） | `surfaceDark` | Color | L0 | const | — |
| 颜色：中性背景 + 文字（明/暗各一套） | `inkLight` | Color | L0 | const | — |
| 颜色：中性背景 + 文字（明/暗各一套） | `inkDark` | Color | L0 | const | — |
| 颜色：中性背景 + 文字（明/暗各一套） | `inkMutedDark` | Color | L1 | const | 保留（响铃页固定深底角色；不改观感） |
| 语义色 | `danger` | Color | L1 | const | — |
| 语义色 | `success` | Color | L1 | const | — |
| 语义色 | `holiday` | Color | L1 | const | — |
| 危险色角色（D19，批次 4a） | `dangerSolid` | Color | L1 | 派生 | 派生：solidAccent(danger) |
| 危险色角色（D19，批次 4a） | `onDanger` | Color | L1 | 派生 | 派生：onSolid(dangerSolid) |
| 危险色角色（D19，批次 4a） | `dangerGradient` | LinearGradient | L1 | 派生 | 派生：危险实心渐变 |
| 危险色角色（D19，批次 4a） | `dangerInkLight` | Color | L1 | const | 危险红作文字/图标色（浅底）：浅色 #D9201C（压 bgLight 4.66:1） |
| — | `dangerInkDark` | Color | L1 | const | 危险红作文字/图标色（深底）：深色 #E74743（压 surfaceDark 4.61:1） |
| — | `dangerInk` | Color | L1 | 派生 | 派生：按明暗取 dangerInkLight/Dark |
| 警告色角色（D19，批次 4a） | `warningLight` | Color | L1 | const | 警告色（浅色）：#B45309（压 bgLight 4.65:1） |
| 警告色角色（D19，批次 4a） | `warningDark` | Color | L1 | const | 警告色（深色）：#F0A030（压 surfaceDark 8.37:1） |
| 警告色角色（D19，批次 4a） | `warning` | Color | L1 | 派生 | 派生：按明暗取 warningLight/Dark |
| 警告色角色（D19，批次 4a） | `onWarningLight` | Color | L1 | const | warning 面上的字/图标（浅色）：白（压 #B45309 5.02:1） |
| 警告色角色（D19，批次 4a） | `onWarningDark` | Color | L1 | const | warning 面上的字/图标（深色）：深墨 #1A1A1A（压 #F0A030 8.10:1） |
| 警告色角色（D19，批次 4a） | `onWarning` | Color | L1 | 派生 | 派生：按明暗取 onWarningLight/Dark |
| — | `warningContainerLight` | Color | L1 | const | 警告容器底（浅色）：#FFF4D6 |
| — | `warningContainerDark` | Color | L1 | const | 警告容器底（深色）：#3D2A08 |
| — | `warningContainer` | Color | L1 | 派生 | 派生：按明暗取 warningContainerLight/Dark |
| — | `onWarningContainerLight` | Color | L1 | const | 警告容器上的字/图标（浅色）：#5C3B00（压 #FFF4D6 9.21:1） |
| — | `onWarningContainerDark` | Color | L1 | const | 警告容器上的字/图标（深色）：#FFE0A6（压 #3D2A08 10.74:1） |
| — | `onWarningContainer` | Color | L1 | 派生 | 派生：按明暗取 onWarningContainerLight/Dark |
| 遮罩与状态层（D19，批次 4a） | `scrim` | Color | L1 | const | 弹窗 / 弹层遮罩：黑色 45%（深浅同值），替换原 black26 / black87 |
| 遮罩与状态层（D19，批次 4a） | `stateFocusAlpha` | double | L1 | const | Material 原生控件的状态层（M3 latest 口径）—— **只给 Material 原生控件**； 玻璃… |
| 遮罩与状态层（D19，批次 4a） | `statePressedAlpha` | double | L1 | const | — |
| 遮罩与状态层（D19，批次 4a） | `stateDraggedAlpha` | double | L1 | const | — |
| 遮罩与状态层（D19，批次 4a） | `disabledContainerAlpha` | double | L1 | const | 禁用态容器底（onSurface @ 0.12）与内容（onSurface @ 0.38）：禁用态不考核对比度 |
| 遮罩与状态层（D19，批次 4a） | `disabledContentAlpha` | double | L1 | const | — |
| 遮罩与状态层（D19，批次 4a） | `disabledContainer` | Color | L1 | 派生 | 派生：onSurface@0.12 |
| 遮罩与状态层（D19，批次 4a） | `disabledContent` | Color | L1 | 派生 | 派生：onSurface@0.38 |
| 遮罩与状态层（D19，批次 4a） | `stateLayerFor` | Color | L1 | 派生 | 派生：Material 原生控件状态层（入参 ink+states） |
| — | `stateLayer` | Color | L1 | 派生 | 派生：取当前 onSurface 的 stateLayerFor |
| — | `noteMark` | Color | L1 | const | 「这天有备注」的格子角标（v0.14.14） |
| 统计图表（v0.13.17，v0.13.19 精修） | `chartOvertime` | Color | L1 | const | — |
| 统计图表（v0.13.17，v0.13.19 精修） | `chartLeave` | Color | L1 | const | — |
| 统计图表（v0.13.17，v0.13.19 精修） | `chartBlank` | Color | L1 | const | — |
| 统计图表（v0.13.17，v0.13.19 精修） | `chartUnscheduled` | Color | L1 | const | — |
| 统计图表（v0.13.17，v0.13.19 精修） | `chartRing` | double | L2 | const | 环形图的环宽 |
| 统计图表（v0.13.17，v0.13.19 精修） | `chartSegmentGap` | double | L2 | const | 环形图段与段之间**肉眼可见**的缝隙（逻辑 px） |
| 统计图表（v0.13.17，v0.13.19 精修） | `chartTrack` | Color | L1 | 派生 | 派生：onSurface@0.08 |
| 统计图表（v0.13.17，v0.13.19 精修） | `tabularFigures` | List<FontFeature> | L2 | const | 数字等宽：指标值、图例百分比、月工时在翻月 / 翻年时不会左右跳位 |
| 圆角 | `radiusHair` | double | L0 | const | 2dp 的「发丝圆角」：窗框、极小色块这类不该被当成卡片的东西 |
| 圆角 | `radiusS` | double | L0 | const | — |
| 圆角 | `radiusM` | double | L0 | const | — |
| 圆角 | `radiusL` | double | L0 | const | — |
| 圆角 | `radiusXL` | double | L0 | const | — |
| 圆角 | `pillOf` | BorderRadius | L0 | 派生 | 派生：胶囊圆角 = 高度一半 |
| 间距：两套刻度 | `spaceXs` | double | L0 | const | — |
| 间距：两套刻度 | `spaceSm` | double | L0 | const | — |
| 间距：两套刻度 | `spaceMd` | double | L0 | const | — |
| 间距：两套刻度 | `spaceLg` | double | L0 | const | — |
| 间距：两套刻度 | `spaceXl` | double | L0 | const | — |
| 间距：两套刻度 | `space2xl` | double | L0 | const | — |
| 间距：两套刻度 | `space3xl` | double | L0 | const | — |
| 间距：两套刻度 | `rhythmScale` | List<double> | L0 | const | 节奏档全集（7 档）：design_tokens_test._spacingOk 从这里派生， 不手写第二个真相（D… |
| 间距：两套刻度 | `gapHair` | double | L0 | const | — |
| 间距：两套刻度 | `padChipV` | double | L0 | const | — |
| 间距：两套刻度 | `gapIconText` | double | L0 | const | — |
| 间距：两套刻度 | `gapIconTextLg` | double | L0 | const | — |
| 玻璃模糊 sigma | `blurCard` | double | L2 | const | — |
| 玻璃模糊 sigma | `blurPanel` | double | L2 | const | — |
| 玻璃模糊 sigma | `navRefractSigma` | double | L2 | const | 底栏那枚玻璃胶囊的模糊半径（逻辑像素） |
| 排版：角色令牌 | `ringClock` | TextStyle | L0 | const | — |
| 排版：角色令牌 | `pageTitle` | TextStyle | L0 | const | — |
| 排版：角色令牌 | `bigNumber` | TextStyle | L0 | const | — |
| 排版：角色令牌 | `dialogTitle` | TextStyle | L0 | const | — |
| 排版：角色令牌 | `sectionTitle` | TextStyle | L0 | const | — |
| 排版：角色令牌 | `cellDate` | TextStyle | L0 | const | — |
| — | `cellDateSm` | TextStyle | L0 | const | 日历格子上「有班次」那套排布用的日期字号 |
| — | `cellShift` | TextStyle | L0 | const | 日历格子里班次胶囊的文字 |
| — | `titleStrong` | TextStyle | L0 | const | — |
| — | `labelStrong` | TextStyle | L0 | const | — |
| — | `rowPrimary` | TextStyle | L0 | const | — |
| — | `rowSecondary` | TextStyle | L0 | const | — |
| — | `labelSecondary` | TextStyle | L0 | const | — |
| — | `microStrong` | TextStyle | L0 | const | — |
| — | `microLabel` | TextStyle | L0 | const | — |
| — | `microText` | TextStyle | L0 | const | — |
| — | `tinyLabel` | TextStyle | L0 | const | — |
| — | `scaled` | TextStyle | L0 | 派生 | 派生：按比例缩放文字角色 |
| 图标尺寸：三档 | `iconSm` | double | L0 | const | — |
| 图标尺寸：三档 | `iconMd` | double | L0 | const | — |
| 图标尺寸：三档 | `iconLg` | double | L0 | const | — |
| 图标尺寸：三档 | `solidAccent` | Color | L1 | 派生 | 派生：白字实心面按需压深到 AA |
| — | `accentGradient` | LinearGradient | L1 | 派生 | 派生：solidAccent 主色渐变 |
| 真实饱和度：玻璃后面那层背景的处理 | `glassSaturation` | ColorFilter | L2 | final | 特征之一（除折射外） |
| 玻璃配方（统一，两档：glassTint 胶囊/按钮、glassSurface 卡片/面板） | `glassTint` | List<Color> | L2 | 派生 | 派生：玻璃胶囊/按钮 tint 两档 |
| 玻璃配方（统一，两档：glassTint 胶囊/按钮、glassSurface 卡片/面板） | `glassSurface` | List<Color> | L2 | 派生 | 派生：玻璃卡片/面板表面两档 |
| 玻璃配方（统一，两档：glassTint 胶囊/按钮、glassSurface 卡片/面板） | `glassBorder` | Color | L2 | 派生 | 派生：玻璃描边 |
| — | `glassTintEmphasis` | List<Color> | L2 | 派生 | 派生：GlassPill 强调档 |
| — | `glassBorderEmphasis` | Color | L2 | 派生 | 派生：GlassPill 强调档描边 |
| — | `glassChipTint` | List<Color> | L2 | 派生 | 派生：紧凑芯片 tint |
| — | `glassChipBorder` | Color | L2 | 派生 | 派生：紧凑芯片描边 |
| — | `glassChipShadow` | Color | L2 | 派生 | 派生：紧凑芯片阴影 |
| — | `glassChipInk` | Color | L1 | getter | 派生：实心主色芯片前景（白 0.98） |
| — | `glassRimProbe` | List<Color> | L2 | 派生 | 派生：探针边缘光配色 |
| — | `glassRimProbeWidth` | double | L2 | 派生 | 派生：探针边缘光宽度 |
| — | `navLensProtrude` | double | L2 | const | 探针：凸出的透镜探出胶囊多少（逻辑 px） |
| — | `glassHighlight` | List<Color> | L2 | 派生 | 派生：玻璃高光渐变 |
| — | `glassHighlightStop` | double | L2 | 派生 | 派生：玻璃高光停靠点 |
| — | `glassShadow` | BoxShadow | L2 | 派生 | 派生：玻璃浮起阴影（保留） |
| 文字明度：两档 | `inkMutedAlpha` | double | L1 | const | 次要文字的透明度 |
| 文字明度：两档 | `inkFaintAlpha` | double | L1 | const | 更淡那档的透明度 |
| 文字明度：两档 | `inkMuted` | Color | L1 | 派生 | 派生：onSurface@inkMutedAlpha |
| 文字明度：两档 | `inkFaint` | Color | L1 | 派生 | 派生：onSurface@inkFaintAlpha |
| 文字可读性 | `contrastRatio` | double | L1 | 派生 | 派生：WCAG 对比度 |
| 文字可读性 | `inkFor` | Color | L1 | 派生 | 派生：班次色当文字用调明度 |
| — | `onSolid` | Color | L1 | 派生 | 派生：实心面文字色白/黑取高者 |

### 1.2 `NavTokens`（`app/lib/core/nav_tokens.dart`）

| 令牌 | 类型 | 层 | 形态 | 用途 |
|---|---|---|---|---|
| `navFill` | List<Color> | L2 | 派生 | — |
| `navBorder` | Color | L2 | 派生 | 胶囊描边：亮色转深色细线勾勒轮廓（白底上白描边会隐身），暗色保持白描边 |
| `navForeground` | Color | L2 | 派生 | 胶囊滑块**选中项**的前景（图标与文字）—— 由**它压着的那块底**决定 |
| `navInactiveForeground` | Color | L2 | 派生 | 暗 0.72 / 亮 0.55，纳入 3:1（D19） |

### 1.3 `CapsuleEdgeTokens`（`app/lib/core/capsule_edge_tokens.dart`）

| 令牌 | 类型 | 层 | 形态 | 用途 |
|---|---|---|---|---|
| `capsuleEdgeShadowDepth` | double | L2 | const | — |
| `capsuleEdgeShadowWidth` | double | L2 | const | — |
| `capsuleEdgeShadowBlur` | double | L2 | const | — |
| `capsuleEdgeRimDepth` | double | L2 | const | — |
| `capsuleEdgeRimWidth` | double | L2 | const | — |
| `capsuleEdgeGlowWidth` | double | L2 | const | — |
| `capsuleEdgeGlowBlur` | double | L2 | const | — |
| `capsuleEdgeWarmDepth` | double | L2 | const | — |
| `capsuleEdgeCoolDepth` | double | L2 | const | — |
| `capsuleEdgeFringeWidth` | double | L2 | const | — |
| `capsuleEdgeRim` | List<Color> | L2 | 派生 | 主边光在竖直轴两端的白：上端（受光面）几乎纯白、下端收掉 |
| `capsuleEdgeShadow` | Color | L2 | 派生 | 厚度暗边（内圈那一道很淡的黑，压出「玻璃有厚度」） |
| `capsuleEdgeWarm` | Color | L2 | 派生 | 色散：暖端偏琥珀、冷端偏青 —— 玻璃边缘把不同波长折到不同位置 |
| `capsuleEdgeCool` | Color | L2 | 派生 | — |

### 1.4 `ChristmasPalette` 与 `kChristmas*`（`app/lib/core/seasonal_tokens.dart`）

`kChristmasFrost` / `kChristmasFestive` / `kChristmasPlayful` 三档调色板；`ChristmasPalette` 字段如下；顶层函数 `christmasPaletteFor` / `christmasSeasonOver`。

| 令牌 | 类型 | 层 | 形态 | 用途 |
|---|---|---|---|---|
| `bgLight` | Color | L2 | 字段 | 页面底色（浅色档） |
| `bgDark` | Color | L2 | 字段 | 页面底色（深色档） |
| `blobLight` | Color | L2 | 字段 | 流动光晕主色（浅） |
| `blobDark` | Color | L2 | 字段 | 流动光晕主色（深） |
| `blobAccentLight` | Color | L2 | 字段 | 流动光晕第二色（浅） |
| `blobAccentDark` | Color | L2 | 字段 | 流动光晕第二色（深） |
| `glassTintLight` | Color | L2 | 字段 | 玻璃卡片轻染色（浅） |
| `glassTintDark` | Color | L2 | 字段 | 玻璃卡片轻染色（深） |
| `rimLight` | Color | L2 | 字段 | 玻璃描边边缘光（浅） |
| `rimDark` | Color | L2 | 字段 | 玻璃描边边缘光（深） |
| `snowLight` | Color | L2 | 字段 | 光尘颜色（浅） |
| `snowDark` | Color | L2 | 字段 | 光尘颜色（深） |
| `snowAlpha` | double | L2 | 字段 | 光尘透明度（0 = 不画雪） |
| `accentLight` | Color | L2 | 字段 | 圣诞档强调色（浅） |
| `accentDark` | Color | L2 | 字段 | 圣诞档强调色（深） |
| `sceneText` | Color | L2 | 字段 | 场景卡文字色 |
| `berryLight` | Color | L2 | 字段 | 圣诞红（浅）只上挂件 |
| `berryDark` | Color | L2 | 字段 | 圣诞红（深）只上挂件 |
| `pineLight` | Color | L2 | 字段 | 松绿（浅）只上挂件 |
| `pineDark` | Color | L2 | 字段 | 松绿（深）只上挂件 |
| `kChristmasFrost` | ChristmasPalette | L2 | const | A · 极夜霜光（正式版默认） |
| `kChristmasFestive` | ChristmasPalette | L2 | const | B · 玻璃圣诞 |
| `kChristmasPlayful` | ChristmasPalette | L2 | const | C · 圣诞小物 |
| `christmasPaletteFor` | ChristmasPalette? | L2 | 派生 | 按 ChristmasLook 取调色板 |
| `christmasSeasonOver` | bool | L2 | 派生 | 圣诞季（12-01~01-06）之外为真 |

### 1.5 班次色盘（`app/lib/core/shift_palette.dart`）

| 令牌 | 类型 | 层 | 形态 | 用途 |
|---|---|---|---|---|
| `kShiftPalette` | List<int> | L1 | const | 16 颗预设（D11；16 颗不动） |
| `kShiftChipTintAlpha` | double | L1 | const | 班次胶囊淡染 0.14 |
| `kShiftChipStrokeAlpha` | double | L1 | const | 班次胶囊描边 0.45（判据压在描边上） |
| `kShiftCardAppLight` | int | L1 | const | 卡底：App 浅色 |
| `kShiftCardAppDark` | int | L1 | const | 卡底：App 深色 |
| `kShiftCardWidgetLight` | int | L1 | const | 卡底：小组件浅色 |
| `kShiftCardWidgetDark` | int | L1 | const | 卡底：小组件深色 |
| `kShiftCardSurfaces` | List<int> | L1 | const | 四处卡底，顺序与文件头一致 |
| `kShiftColorBar` | double | L1 | const | 16 颗 × 4 卡底描边对比度下界 1.3501 |
| `compoundOver` | int | L1 | 派生 | 按位合成前景压背景 |
| `shiftChipStrokeContrast` | double | L1 | 派生 | 描边与卡底对比度 |

### 1.6 布局（`app/lib/core/layout.dart`）

| 令牌 | 类型 | 层 | 形态 | 用途 |
|---|---|---|---|---|
| `kNavCapsuleInset` | double | L2 | const | 底栏下方列表底部留白 96 |
| `kFloatingActionInset` | double | L2 | const | 悬浮按钮/按钮条下方留白 160 |
| `kFloatingBarInset` | double | L2 | const | push 页底部按钮条留白 84 |
| `kFloatingSaveInset` | double | L2 | const | 编辑页保存胶囊留白 92 |
| `kNavCapsuleMaxWidth` | double | L2 | const | 底栏胶囊宽度上限 440 |
| `sanitizeSystemInsets` | MediaQueryData | L2 | 派生 | 把系统栏内边距收敛回合理区间 |
| `AppLayout` | class | L2 | 派生 | 布局分档（isNarrow/isShort/isWide/isWideLandscape） |
| `maxContentWidth` | double | L2 | const | 宽屏内容最大宽 720（AppLayout） |
| `of` | AppLayout | L2 | 派生 | 用可用区域判定分档（AppLayout.of） |

### 1.7 `AppColors`（`app/lib/core/theme/app_colors.dart`）

| 令牌 | 类型 | 层 | 形态 | 用途 |
|---|---|---|---|---|
| `primary` | Color | L0 | const | 默认主色（深蓝紫） |
| `sky` | Color | L0 | const | 主色候选 |
| `teal` | Color | L0 | const | 主色候选 |
| `orange` | Color | L0 | const | 主色候选 |
| `rose` | Color | L0 | const | 主色候选 |
| `accentPalette` | List<Color> | L0 | const | 主色候选列表 |
| `bgBlob` | Color | L0 | const | 响铃背景光斑色（FlowingBackground 用） |

> 旧名 `AppColors.shiftDay/shiftNight/shiftAfterNight/shiftRest` 已于批次 5 删除（见 §5 `removedTokens`）。

## 2. 新增语义色（D19，已落地批次 4a）

| 令牌 | 层 | 值 | 用途 | 配对 / 对比度 |
|---|---|---|---|---|
| `dangerSolid` | L1 派生 | `solidAccent(danger)` → #DB211C | 实心危险面（`GlassActionButton.danger` 渐变由它派生） | `onDanger` 白 ≥4.5（0.92 端压白 4.55） |
| `onDanger` | L1 派生 | `onSolid(dangerSolid)` → 白 | 危险实心面上的字/图标 | `dangerSolid` ≥4.5 |
| `dangerGradient` | L1 派生 | 浅 [1.0, 0.92] / 深 [0.85, 0.55]，由 `dangerSolid` 派生 | 危险按钮渐变 | 停靠点压白/bgDark ≥4.5 |
| `dangerInkLight` | L1 | 浅 #D9201C（4.66） | 浅底红字 / 红图标 | ≥4.5 |
| `dangerInkDark` | L1 | 暗 #E74743（4.61） | 浅底红字 / 红图标 | ≥4.5 |
| `dangerInk` | L1 | 按明暗取 dangerInkLight/Dark | 浅底红字 / 红图标（`GlassDeleteButton` 与 5 处前景） | ≥4.5 |
| `warningLight` | L1 | 亮 #B45309（4.65） | 提醒 / 非阻塞 | `onWarning` ≥4.5 |
| `warningDark` | L1 | 暗 #F0A030（8.37） | 提醒 / 非阻塞 | `onWarning` ≥4.5 |
| `warning` | L1 | 按明暗取 warningLight/Dark | 提醒 / 非阻塞 | `onWarning` ≥4.5 |
| `onWarningLight` | L1 | 亮白（5.02） | warning 面上的字/图标（分档） | ≥4.5 |
| `onWarningDark` | L1 | 暗 #1A1A1A（8.10） | warning 面上的字/图标（分档） | ≥4.5 |
| `onWarning` | L1 | 按明暗取 onWarningLight/Dark | warning 面上的字/图标 | ≥4.5 |
| `warningContainerLight` | L1 | 亮 #FFF4D6 | 警告容器底 | `onWarningContainer` |
| `warningContainerDark` | L1 | 暗 #3D2A08 | 警告容器底 | `onWarningContainer` |
| `warningContainer` | L1 | 按明暗取 warningContainerLight/Dark | 警告容器底 | `onWarningContainer` |
| `onWarningContainerLight` | L1 | 亮 #5C3B00（9.21） | 警告容器上的字 | ≥4.5 |
| `onWarningContainerDark` | L1 | 暗 #FFE0A6（10.74） | 警告容器上的字 | ≥4.5 |
| `onWarningContainer` | L1 | 按明暗取 onWarningContainerLight/Dark | 警告容器上的字 | ≥4.5 |
| `scrim` | L1 | `Color(0x73000000)` 黑色 45%（深浅同值） | 弹窗 / 弹层遮罩（替换 black26/black87） | 不适用 |
| `stateFocusAlpha` | L1 | 0.10（M3 latest，只给 Material 原生控件） | 交互状态层 | — |
| `statePressedAlpha` | L1 | 0.10 | 交互状态层 | — |
| `stateDraggedAlpha` | L1 | 0.16 | 交互状态层 | — |
| `stateLayerFor` | L1 | 派生：ink + states → 状态层色 | Material 原生控件状态层 | — |
| `stateLayer` | L1 | 派生：stateLayerFor(onSurface, states) | Material 原生控件状态层 | — |
| `disabledContainerAlpha` | L1 | 0.12 | 禁用态容器底 | 禁用不考核对比度 |
| `disabledContentAlpha` | L1 | 0.38 | 禁用态内容 | 禁用不考核对比度 |
| `disabledContainer` | L1 | 派生：onSurface@0.12 | 禁用态容器底 | 禁用不考核对比度 |
| `disabledContent` | L1 | 派生：onSurface@0.38 | 禁用态内容 | 禁用不考核对比度 |

未落地（**不登记为令牌**，见 `docs/decisions/ui-tech-debt.md` TD-03）：`outline` / `outlineVariant` / `focusRing`；
`FilledButton` / `ListTile` 状态层未接（TD-04）；alpha 字面量存量收编为棘轮（TD-05，`ui_literals_guard_test` 基线 Colors 70 / alpha 210）。

## 3. 新增尺寸 / 动效 / 图标令牌（D18–D21）

**拆分（E14）**：批次 2 已落地（2026-12-28）—— `AppMotion`（`app/lib/core/app_motion.dart`）拿走全部时长 / 曲线 / 弹簧 / 透镜常量，
`AppSizes`（`app/lib/core/app_sizes.dart`）拿尺寸 / 触达 / 描边；`design_tokens.dart` 793 → 706 行（批次 4b 后实测）。
`AppIcons`（`app/lib/core/app_icons.dart`）批次 3 已建（130 角色）。

### 3.1 `AppMotion`（`app/lib/core/app_motion.dart`）

| 令牌 | 类型 | 形态 | 值 / 用途 |
|---|---|---|---|
| `curveEnter` | Curve | const | 进场 / 展开 / 滑入的默认曲线（原 Curves.easeOutCubic，同值） |
| `curveExit` | Curve | const | 退场 / 收起曲线（原 Curves.easeInCubic，同值） |
| `curveOvershoot` | Curve | const | Q 弹过冲曲线（原 Curves.easeOutBack，同值） |
| `curveFade` | Curve | const | 淡入淡出曲线（原 Curves.easeOut，同值） |
| `curveStandard` | Curve | const | M3 标准曲线：常规过渡的默认缓动，只给新组件用（既有调用点保持原曲线） |
| `curveEmphasizedDecel` | Curve | const | M3 强调减速曲线：进场 / 展开的强调动作，只给新组件用 |
| `curveEmphasizedAccel` | Curve | const | M3 强调加速曲线：退场 / 收起的强调动作，只给新组件用 |
| `durFast` | Duration | const | — |
| `durMed` | Duration | const | — |
| `durSlow` | Duration | const | — |
| `durRingEnter` | Duration | const | 响铃界面的**入场动画**时长：一次性控制器（alarm_ringing_screen.dart 里 _enter.… |
| `durGlassIn` | Duration | const | 玻璃浮层的**入场 / 退场**时长（showGlassDialog / showGlassSheet 用） |
| `durGlassOut` | Duration | const | — |
| `durSceneLight` | Duration | const | 支持者圣诞卡上那扇暖窗的**一次性点亮**时长：进页面时从暗到亮，只跑一遍， 不循环、不呼吸 |
| `durCelebration` | Duration | const | 打开「圣诞外观」那一刻的**一次性过场**（烟花 + 「圣诞快乐」，v0.14.31）： 全屏 IgnorePoin… |
| `qSpring` | SpringDescription | const | — |
| `pressScale` | double | const | — |
| `pillGrow` | double | const | — |
| `lensLiftOmega` | double | const | 提起与落下用的是 **Apple 自己的数字**（UIKitCore 逆向出来的：Lift ζ=0.625 / re… |
| `lensLiftZeta` | double | const | — |
| `lensDropOmega` | double | const | — |
| `lensDropZeta` | double | const | — |
| `lensSlideOmega` | double | const | — |
| `lensSlideZeta` | double | const | — |
| `lensStretchOmega` | double | const | 形变强度那条弹簧 |
| `lensStretchZeta` | double | const | — |
| `lensIconPinch` | double | const | 图标的「被透镜边缘挤过去」有多少：横向压扁 / 纵向拉长各这么多（峰在边缘） |
| `lensIconPush` | double | const | 图标被朝远离透镜中心的方向推多少（逻辑 px，峰在边缘） |
| `lensIconRingSigma` | double | const | 边缘权重的高斯宽度（以「到透镜边缘的距离 ÷ 半宽」为单位） |
| `lensRingWidth` | double | const | 光谱环的线宽（与压在它上面的白芯） |
| `lensRingCoreWidth` | double | const | — |
| `lensHaloWidth` | double | const | **折射光晕**：同一条扫掠渐变，画得又宽又糊 |
| `lensHaloBlur` | double | const | — |
| `lensHaloInnerWidth` | double | const | — |
| `lensHaloInnerBlur` | double | const | — |
| `lensGlowWidth` | double | const | **外溢光晕**：画在裁剪**之外**那一层，往外也散一点 |
| `lensGlowBlur` | double | const | — |
| `lensLitOmega` | double | const | 彩边与光晕「**亮起来**」那条弹簧 |
| `lensLitZeta` | double | const | — |
| `lensUnlitOmega` | double | const | — |
| `lensUnlitZeta` | double | const | — |
| `lensRingFullSpeed` | double | const | 光谱环「一动就满」的速度阈值（px/s） |
| `lensMaxStep` | Duration | const | design_tokens_test 会扫 lib/core/glass/，而它扫的是**写法** （Duratio… |
| `lensLiftWidth` | double | const | 透镜按住时比静止宽多少（逻辑 px） |
| `lensVelocityRef` | double | const | 拖动时形状拉伸的**归一化速度**（px/s） |
| `lensStretch` | double | const | 形变：沿运动方向拉长多少、垂直方向压扁多少（比例） |
| `lensSquash` | double | const | — |
| `lensHoldDelay` | Duration | const | 按住多久才算「提起」 |
| `lensLiftRatio` | double | const | 透镜外扩 / 凸出相对胶囊高度的比例（10 ÷ 64） |
| `lensRimRefCapsuleH` | double | const | 光谱层（环 / 白芯 / 两层内晕 / 外溢）与浮起阴影的宽度，是照**这个高度的胶囊**量的 |
| `lensEdgeFade` | double | const | 「胶囊那条边被折进去」淡入所需的凸出量（逻辑 px） |
| `durSnackShort` | Duration | const | 无动作提示条的停留时长（2 秒：看一眼就够） |
| `durSnackLong` | Duration | const | 带动作（如「撤销」）提示条的停留时长（5 秒：留给手指够得着的工夫） |
| `durAmbientCycle` | Duration | const | 流动背景一个来回的循环周期（原 animated_background.dart 的 26 秒，同值） |

### 3.2 `AppSizes`（`app/lib/core/app_sizes.dart`）

| 令牌 | 类型 | 形态 | 值 / 用途 |
|---|---|---|---|
| `tapTargetMin` | double | const | 命中区下限（D15，48dp） |
| `fontScaleMax` | double | const | 字号总倍率上限（D13）：min(1.5, 系统字号倍率 × App 字号档) |
| `iconXl` | double | const | 大图标（空态 / 大图，48dp）：收编 4 处 iconLg * 2，批次 3 换用 |
| `sizePillCompact` | double | const | 紧凑入口胶囊高度（分组标题旁、列表行 trailing 的 GlassPill，36dp） |
| `sizePill` | double | const | GlassPill 默认高度（顶栏年月 / 动作入口，40dp） |
| `sizePillTall` | double | const | 高胶囊高度（日期选择器标题、步进钮、统计期间条，44dp） |
| `sizeSegment` | double | const | GlassSegment 默认高度（44dp；批次 4b 三个特例 38/34/40 已并回默认） |
| `sizeButton` | double | const | GlassButton 默认高度（主操作按钮，56dp） |
| `sizeButtonCompact` | double | const | 紧凑按钮高度（编辑页保存胶囊，48dp） |
| `sizeActionBar` | double | const | 页面底部操作条高度（闹钟 / 排班管理 / 待办，56dp） |
| `sizeNavCapsule` | double | const | 底栏胶囊高度（常规屏，64dp） |
| `sizeNavCapsuleShort` | double | const | 底栏胶囊高度（短屏，52dp） |
| `dialogMaxWidth` | double | const | 弹窗最大宽度（420dp） |
| `strokeHair` | double | const | 发丝描边宽度（1dp） |
| `strokeThick` | double | const | 粗描边宽度（2dp） |

### 3.3 `AppIcons`（`app/lib/core/app_icons.dart`，130 角色）

图标语义名册（D18）：产品层只写 `AppIcons.<角色>`；角色名按用途、全 `static const IconData`、默认 `_outlined` 一代。

| 分节 | 令牌 | 类型 | 形态 | 用途 |
|---|---|---|---|---|
| 导航与通用动作 | `chevronPrevious` | IconData | const | 返回上一月 / 上一页 |
| 导航与通用动作 | `chevronNext` | IconData | const | 进入下一层 / 下一月 |
| 导航与通用动作 | `arrowForward` | IconData | const | 向导下一步 / 继续 |
| 导航与通用动作 | `expandMore` | IconData | const | 展开（Material 无后缀默认形态，保留不换） |
| 导航与通用动作 | `expandLess` | IconData | const | 收起（Material 无后缀默认形态，保留不换） |
| 导航与通用动作 | `sectionExpand` | IconData | const | 折叠段展开（编辑页「班组设置」可折叠标题） |
| 导航与通用动作 | `sectionCollapse` | IconData | const | 折叠段收起（编辑页「班组设置」可折叠标题） |
| 导航与通用动作 | `archiveExpanded` | IconData | const | 归档区展开（Material 无后缀默认形态，保留不换） |
| 导航与通用动作 | `archiveCollapsed` | IconData | const | 归档区收起（Material 无后缀默认形态，保留不换） |
| 导航与通用动作 | `chevronUp` | IconData | const | 上移一行 / 响铃页「上滑关闭」提示箭头 |
| — | `chevronDown` | IconData | const | 下移一行 |
| — | `add` | IconData | const | 添加 / 加号 |
| — | `addCircle` | IconData | const | 添加一项（圆圈加号） |
| — | `remove` | IconData | const | 移除 / 减号 |
| — | `removeCircle` | IconData | const | 移除一项（圆圈减号） |
| — | `confirm` | IconData | const | 保存 / 确认（对勾） |
| — | `selected` | IconData | const | 选中 / 已选标记（Material 无后缀默认形态，保留不换） |
| — | `close` | IconData | const | 关闭弹窗 / 清空颜色或日期 |
| — | `clear` | IconData | const | 清空输入框 / 清除覆盖（Material 无后缀默认形态，保留不换） |
| — | `unselected` | IconData | const | 未选中的单选项（空心圆） |
| — | `search` | IconData | const | 搜索 |
| — | `refresh` | IconData | const | 刷新 / 重试 |
| — | `restart` | IconData | const | 恢复默认 / 重置 |
| — | `reset` | IconData | const | 重置为出厂 / 恢复默认（提示条） |
| — | `clearReset` | IconData | const | 清空重置（危险动作入口） |
| — | `delete` | IconData | const | 删除 |
| — | `copy` | IconData | const | 复制 |
| — | `copyAll` | IconData | const | 复制全部 |
| — | `contentCopy` | IconData | const | 复制日志内容 |
| — | `edit` | IconData | const | 编辑 |
| — | `editNote` | IconData | const | 编辑备注 / 文本 |
| — | `editCalendar` | IconData | const | 编辑排班 / 日历 |
| — | `settings` | IconData | const | 设置 |
| — | `tune` | IconData | const | 调整 / 自定义（排班管理、工资覆盖、自定义模板） |
| — | `swap` | IconData | const | 换一换 / 切换模板 / 调整 |
| — | `download` | IconData | const | 下载 / 导出 |
| — | `backupExport` | IconData | const | 导出备份 |
| — | `backup` | IconData | const | 备份 |
| — | `backupRestore` | IconData | const | 导入备份 / 恢复备份 |
| — | `openExternal` | IconData | const | 打开外部页面 |
| — | `folderOpen` | IconData | const | 打开文件夹 / 选择本地铃声文件 |
| — | `numberedList` | IconData | const | 编号列表（段序） |
| — | `touch` | IconData | const | 手指点按（引导：按天改班） |
| 状态与提示 | `success` | IconData | const | 成功 / 已完成 |
| 状态与提示 | `error` | IconData | const | 错误 / 失败 |
| 状态与提示 | `info` | IconData | const | 信息 / 说明 |
| 状态与提示 | `help` | IconData | const | 帮助 |
| 状态与提示 | `tip` | IconData | const | 小提示 / 建议 |
| 状态与提示 | `syncProblem` | IconData | const | 同步失败 |
| 勾选 / 单选控件 | `checkBoxChecked` | IconData | const | 复选框：已勾选 |
| 勾选 / 单选控件 | `checkBoxUnchecked` | IconData | const | 复选框：未勾选 |
| 勾选 / 单选控件 | `radioChecked` | IconData | const | 单选框：已选中 |
| 勾选 / 单选控件 | `radioUnchecked` | IconData | const | 单选框：未选中 |
| 日历 / 排班 / 待办 | `calendar` | IconData | const | 日历 / 排班方案 |
| 日历 / 排班 / 待办 | `monthView` | IconData | const | 按月视图 |
| 日历 / 排班 / 待办 | `dateRange` | IconData | const | 日期区间 |
| 日历 / 排班 / 待办 | `today` | IconData | const | 今天 |
| 日历 / 排班 / 待办 | `cycleStart` | IconData | const | 日期事件（周期起始日） |
| 日历 / 排班 / 待办 | `todo` | IconData | const | 待办 / 记录 |
| 日历 / 排班 / 待办 | `rest` | IconData | const | 休息日 / 请假 |
| 日历 / 排班 / 待办 | `schedule` | IconData | const | 班次时长 / 排程 |
| 日历 / 排班 / 待办 | `time` | IconData | const | 时间 / 时长 |
| 日历 / 排班 / 待办 | `repeat` | IconData | const | 周期 / 重复 |
| — | `saveAsTemplate` | IconData | const | 存为模板 |
| — | `templateSaved` | IconData | const | 模板已保存（提示条） |
| — | `manualShift` | IconData | const | 手动排班（加一个班） |
| — | `holiday` | IconData | const | 法定节假日 / 庆祝 |
| — | `nightShift` | IconData | const | 夜班 |
| 闹钟 / 铃声 | `alarm` | IconData | const | 闹钟（导航与入口） |
| 闹钟 / 铃声 | `alarmOn` | IconData | const | 精准闹钟可用 / 下一次响铃 |
| 闹钟 / 铃声 | `alarmOff` | IconData | const | 精准闹钟不可用 |
| 闹钟 / 铃声 | `snooze` | IconData | const | 稍后提醒 |
| 闹钟 / 铃声 | `testAlarm` | IconData | const | 测试闹钟 |
| 闹钟 / 铃声 | `ringtone` | IconData | const | 铃声 / 音乐 |
| 闹钟 / 铃声 | `volumeUp` | IconData | const | 音量 |
| 闹钟 / 铃声 | `vibrate` | IconData | const | 仅震动 |
| 闹钟 / 铃声 | `playPreview` | IconData | const | 预览铃声 |
| 权限 / 外观 / 小组件 | `permissionSummary` | IconData | const | 权限总览 |
| 权限 / 外观 / 小组件 | `shield` | IconData | const | 权限 / 安全 |
| 权限 / 外观 / 小组件 | `overlayWindow` | IconData | const | 显示悬浮窗 |
| 权限 / 外观 / 小组件 | `fullScreen` | IconData | const | 全屏通知 |
| 权限 / 外观 / 小组件 | `lockScreen` | IconData | const | 锁屏显示 |
| 权限 / 外观 / 小组件 | `autoStart` | IconData | const | 自启动 |
| 权限 / 外观 / 小组件 | `batterySaver` | IconData | const | 电池优化 / 省电 |
| 权限 / 外观 / 小组件 | `sleep` | IconData | const | 睡眠模式 |
| 权限 / 外观 / 小组件 | `startupSpeed` | IconData | const | 启动加速 |
| 权限 / 外观 / 小组件 | `notificationsOn` | IconData | const | 通知已开 |
| — | `notificationsOff` | IconData | const | 通知已关 |
| — | `palette` | IconData | const | 外观 / 主题配色 |
| — | `widgets` | IconData | const | 桌面小组件 |
| — | `systemUpdate` | IconData | const | 系统更新 / 检查更新 |
| — | `christmasTree` | IconData | const | 圣诞外观入口（圣诞树） |
| — | `christmasTreeSolid` | IconData | const | 圣诞外观已开启徽标（实心树，Material 无后缀默认形态，保留不换） |
| — | `snowflake` | IconData | const | 雪花（非圣诞档的季节图标） |
| — | `layers` | IconData | const | 支持者功能 / 图层 |
| — | `premium` | IconData | const | 已解锁的支持者权益 |
| — | `lock` | IconData | const | 锁定 / 未解锁 |
| — | `unlocked` | IconData | const | 解锁 / 已付费 |
| — | `favorite` | IconData | const | 喜欢 / 赞助 |
| — | `support` | IconData | const | 请我喝杯奶茶 |
| — | `mail` | IconData | const | 信笺 / 支持者页标题 |
| — | `qrCode` | IconData | const | 二维码 |
| 我的 / 关于 / 日志 | `person` | IconData | const | 个人 / 我的页 |
| 我的 / 关于 / 日志 | `log` | IconData | const | 运行日志 |
| 我的 / 关于 / 日志 | `changelog` | IconData | const | 更新日志 |
| 我的 / 关于 / 日志 | `license` | IconData | const | 开源许可 |
| 我的 / 关于 / 日志 | `website` | IconData | const | 官网 |
| 我的 / 关于 / 日志 | `repository` | IconData | const | 源码仓库 |
| 我的 / 关于 / 日志 | `bugReport` | IconData | const | 问题反馈 |
| 我的 / 关于 / 日志 | `community` | IconData | const | 社区讨论（酷安） |
| 我的 / 关于 / 日志 | `xiaohongshu` | IconData | const | 小红书 |
| 统计 | `percent` | IconData | const | 构成占比（百分号） |
| 统计 | `donut` | IconData | const | 明细占比（环形图） |
| 统计 | `barChart` | IconData | const | 月度工时（柱状图） |
| 统计 | `chartPie` | IconData | const | 饼图（统计入口） |
| 统计 | `insights` | IconData | const | 统计事实 / 洞察 |
| 统计 | `work` | IconData | const | 上班天数 |
| 统计 | `weekend` | IconData | const | 休息天数 / 周末 |
| 统计 | `overtimeSummary` | IconData | const | 加班时长（统计卡片，Material 无后缀默认形态，保留不换） |
| 统计 | `overtime` | IconData | const | 加班（补班动作，_outlined 一代） |
| 统计 | `trendUp` | IconData | const | 最长连续上班 |
| — | `trendDown` | IconData | const | 最长连续休息 |
| 工资 | `receipt` | IconData | const | 工资 / 工资条 |
| 工资 | `wallet` | IconData | const | 工资钱包 |
| 工资 | `payments` | IconData | const | 工资说明 |
| 工资 | `pieceWork` | IconData | const | 计件 |
| 工资 | `calculate` | IconData | const | 反推计算 |
| 工资 | `factCheck` | IconData | const | 核对 / 解析 |
| 工资 | `sparkle` | IconData | const | AI 助手 / 模板向导（星芒） |
| 工资 | `brief` | IconData | const | 提交工资资料 |

## 4. 命名规则（D22）

1. 颜色角色 `^(on)?[a-z][A-Za-z]*(Container)?$`；状态 `state(Hover|Focus|Pressed|Dragged|Selected)` / `disabled(Container|Content)`；图表 `chart[A-Z].*`；既有前缀 `icon*/space*/gap*/pad*/radius*/dur*/ink*Alpha` 与 17 个 TextStyle 白名单。
2. 禁值名（`blue500` / `red` / `white`）与按尺寸命名的字号；新名不缩写（写 `background` 不写 `bg`；旧名不改）。
3. 派生函数（`pillOf` / `solidAccent` / `onSolid` / `inkFor` / `contrastRatio` / `scaled` / `glass*`）在表里标「派生」，写清输入输出与为什么不是常量。
4. 别名而非改名：旧字段不动；同值新角色用 const 别名，明暗两值或派生值做成 context 函数。
5. 新令牌必须带一句用途注释。
6. 守卫实现：`app/test/token_registry_guard_test.dart` 以「既有名字白名单（当前全量名字快照）」放行旧名，白名单外的新名必须命中上述规则之一；豁免必须具名。

## 5. 改名 / 删除登记 `removedTokens`

| 旧名 | 处置 | 状态 |
|---|---|---|
| `AppColors.shiftDay` / `AppColors.shiftNight` / `AppColors.shiftAfterNight` / `AppColors.shiftRest` | 删（与 `kShiftPalette` 重复，0 引用） | 已删（批次 5） |
| `AppTokens.inkMutedLight` | 删（0 引用） | 已删（批次 5） |
| `AppTokens.inkMutedDark` | 保留（响铃页固定深底角色，3 处引用；不强行换 `inkMuted(context)` 改观感） | 保留（批次 5） |
| `AppTokens.glassShadow` | 保留（`glass.dart:156`、`glass_snackbar.dart:97` 在用；阴影阶梯 `elev*` 未落地 → 技术债 TD-01） | 保留（批次 5） |
| `_outline` / `_rounded` 图标名 | → `_outlined` 一代 + `AppIcons.<角色>` | 已落地（批次 3） |

> 守卫口径：`已删` → 该名不得再出现在源码令牌类中；`保留` / `已别名` → 该名必须在源码中存在且登记表有记录。
