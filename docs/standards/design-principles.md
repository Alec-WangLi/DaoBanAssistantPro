# 设计理念 · 规范层（D1–D17）

> **应然**：动任何 UI / 视觉 / 动效 / 玻璃 / 触觉之前先读本文件。每条只写「现在必须怎么做」，
> 不写「当时为什么改」——那在 `docs/decisions/ui-rules.md`、`docs/decisions/glass.md` 与
> `docs/changelog/`（要查历史才去，别当必读）。
>
> 每条五段：**原则 → 落到哪 → 谁守门 → 例外与豁免 → 反模式**。
> 「谁守门」的三种强度（机器拦 / 半机器 / 自守）与全局矩阵见 `README.md` §2、§4。
> 标 **自守** 的，机器不拦、只有你在守——那是漂移高发点，别当"可选的优化"放掉。

## 总纲

**简洁 + 液态玻璃（磨砂模糊）+ Q弹动画。** 界面靠「层级、玻璃质感、动效」说话，
不堆颜色、不堆装饰。一切可调值收敛进 `app/lib/core/design_tokens.dart`（唯一来源），
界面层只写角色名、不写字面量。

一句话验收：**把这一屏的令牌、层级、玻璃档、动效全部按本文件走一遍，剩下的问题只能是"设计取舍"，
不可能是"实现跑偏"。**

## 原则

### D1. 令牌是唯一来源，界面层不写字面量
- **原则**：颜色/圆角/间距/模糊/时长/弹簧/排版/图标尺寸一律引用 `AppTokens`（拆分后的 `AppSizes`/`AppMotion`/`AppIcons` 见 D22）；排版走角色令牌，不写 `fontSize:`/`fontWeight:`。间距只认 7 节奏档 `{4,8,12,16,20,24,32}`（`rhythmScale`），光学 4 档必须写令牌、不进允许集，`0` 不放行（已落地，批次 2）。
- **落到哪**：`core/design_tokens.dart`；班次色只在 `core/shift_palette.dart`；登记表 `docs/decisions/ui-tokens-registry.md`。
- **谁守门**：`test/design_tokens_test.dart` 扫四目录（2 配色文件豁免），7 条规则（fontSize 数字、onSurface alpha、FontWeight、circular 数字、Duration(ms)、Color(0x、AppTokens.font[A-Z]）——**半机器**；批次 2 扩扫 `EdgeInsetsDirectional`/`spacing:`/`SizedBox.square`/`SizedBox.fromSize`/`BorderSide(width:)`。
- **例外与豁免**：`// design-tokens-ignore: <理由>`（同行或紧邻上一行，理由必填）；**主字面量规则零豁免**；存量计数基线只减不增 + 逐行 allowlist，不整文件豁免（D16）。扫描网外：`lib/core` 顶层、`lib/domain`、`lib/data`、`lib/state`；三元 fontWeight、`Offset(`/`Positioned(`/`letterSpacing:` 不扫；`Duration(seconds:)` 见 `ui_literals_guard_test`；节奏档集合只管间距。`AppColors` 保留 7 成员（TD-07），班次色 4 颗已删。
- **反模式**：为「差一点」新起 off-grid 常量或内联数字；把光学档当栅格外的合法裸数。

### D2. 层级只靠字号、字重、明度
- **原则**：强弱只用字号/字重/明度，不堆颜色；图标默认墨色与正文同源（`iconTheme.color = onSurface`；实心主色面上显式写白，D3）；界面层禁 `withValues(alpha: 数字)`，alpha 全部收进 alpha 令牌（D19）。
- **落到哪**：`AppTokens` 角色令牌 + `inkMuted`(0.62) / `inkFaint`(0.35) 及 context 形态；`core/theme/app_theme.dart` 两档 `iconTheme`；alpha 令牌见 D19。
- **谁守门**：`design_tokens_test`（字号/字重归 D1；禁 alpha 字面量）**半机器**；`theme_icon_ink_test` 钉两档 iconTheme 与「关于」页；`navInactiveForeground` 3:1 由 `color_contrast_pairs_test` 守。
- **例外与豁免**：`core/nav_tokens.dart` 的 `navInactiveForeground`（暗 0.72 / 亮 0.55）与 `design_tokens.dart` 内 alpha 在扫描网外；新增明度档先入 `AppTokens`。现存 alpha 字面量收编为棘轮（TD-05）。
- **反模式**：给次要文字另调 0.45/0.5/0.55（曾收敛成 0.62）；只给 `iconTheme` 写 size（深色下图标变黑，v0.13.23 前 115 处）。

### D3. 白字压实心主色面，按需压深到「刚好过 AA」
- **原则**：白字/白图标压实心主色时，只把不够的主色压到刚过 AA（目标 4.52，测试判 4.5，0.02 是浮点余量）；危险红不走这条，见 D19 `dangerSolid`/`onDanger`/`dangerInk`。
- **落到哪**：`AppTokens.solidAccent`（HSL 逐档 −0.004 压到刚过线）+ `navForeground`/`onSolid`。
- **谁守门**：`design_tokens_test`（4.5 判）+ `glass_segment_ink_test` / `recurring_month_grid_ink_test`（渲真件读字色）+ `solid_accent_guard_test`（调用点扫描）——**半机器**；盲区：填色存局部变量、`LinearGradient` 停靠点、`TextStyle.color`。
- **例外与豁免**：自定义实心面写白字必须先算对比度再落字色。
- **反模式**：一律「明度 ×0.62」不问深浅（v0.11.21 默认蓝 5.26→11.35）；给浅色档取近黑字色。

### D4. 玻璃配方两档；省电档结构、布局、交互一字不变
- **原文已搬**（2026-12-28）：`docs/decisions/glass.md` 末尾；守门见 `README.md` §4。

### D5. 液态档判据只许定义处 + 6 个文件；静止玻璃面不加
- **原文已搬**（2026-12-28）：`docs/decisions/glass.md` 末尾；守门见 `README.md` §4。

### D6. 触觉三档、挂动作不挂按压、共享组件不重复震
- **原文已搬**（2026-12-28）：`docs/decisions/ui-rules.md` 末尾；守门见 `README.md` §4。

### D7. 可编辑暗示只用三种视觉语言
- **原文已搬**（2026-12-28）：`docs/decisions/ui-rules.md` 末尾；守门见 `README.md` §4。

### D8. 新界面必须进视觉工装屏单
- **原文已搬**（2026-12-28）：`docs/decisions/ui-rules.md` 末尾；守门见 `README.md` §4。

### D9. 弹簧两条方向分开，离散格式上调
- **原文已搬**（2026-12-28）：`docs/decisions/glass.md` 末尾；守门见 `README.md` §4。

### D10. 玻璃不能采样玻璃；着色器 uniform 0 不是你的
- **原文已搬**（2026-12-28）：`docs/decisions/glass.md` 末尾；守门见 `README.md` §4。

### D11. 班次色可读性 = 描边对比度，不是色块本身
- **原文已搬**（2026-12-28）：`docs/decisions/schedule.md` 末尾；守门见 `README.md` §4。

### D12. 正文禁截断；单行溢出只许 ellipsis
- **原文已搬**（2026-12-28）：`docs/decisions/ui-rules.md` 末尾；守门见 `README.md` §4。

### D13. 字号 = min(1.5, 系统字号 × App 档)
- **原则（已落地 4b）**：`min(1.5, 系统倍率 × App 档)`，档 0.9/1.0/1.1/1.2，不设下限；图标同比例（`applyTextScaling`）；`gapIconText` 不随缩放；最坏 320×最大字号由 D12 矩阵兜。
- **落到哪**：`app_sizes.dart` `fontScaleMax`、`app_settings.dart` `effectiveScale`、`app.dart` builder（`textScalerOf(14)/14`）、`visual_harness.dart`。
- **谁守门**：`test/app_font_size_test.dart` + `app_icon_test`（1.0→20、1.5→30）——**机器拦**。
- **例外与豁免**：小组件（RemoteViews）由原生侧定字号；底栏每格 `FittedBox` 兜 1.5× 溢出。
- **反模式**：某处自己乘 `fontSize.scale` 绕开公式；总倍率无上限。

### D14. 24 小时制写死，`1440` 显示 `24:00`
- **原文已搬**（2026-12-28）：`docs/decisions/ui-rules.md` 末尾；守门见 `README.md` §4。

### D15. 命中区 48dp，视觉尺寸与命中区分离
- **原则**：可点元素有效命中区 ≥ 48×48dp（旧值 44 作废）；视觉可比 48 小（`HitTarget` 不占布局扩命中，整行 `minHeight` 撑），不许为命中区放大视觉或撑高布局，不许命中区重叠。
- **落到哪（已落地 4b）**：`tapTargetMin 48`；`hit_target.dart`（RenderProxyBox：尺寸=child、命中扩 48，`semanticBounds`=命中矩形并合并子语义）套在 `glass_choice_chip.dart`（32）、`glass_pill.dart` 可点入口（含 `glass_step_button.dart`，36/40/44）、`glass_segment.dart` 两档（44）、`glass_action_button.dart`（small 档 44）；`salary_widgets.dart` / `stats_screen.dart` 法卡行 `minHeight` 48；原生整月卡 44 仍待办。
- **谁守门**：`test/hit_target_48_test.dart`（命中区 + 语义 rect ≥48）+ `glass_pill_height_test` + `widget_beauty_a11y_guard_test`——**半机器**（新调用点不在名单）。
- **例外与豁免**：整行可点列表行（命中区=行高）与全宽拖拽区不必额外撑。
- **反模式**：给 28dp 圆点直接挂 `GestureDetector`。

### D16. 豁免必须具名可查（元规矩）
- **原文已搬**（2026-12-28）：`docs/decisions/ui-rules.md` 末尾；守门见 `README.md` §4。

### D17. 弹层只走三个入口；破坏性动作红 + 具名确认
- **原则**：弹层只走 `showGlassDialog`/`showGlassSnack`/`showGlassSheet`；删除/清空/覆盖用 `danger` 变体（红），确认文案写明问句 + 后果 + 不可撤销；危险红用 D19 的 `dangerSolid`/`onDanger`/`dangerInk`。
- **落到哪**：`core/widgets/glass_dialog.dart`（三入口，调用点数以矩阵/测试为准）；`core/l10n.dart` 的 `confirm*`/`delete*`；`core/widgets/glass_action_button.dart` 的 `danger` 渐变已由 `dangerSolid` 派生（批次 4a）。
- **谁守门**：**半机器**：`glass_overlay_guard_test`（裸 `showDialog`/`showModalBottomSheet` 0 处 + 自证）；红色与对比度由 `color_contrast_pairs_test`（批次 4a 落地）守。
- **例外与豁免**：系统级弹层（权限说明、`showDatePicker` 类）不在此内。
- **反模式**：靠注释记数（`glass_action_button.dart:50` 曾自称"全 app 四处"——E15 不许裸写计数）。

