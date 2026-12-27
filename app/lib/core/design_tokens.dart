// app/lib/core/design_tokens.dart
import 'package:flutter/material.dart';

import 'seasonal_tokens.dart';

export 'seasonal_tokens.dart'
    show ChristmasLook, ChristmasPalette, christmasSeasonOver;

/// 设计令牌单一事实来源。所有组件的颜色/圆角/间距/动效/玻璃配方/排版一律引用这里，
/// 禁止在 feature 层内联 magic number。
class AppTokens {
  AppTokens._();

  // ── 圣诞外观（支持者专属，v0.14.16） ──
  //
  // 当前生效的档位。**唯一的写入点**是 `AppSettingsNotifier`（开/关设置时）
  // 与视觉工装（横向对比三档时）；其余地方只读。`app.dart` 订阅
  // `christmasTheme` 让整棵树在切换时重建，所以静态值改了也会立刻反映到画面。
  static ChristmasLook christmasLook = ChristmasLook.off;

  /// 正式版启用哪一档。A · 极夜霜光（用户 2026-12-13 拍板）。
  static const ChristmasLook christmasDefaultLook = ChristmasLook.frost;

  static ChristmasPalette? get christmasPalette =>
      christmasPaletteFor(christmasLook);

  /// 把一档轻染混进玻璃色：只动 RGB，**保留原来的 alpha**。
  ///
  /// 玻璃的两档结构（blurOn 时更透 / 省电档更实）由 alpha 表达，混色时
  /// 一旦把 alpha 也插值了，省电档的「更实」就悄悄变淡 —— 那是 D4 的红线。
  static Color _seasonalTint(Color base, Color tint, double amount) =>
      Color.lerp(base, tint.withValues(alpha: base.a), amount)!;

  // ── 颜色：中性背景 + 文字（明/暗各一套） ──
  static const Color bgLight = Color(0xFFF5F6FA);
  static const Color bgDark = Color(0xFF0B0B10);
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color surfaceDark = Color(0xFF16161E);
  static const Color inkLight = Color(0xFF111118);
  static const Color inkDark = Color(0xFFF2F2F7);
  static const Color inkMutedLight = Color(0xFF6E6E82);
  static const Color inkMutedDark = Color(0xFF9A9AB0);

  // ── 语义色 ──
  static const Color danger = Color(0xFFE53935);
  static const Color success = Color(0xFF4ADE80);
  static const Color holiday = Color(0xFFE53935);

  // ── 危险色角色（D19，批次 4a） ──
  //
  // `danger` 是色相原料；压在白底上的字/图标或白字压红底都要走下面三件：
  //   - `dangerSolid(danger)`：实心危险面（白字压其上 ≥4.5:1，按 0.92 端压白口径算）；
  //   - `onDanger(solid)`：实心危险面上的字/图标（白/深自动取高者）；
  //   - `dangerInk(context)`：浅底红字 / 红图标（明暗各一颗，压页面底与卡片均 ≥4.5:1）。
  /// 实心危险面的主色：把 [danger] 压深到白字刚好过 AA（与 [solidAccent] 同一口径）。
  static Color dangerSolid(Color accent) => solidAccent(accent);

  /// 危险实心面上的字 / 图标色（白 / 深自动取高者，照 [onSolid]）。
  static Color onDanger(Color dangerSurface) => onSolid(dangerSurface);

  /// 危险实心面渐变（`GlassActionButton.danger` 用）：由 [dangerSolid] 派生。
  ///
  /// 浅色档 [1.0, 0.92]、深色档 [0.85, 0.55] —— 每个停靠点叠在最坏底色
  /// （浅色白 / 深色 `bgDark`）上白字都 ≥4.5:1（实测见 `color_contrast_pairs_test`）。
  /// 旧浅色 [0.92, 0.70] 的 0.70 端压白只有 3.30:1，是 D19 反模式的原样。
  static LinearGradient dangerGradient({required bool isDark}) {
    final solid = dangerSolid(danger);
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: isDark
          ? [solid.withValues(alpha: 0.85), solid.withValues(alpha: 0.55)]
          : [solid, solid.withValues(alpha: 0.92)],
    );
  }

  /// 危险红作文字/图标色（浅底）：浅色 #D9201C（压 `bgLight` 4.66:1）。
  static const Color dangerInkLight = Color(0xFFD9201C);

  /// 危险红作文字/图标色（深底）：深色 #E74743（压 `surfaceDark` 4.61:1）。
  static const Color dangerInkDark = Color(0xFFE74743);

  /// 浅底红字 / 红图标：按主题明暗取 [dangerInkLight] / [dangerInkDark]。
  static Color dangerInk(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? dangerInkDark
          : dangerInkLight;

  // ── 警告色角色（D19，批次 4a） ──
  //
  // 提醒 / 非阻塞语义：明暗各一颗，压页面底与卡片均 ≥4.5:1。注意 `onWarning`
  // 不是一颗固定色：浅色档 `warning` 是深琥珀，白字 5.02:1；深色档 `warning`
  // 是亮琥珀，深墨字 8.10:1（白字只有 2.15:1，不可用）。
  /// 警告色（浅色）：#B45309（压 `bgLight` 4.65:1）。
  static const Color warningLight = Color(0xFFB45309);

  /// 警告色（深色）：#F0A030（压 `surfaceDark` 8.37:1）。
  static const Color warningDark = Color(0xFFF0A030);

  /// 警告色（提醒 / 非阻塞语义，按主题明暗取值）。
  static Color warning(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? warningDark
          : warningLight;

  /// `warning` 面上的字/图标（浅色）：白（压 #B45309 5.02:1）。
  static const Color onWarningLight = Color(0xFFFFFFFF);

  /// `warning` 面上的字/图标（深色）：深墨 #1A1A1A（压 #F0A030 8.10:1）。
  static const Color onWarningDark = Color(0xFF1A1A1A);

  /// `warning` 面上的字/图标，按主题明暗取值。
  static Color onWarning(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? onWarningDark
          : onWarningLight;

  /// 警告容器底（浅色）：#FFF4D6。
  static const Color warningContainerLight = Color(0xFFFFF4D6);

  /// 警告容器底（深色）：#3D2A08。
  static const Color warningContainerDark = Color(0xFF3D2A08);

  /// 警告容器底，按主题明暗取值。
  static Color warningContainer(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? warningContainerDark
          : warningContainerLight;

  /// 警告容器上的字/图标（浅色）：#5C3B00（压 #FFF4D6 9.21:1）。
  static const Color onWarningContainerLight = Color(0xFF5C3B00);

  /// 警告容器上的字/图标（深色）：#FFE0A6（压 #3D2A08 10.74:1）。
  static const Color onWarningContainerDark = Color(0xFFFFE0A6);

  /// 警告容器上的字/图标，按主题明暗取值。
  static Color onWarningContainer(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? onWarningContainerDark
          : onWarningContainerLight;

  // ── 遮罩与状态层（D19，批次 4a） ──
  /// 弹窗 / 弹层遮罩：黑色 45%（深浅同值），替换原 `black26` / `black87`。
  static const Color scrim = Color(0x73000000);

  /// Material 原生控件的状态层（M3 latest 口径）—— **只给 Material 原生控件**；
  /// 玻璃件按下走 `pressScale` + 触觉、不叠底色（D19）。
  static const double stateFocusAlpha = 0.10;
  static const double statePressedAlpha = 0.10;
  static const double stateDraggedAlpha = 0.16;

  /// 禁用态容器底（`onSurface @ 0.12`）与内容（`onSurface @ 0.38`）：禁用态不考核对比度。
  static const double disabledContainerAlpha = 0.12;
  static const double disabledContentAlpha = 0.38;

  /// 禁用态容器底色（Material 原生控件用）。
  static Color disabledContainer(BuildContext context) =>
      Theme.of(context).colorScheme.onSurface
          .withValues(alpha: disabledContainerAlpha);

  /// 禁用态内容色（Material 原生控件用）。
  static Color disabledContent(BuildContext context) =>
      Theme.of(context).colorScheme.onSurface
          .withValues(alpha: disabledContentAlpha);

  /// Material 原生控件（`IconButton` 等）的按压/焦点/拖拽状态层色：
  /// 只在有状态时叠 `ink @ state*Alpha`，静止返回透明；玻璃件不用它。
  static Color stateLayerFor(Color ink, Set<WidgetState> states) {
    if (states.contains(WidgetState.dragged)) {
      return ink.withValues(alpha: stateDraggedAlpha);
    }
    if (states.contains(WidgetState.pressed)) {
      return ink.withValues(alpha: statePressedAlpha);
    }
    if (states.contains(WidgetState.focused)) {
      return ink.withValues(alpha: stateFocusAlpha);
    }
    return Colors.transparent;
  }

  /// 同上，取当前主题的 `onSurface` 作墨色（`app_theme.dart` 的 IconButtonTheme 用
  /// `stateLayerFor(scheme.onSurface, …)`，那里没有 context）。
  static Color stateLayer(BuildContext context, Set<WidgetState> states) =>
      stateLayerFor(Theme.of(context).colorScheme.onSurface, states);

  /// 「这天有备注」的格子角标（v0.14.14）。
  ///
  /// 用户 2026-12-11 拍板：**深蓝**，不要红色（「红色感觉太显眼了」）。
  /// 写成固定角色色、不用 `colorScheme.primary`：主色调是用户可换的
  /// （橙 / 青 / 玫红都在盘里），而这个标记该在任何主题下都是同一个蓝。
  /// 取值与默认主色 `AppColors.primary` 相同。
  static const Color noteMark = Color(0xFF4F5BE8);

  // ── 统计图表（v0.13.17，v0.13.19 精修） ──
  //
  // 「上班」用主题主色、「休息」用 `inkMuted`，跟着主题走；这四颗是只在图表里
  // 出现的语义色：加班（紫）、请假（暖）、无班次（中性深）、未排班（中性浅）。
  // 写进令牌而不是在 `features/stats` 里内联 `Color(0x…)`（D1）。
  static const Color chartOvertime = Color(0xFF7B6CF6);
  static const Color chartLeave = Color(0xFFF2A93B);
  static const Color chartBlank = Color(0xFF8A8FA3);
  static const Color chartUnscheduled = Color(0xFFB9BDCC);

  /// 环形图的环宽。与 132 的外径配着看（内径约 100，中间足够放两行字）。
  static const double chartRing = 16;

  /// 环形图段与段之间**肉眼可见**的缝隙（逻辑 px）。
  ///
  /// 圆头描边各自向端点外长半个环宽，所以角间隙要按 `(chartRing + 它) ÷ 半径`
  /// 算，少了这一项两个圆头正好相切、「呼吸」实际是 0（2026-11-23 评审抓出）。
  static const double chartSegmentGap = 4;

  /// 图表底轨 / 网格线：派生收在这一处，界面层不必写 `onSurface.withValues`（D2）。
  static Color chartTrack(BuildContext context) =>
      Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.08);

  /// 数字等宽：指标值、图例百分比、月工时在翻月 / 翻年时不会左右跳位。
  static const List<FontFeature> tabularFigures = [FontFeature.tabularFigures()];

  // ── 圆角 ──
  /// 2dp 的「发丝圆角」：窗框、极小色块这类不该被当成卡片的东西。
  static const double radiusHair = 2;
  static const double radiusS = 12;
  static const double radiusM = 16;
  static const double radiusL = 22;
  static const double radiusXL = 28;

  /// 胶囊圆角：高度的一半。用于导航胶囊、开关轨道、分段滑块，以及
  /// 信息卡左侧那根 6dp 色条这类「细长条」。
  static BorderRadius pillOf(double height) =>
      BorderRadius.all(Radius.circular(height / 2));

  // ── 间距：两套刻度 ──
  //
  // 「节奏」用于分隔两个**板块**：页面留白、区块间距、卡片内边距、列表行。
  // 判据是「这个间距在分隔板块，还是在贴合一个控件内部的两个元素」。
  static const double spaceXs = 4;
  static const double spaceSm = 8;
  static const double spaceMd = 12;
  static const double spaceLg = 16;
  static const double spaceXl = 20;
  static const double space2xl = 24;
  static const double space3xl = 32;

  /// 节奏档全集（7 档）：`design_tokens_test._spacingOk` 从这里派生，
  /// 不手写第二个真相（D20）。
  static const List<double> rhythmScale = [
    spaceXs, spaceSm, spaceMd, spaceLg, spaceXl, space2xl, space3xl,
  ];

  // 「光学」用于**一个控件内部**两个元素的贴合：图标与文字之间、小胶囊的
  // 上下内边距。硬套 4px 会让图标显得脱开、胶囊显得臃肿，所以单独留四档。
  static const double gapHair = 2;
  static const double padChipV = 3;
  static const double gapIconText = 6;
  static const double gapIconTextLg = 10;

  // ── 玻璃模糊 sigma ──
  static const double blurCard = 18;
  static const double blurPanel = 24;

  /// 底栏那枚玻璃胶囊的模糊半径（逻辑像素）。
  ///
  /// **比 [blurPanel] 小一半是有意的**：胶囊边缘要做真折射，而折射只有在背景
  /// **还有结构**时才看得见 —— 模糊半径一旦接近或超过折射带宽度，背景先被糊成
  /// 一张平色纸，位移上去等于没位移（v0.12.8 实测底栏带内最大差只有 10/255）。
  /// 底栏底下本来就有内容穿过（滚动时那圈边缘会把它们掰弯），这一档把它留住。
  static const double navRefractSigma = 12;

  // ── 动效（时长 / 曲线 / 弹簧）已拆到 `app_motion.dart` 的 `AppMotion`（批次 2） ──

  // ── 排版：角色令牌 ──
  //
  // 令牌即完整样式（字号 + 字重 + 行高）。界面层只写角色名，不写 fontSize /
  // fontWeight；颜色由调用处 `copyWith(color:)` 覆盖 —— 同一个角色在不同底色上
  // （尤其班次色块）要取不同的可读色，所以颜色不进令牌。
  //
  // 名字说的是「什么时候用它」，不是「它多大」。这也是为什么不再按
  // fontLead / fontBody 那样按尺寸命名：按尺寸命名会让人挑「最像的那个大小」，
  // 12.5 / 13.5 / 14.5 / 15 / 22 就是这么来的。
  //
  // 一个角色内的个别变化走 `copyWith`，不另立令牌（格子里的「今天」加粗、
  // 选择器选中项加粗、导航标签选中态、调休日「班」标记转主色）。
  static const TextStyle ringClock =
      TextStyle(fontSize: 84, fontWeight: FontWeight.w800, height: 1.0);
  static const TextStyle pageTitle =
      TextStyle(fontSize: 28, fontWeight: FontWeight.w700);
  static const TextStyle bigNumber =
      TextStyle(fontSize: 24, fontWeight: FontWeight.w700);
  static const TextStyle dialogTitle =
      TextStyle(fontSize: 20, fontWeight: FontWeight.w600);
  static const TextStyle sectionTitle =
      TextStyle(fontSize: 18, fontWeight: FontWeight.w700);
  static const TextStyle cellDate =
      TextStyle(fontSize: 18, fontWeight: FontWeight.w600, height: 1.15);

  /// 日历格子上「有班次」那套排布用的日期字号。
  ///
  /// 有班次时日期不再是格子里的主角 —— 班次胶囊才是，所以日期降成左上角的
  /// 定位标记，比无班次排布里的 [cellDate] 小一档。字号差别也是这排布的
  /// 一部分：日期一缩小、胶囊一放大，「这格是什么班」一眼就出来了。
  static const TextStyle cellDateSm =
      TextStyle(fontSize: 13, fontWeight: FontWeight.w600, height: 1.15);

  /// 日历格子里班次胶囊的文字。整格内容会按格子高度等比缩放，这是基准值。
  ///
  /// 用 w700 而不是更重的字重：设计规格把 w800 留给响铃大时钟与「今天」徽章，
  /// 胶囊靠**字号 + 底色**取得分量，不靠再压一档字重。
  ///
  /// 13 是 v0.7.2 从 15 调下来的；12 是 v0.7.3 再收一档 —— 两个字时胶囊仍会
  /// 顶到格子邊（左右只剩 1.5px），连滑块一起看很挤。
  static const TextStyle cellShift =
      TextStyle(fontSize: 12, fontWeight: FontWeight.w700, height: 1.15);

  static const TextStyle titleStrong =
      TextStyle(fontSize: 16, fontWeight: FontWeight.w700);
  static const TextStyle labelStrong =
      TextStyle(fontSize: 14, fontWeight: FontWeight.w700);
  static const TextStyle rowPrimary =
      TextStyle(fontSize: 14, fontWeight: FontWeight.w500);
  static const TextStyle rowSecondary =
      TextStyle(fontSize: 13, fontWeight: FontWeight.w400);
  static const TextStyle labelSecondary =
      TextStyle(fontSize: 13, fontWeight: FontWeight.w600);
  static const TextStyle microStrong =
      TextStyle(fontSize: 12, fontWeight: FontWeight.w700, height: 1.15);
  static const TextStyle microLabel =
      TextStyle(fontSize: 12, fontWeight: FontWeight.w600);
  static const TextStyle microText =
      TextStyle(fontSize: 12, fontWeight: FontWeight.w400);
  static const TextStyle tinyLabel =
      TextStyle(fontSize: 11, fontWeight: FontWeight.w400, height: 1.15);

  /// 按比例放大/缩小一个角色令牌，其余属性（字重、行高）原样保留。
  ///
  /// 给**日历格子**用：格子的高度是按剩余空间算出来的，同一台设备上会随月份
  /// 行数、信息卡高度浮动，而字号是写死的 —— 格子长高、字不跟着长，格子里就
  /// 空出一大块，字看着就小。所以格子里的字要按格子尺寸等比缩放。
  ///
  /// 缩放系数由调用方按格子高度算好并夹住上下限，这里只做派生。字号走
  /// `t.fontSize! * s` 而不是字面量，是守门测试要求的（`fontSize:` 后跟数字
  /// 直接报红，见 `design_tokens_test.dart`）。
  static TextStyle scaled(TextStyle t, double s) =>
      t.copyWith(fontSize: t.fontSize! * s);

  // ── 图标尺寸：三档 ──
  static const double iconSm = 16;
  static const double iconMd = 20;
  static const double iconLg = 24;

  /// **实心面的主色** —— 压到「白字刚好过 AA」为止，能不动就不动。
  ///
  /// 为什么需要它：**白字/白图标压在实心主色上**的那些面（主按钮、弹窗动作钮、
  /// 导航选中、分段器滑块、待办那颗悬浮按钮、勾选块、液态档的玻璃滴）里，
  /// `teal` / `orange` 两颗主色配白字是**到不了 AA 的**（teal 2.63、orange 2.55）。
  ///
  /// ## 力度：**按需压，不搞一刀切**（v0.11.22 收的）
  ///
  /// v0.11.21 第一版是**一律**「明度 × 0.62」—— 不问原来多深都再砍四成。可默认
  /// 那颗蓝配白字本来就有 **5.26:1**，根本不需要压，被砍成 11.35:1，浅色档下
  /// 那块面看着就是一块黑（用户 2026-10-15 真机：「浅色模式下太暗了」「胶囊的颜色
  /// 之前是稍微浅一点的颜色，挺好看的」）。现在的规则是**它在定义上不可能压过头**：
  /// 本来就够的主色原样返回，不够的压到**刚过线**就停。
  ///
  /// ⚠️ **判据落在「真正画出来的那一层」** —— 渐变最浅的那一端（0.92 不透明度）
  /// 压在白底上是白字最不利的一点，线取 4.52（AA 4.5 + 8 位取整的余量）。
  ///
  /// **只用在「压着白内容」的实心面上**；主色做文字色 / 图标色 / 描边 / 淡染底
  /// （日历选中块、「今天」那一格、CapsuleRim 之类）**照旧用 `colorScheme.primary`** ——
  /// 那些地方压的不是白字，压深反而会让整套配色偏暗。
  static Color solidAccent(Color accent) {
    // **本来够就一个像素都不动**（默认那颗蓝配白字 5.26:1，根本不需要压）。
    if (_whiteFitsOnSolid(accent)) return accent;

    // 不够才压，而且**压到刚好够就停** —— 再亮一档就不够了。
    final hsl = HSLColor.fromColor(accent);
    var lightness = hsl.lightness;
    while (lightness > 0) {
      lightness -= _solidStep;
      final candidate = hsl.withLightness(lightness.clamp(0.0, 1.0)).toColor();
      if (_whiteFitsOnSolid(candidate)) return candidate;
    }
    return hsl.withLightness(0.0).toColor();
  }

  /// 实心面渐变**最浅的那一端**的不透明度（`accentGradient` 的第二端）。
  static const double _solidBottomAlpha = 0.92;

  /// 压深的搜索步长（HSL 明度）。0.004 ≈ 8 位通道上的一次跳动。
  static const double _solidStep = 0.004;

  /// 白字压在实心面上要到的线。WCAG AA 是 4.5，留 0.02 给 8 位取整。
  static const double _solidInkTarget = 4.52;

  /// 白字压在 [surface] 上过不过 AA —— 按渐变**最浅**的那一端、压在**白底**上算
  /// （白底是最坏情况：底越暗对比度越高）。
  static bool _whiteFitsOnSolid(Color surface) =>
      contrastRatio(
        Colors.white,
        Color.lerp(surface, Colors.white, 1 - _solidBottomAlpha)!,
      ) >=
      _solidInkTarget;

  /// 实心面的填充（按钮 / 导航选中 / 填充条用）：[solidAccent] 那一档主色，
  /// 顶 1.0 → 底 0.92（**按需压深**，本来就够的主色就是原色本身）。
  ///
  /// 以前是「原主色 0.85 → 0.50」的两端半透明渐变，两个问题：**① 压在白卡上，
  /// 连 primary 的渐变尽头都只有 2.1:1**（半透明的 50% 端几乎是一层淡色），
  /// ② 底下那 0.50 端让 `teal`/`orange` 这类浅主色上的白字彻底读不出来。
  /// 现在两端都接近不透明，白字在**整条渐变上**都过 AA —— 而且是**按需**过：
  /// 底色的深浅由 [solidAccent] 只压到刚好够，不再多压。
  ///
  /// ⚠️ **底端 0.92 这个半透明是刻意留的，不是漏改。** 压上去的文字色由
  /// [navForeground] / [onSolid] 按**纯 [solidAccent]** 算，实测五种主色两档主题
  /// 都过 AA（护栏在 `test/design_tokens_test.dart` 的「导航选中项的字色」与
  /// 「onSolid」两条）。曾经想把它改成「混 8% 黑」让它完全不透明 —— 那会让液态档
  /// 那枚凸出的透镜变成一块**实心色块**，`test/liquid_lens_test.dart` 的
  /// 「凸出来的应该还是玻璃」当场变红。玻璃要透，字要够黑够白，两件事分别由
  /// 这一条与 [onSolid] 负责，不要拿一条去顶另一条。
  static LinearGradient accentGradient(Color accent) {
    final solid = solidAccent(accent);
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [solid, solid.withValues(alpha: 0.92)],
    );
  }

  // ── 真实饱和度：玻璃后面那层背景的处理 ──
  /// Rec.709 保亮度饱和度矩阵，s = 1.2。中性灰保持不动（三行各自加和为 1）。
  ///
  /// 玻璃**被看穿的背景**不只是变糊，还更浓、更艳 —— 这是真实液态玻璃最可辨识的
  /// 特征之一（除折射外）。以前这条是用 [glassTint] / [glassSurface] 那层白渐变
  /// **近似**的（见 `glass.dart` 的效果构成注释），现在是真的。
  ///
  /// ⚠️ **别去动 [glassTint] / [glassSurface] 的 alpha。** 一度以为「白渐变会把饱和度
  /// 抵消掉、该把 `blurOn` 那一支的 alpha 收一收」，实测**否掉了**：真正的限制因素是
  /// 背景本身近中性（本 App 的底色是刻意的极简黑白），把白收掉救不回来 ——
  /// 连 s=3.0 的对照实验也只有 6/255。而且那两个函数里 `blurOn == false` 那一支
  /// 是**省电档的观感**，动它会破坏「低内存机器行为一字不变」。
  ///
  /// 走 SDK 的 [ColorFilter.saturation] 而不是手抄那 20 个数：它的算式
  /// （`invSat * luminance + saturation`）与手抄那份**逐位相同**，但不会抄错。
  /// 不是 `const`（那是个 factory），所以只能是 `static final`。
  static final ColorFilter glassSaturation = ColorFilter.saturation(1.2);

  // ── 玻璃配方（统一，两档：glassTint 胶囊/按钮、glassSurface 卡片/面板） ──
  // 顶层 alpha 更高；blurOn=false（低端机/关高级材质）时整体更实。
  static List<Color> glassTint(bool isDark, bool blurOn) => isDark
      ? [
          Colors.white.withValues(alpha: blurOn ? 0.16 : 0.22),
          Colors.white.withValues(alpha: blurOn ? 0.07 : 0.12),
        ]
      : [
          Colors.white.withValues(alpha: blurOn ? 0.80 : 0.90),
          Colors.white.withValues(alpha: blurOn ? 0.45 : 0.72),
        ];

  static List<Color> glassSurface(bool isDark, bool blurOn) {
    final base = isDark
        ? [
            Colors.white.withValues(alpha: blurOn ? 0.11 : 0.16),
            Colors.white.withValues(alpha: blurOn ? 0.04 : 0.08),
          ]
        : [
            Colors.white.withValues(alpha: blurOn ? 0.70 : 0.82),
            Colors.white.withValues(alpha: blurOn ? 0.34 : 0.60),
          ];
    final palette = christmasPalette;
    if (palette == null) return base;
    final tint = isDark ? palette.glassTintDark : palette.glassTintLight;
    // 只混 10%：够让白卡在圣诞档里透出一点暖/绿，又不把班次色条压住的底改掉。
    return [for (final c in base) _seasonalTint(c, tint, 0.10)];
  }

  static Color glassBorder(bool isDark) {
    final base = Colors.white.withValues(alpha: isDark ? 0.16 : 0.90);
    final palette = christmasPalette;
    if (palette == null) return base;
    // 卡片边只混 5% 霜色，**不改色相、不上金**。金边只给底栏、顶栏胶囊、
    // 支持者场景卡三处具名面（评审：给所有卡片加金边 = 「金色边框主题」）。
    final tint = isDark ? palette.glassTintDark : palette.glassTintLight;
    return _seasonalTint(base, tint, 0.05);
  }

  /// `GlassPill` 的**强调档**（`emphasis: true`）：期间条上那三颗可点的玻璃钮。
  ///
  /// 默认档在深色下是 0.22 → 0.06，压在近黑页面上读作一块暗灰；这一档抬到
  /// 0.30 → 0.12。**只给统计页期间条用**，默认档一个像素不动。
  static List<Color> glassTintEmphasis(bool isDark) => isDark
      ? [
          Colors.white.withValues(alpha: 0.30),
          Colors.white.withValues(alpha: 0.12),
        ]
      : [
          Colors.white.withValues(alpha: 0.98),
          Colors.white.withValues(alpha: 0.66),
        ];

  static Color glassBorderEmphasis(bool isDark) =>
      Colors.white.withValues(alpha: isDark ? 0.34 : 0.95);

  /// **紧凑芯片**档：顶部栏胶囊（`GlassPill` 默认档）与日历页那颗圆形图标钮
  /// （`calendar_screen.dart` 的 `_circleIcon`）。
  ///
  /// 与 `glassTint` 是**两套**，不是笔误：这两处面积小（40dp 级），白度要更高
  /// 才读得出「玻璃」；`glassTint` 那套是给整条胶囊 / 主按钮的。
  ///
  /// 此前这两个调用点各自手抄了一遍**完全相同**的数值（D4 记的「第四套配方」），
  /// 抄两遍的代价是一处改了另一处不动 —— 现在收敛到这里，改配方只改这一处。
  static List<Color> glassChipTint(bool isDark) => isDark
      ? [
          Colors.white.withValues(alpha: 0.22),
          Colors.white.withValues(alpha: 0.06),
        ]
      : [
          Colors.white.withValues(alpha: 0.95),
          Colors.white.withValues(alpha: 0.55),
        ];

  static Color glassChipBorder(bool isDark) {
    final palette = christmasPalette;
    if (palette != null) {
      return (isDark ? palette.rimDark : palette.rimLight)
          .withValues(alpha: isDark ? 0.40 : 0.92);
    }
    return Colors.white.withValues(alpha: isDark ? 0.28 : 0.95);
  }

  static Color glassChipShadow(bool isDark) =>
      Colors.black.withValues(alpha: isDark ? 0.35 : 0.10);

  /// 压在**实心主色**芯片上的前景色（文字 / 图标）。
  ///
  /// 不是 `onSolid`：那个按底色自动选黑 / 白，用于「什么底都可能」的场合；
  /// 这里底永远是 `solidAccent`，前景永远是白（D3 的配方）。0.98 是这一档
  /// 一直在用的值，收进来只是为了让两处调用点不再各写一遍。
  static Color get glassChipInk => Colors.white.withValues(alpha: 0.98);

  /// **探针专用**：方向性边缘光的配色（顶部高光 → 底部收边）。
  ///
  /// 与 `CapsuleRimPainter` 配套，**不是产品代码**。
  ///
  /// 深浅两档**有意不同配方**，这是第一轮探针量出来的：
  /// 深色下背景暗，白色一端看得见 → 一圈「被点亮的玻璃边」，成立；
  /// 浅色下背景近白，**白的看不见、只有更暗的才看得见** —— 而更暗的用多了就变成
  /// 「一个灰框」（第一轮就是这么变差的）。所以浅色这一档只在底部轻收。
  ///
  /// ⚠️ **这两套配色的方向从 2026-10-01 起是「竖直」的，调用点必须配
  /// `Alignment.topCenter → bottomCenter`**（原来是 `topLeft → bottomRight`）。
  /// 对角线那版在**近方形的卡片**上读作「左上高光 + 右下收边」—— 它本来就是照卡片
  /// 量的；但底栏胶囊是 372×64（约 6:1），渐变轴几乎就是水平的，于是退化成
  /// **左端纯白、右端 10% 黑**。用户 2026-10-01 报的「浅色下胶囊左边很浅、几乎看
  /// 不清胶囊，右边有镜片效果」就是它：实测左缘 `rgb(251,250,251)`、右缘
  /// `rgb(203,199,204)`。左边那圈 **α=1.0 的纯白**既压在近白的底上看不见，
  /// 又把胶囊自己那条 14% 的深色轮廓线（[navBorder]）整个盖掉。
  ///
  /// 改成竖直之后 t 只跟 **y** 有关 → **左右结构性地完全一致**，且与宽高比无关
  /// （不是给 6:1 打补丁，是换掉那个依赖宽高比的模型）。浅色的白色峰值同时
  /// 从 1.0 压到 0.48：它不再盖掉轮廓线，左端轮廓因此回来。
  ///
  /// 不再掺主色：第一轮实测主色着色会把卡片洗成一块平色板，且 HIG 明确说
  /// 「实心填充会破坏液态玻璃的性格」。
  static List<Color> glassRimProbe(bool isDark) => isDark
      ? <Color>[
          Colors.white.withValues(alpha: 0.62),
          Colors.white.withValues(alpha: 0.22),
          Colors.white.withValues(alpha: 0.02),
        ]
      : <Color>[
          // 0.48 是「还读得出是一道高光」与「不把底下那条 14% 的轮廓线抹掉」的
          // 交点：0.48 白压在 14% 深的边上剩下约 `rgb(234)`，比底色（254）仍低 20 级，
          // 轮廓看得见；而原来是 1.0，压上去正好等于底色 255 —— 整条边消失。
          Colors.white.withValues(alpha: 0.48),
          // 中段**透明**：这一段让轮廓线原样透出，于是左右两个端头的中点
          // （t = 0.5，正落在这一段里）读到的值完全相同。
          Colors.white.withValues(alpha: 0.0),
          // 底部那条暗线给出「厚度」，接替原来靠右侧黑线提供的镜片读感。
          Colors.black.withValues(alpha: 0.12),
        ];

  /// 探针：边缘光的宽度。
  ///
  /// 深色那档稍宽（暗底上要看得出）。**底栏胶囊走 [compact]**：同一个宽度在小控件上
  /// 相对更显眼，第二轮出图时它那一圈明显比别处重，所以单独收窄。
  static double glassRimProbeWidth(bool isDark, {bool compact = false}) {
    if (compact) return isDark ? 1.1 : 0.9;
    return isDark ? 1.6 : 1.2;
  }

  /// 探针：凸出的透镜探出胶囊多少（逻辑 px）。
  ///
  /// 滑块原来只有 `capsuleH - 2 * _innerPad`（64 − 12 = 52）高，整个躺在胶囊里 ——
  /// 它的边是**玻璃对玻璃**，而折射只发生在「玻璃 ↔ 背景」的边界上（Apple 那条
  /// 「玻璃不能采样玻璃」说的就是这件事）。凸出来才有那条边界。
  /// 10 让透镜高 72（胶囊 64），上下各探出 4。
  ///
  /// ⚠️ **它必须加在「压扁之后」的基准上，不许乘进形变里**（2026-10-01）。
  /// 原式是 `(基准 + 2·凸出·lift) × (1 − 0.12·s)`：压扁乘在凸出上，于是
  /// lift=1 / 700px/s 时透镜高只有 63.4，而胶囊高 64 —— **透镜整个沉回胶囊里面**，
  /// 按住拖动时「一枚浮起来的玻璃滴」直接掉回「一枚躺着药丸」。
  /// 实测扫出来的（见 `test/liquid_lens_test.dart` 的折边参数扫描）。
  static const double navLensProtrude = 10;

  static List<Color> glassHighlight(bool isDark) => [
        Colors.white.withValues(alpha: isDark ? 0.18 : 0.55),
        Colors.white.withValues(alpha: 0.0),
      ];

  static double glassHighlightStop(bool isDark) => isDark ? 0.28 : 0.30;

  static BoxShadow glassShadow(bool isDark) => BoxShadow(
        color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.10),
        blurRadius: 28,
        offset: const Offset(0, 10),
      );


  // ── 文字明度：两档 ──
  //
  // 「层级只靠字号、字重、明度」里的明度就是这一层。此前它没有令牌，于是
  // 次要文字散着 0.45 / 0.5 / 0.55 / 0.6 四种 alpha —— 同一个角色被调了不同值。
  // 压在主色胶囊上的次要白字不归这两档（那是「前景色已定」的情形）。

  /// 次要文字的透明度。0.62 在浅色底上过 WCAG AA 4.5:1 —— 页面底 `#F5F6FA`
  ///（最坏浅底）**4.70:1**，卡片 `#FFFFFF` 4.83:1，连最悲观的略暗玻璃卡
  /// `#EEF0F4` 也有 4.59:1。0.55 与 0.60 都不够（最坏 3.72:1 / 4.33:1），
  /// 所以本轮从 0.55 一路提到 0.62。暗色底上 0.55 起就已过。
  ///
  /// 数字按主题**真实的** `onSurface` 算：浅色走 `ColorScheme.fromSeed` 得到
  /// **`#1A1B20`**（不是 `inkLight` `#111118`）。早前照 `#111118` 估的
  /// 「0.55=4.06 / 0.60=4.78」对本 App 不成立 —— onSurface 更亮，整条曲线下移。
  static const double inkMutedAlpha = 0.62;

  /// 更淡那档的透明度。用于**禁用态 / 占位 / 待办已完成** —— 低对比正是它的
  /// 用途（已完成的删除线承载语义），因此**有意低于 AA**（0.35 → 页面底 2.16:1），
  /// 是明确豁免而不是漏网。
  static const double inkFaintAlpha = 0.35;

  static Color inkMuted(BuildContext context) =>
      Theme.of(context).colorScheme.onSurface
          .withValues(alpha: inkMutedAlpha);

  static Color inkFaint(BuildContext context) =>
      Theme.of(context).colorScheme.onSurface
          .withValues(alpha: inkFaintAlpha);

  // ── 文字可读性 ──

  /// WCAG 对比度（1:1 ~ 21:1）。要求两个颜色都是不透明的，才等于屏幕上的观感。
  static double contrastRatio(Color a, Color b) {
    final la = a.computeLuminance();
    final lb = b.computeLuminance();
    final hi = la > lb ? la : lb;
    final lo = la > lb ? lb : la;
    return (hi + 0.05) / (lo + 0.05);
  }

  /// 把「班次色」调成当**文字**用可读的版本：只动明度，不动色相。
  ///
  /// 班次色是给色块和圆点用的强色，直接拿来当小号文字色会明显不够看——
  /// 模板里的橙 `#FF9F0A` 压在白底上只有 2.06:1、灰 `#9AA0B4` 只有 2.60:1，
  /// 12px 的字基本读不出来（WCAG AA 对普通文字要求 4.5:1）。这两个颜色
  /// 在日历格子里就是「中」「休」两个字，等于每天都少看一档信息。
  ///
  /// 做法：在浅色底上朝黑压、在深色底上朝白提，够到 [target] 就停。所以压在
  /// 底上的字读得清，同时因为色相没动，还认得出是哪个班次。
  static Color inkFor(Color color, Color background, {double target = 4.5}) {
    // 每个格子每次 build 都算一遍的话，一屏 42 格 × 十几轮 pow 是白白烧 CPU
    // （拖动时每帧都要重算），班次色又是有限的几种，缓存掉。
    return _inkCache.putIfAbsent(
      Object.hash(color.toARGB32(), background.toARGB32(), target),
      () => _computeInk(color, background, target),
    );
  }

  static final Map<int, Color> _inkCache = {};

  static Color _computeInk(Color color, Color background, double target) {
    if (contrastRatio(color, background) >= target) return color;
    final toward =
        background.computeLuminance() > 0.5 ? Colors.black : Colors.white;
    // 一档 4%，最多到 72%：再深就基本等于纯黑/纯白，色相也留不住了。
    for (var t = 0.08; t < 0.72; t += 0.04) {
      final candidate = Color.lerp(color, toward, t)!;
      if (contrastRatio(candidate, background) >= target) return candidate;
    }
    return Color.lerp(color, toward, 0.72)!;
  }

  /// 实心色块上的可读文字色：白或黑，取对比度更高的一侧。
  ///
  /// 恒有 max(白, 黑) ≥ 4.58:1 —— 两条曲线在亮度 0.179 处交叉，交叉点上
  /// 各是 4.58。所以这个二选一对**任何**底色都能过 WCAG AA，不需要像
  /// [inkFor] 那样逐档逼近。
  ///
  /// 不能拿 [inkFor] 代劳：那个是「把一个前景色调到在给定背景上可读」，
  /// 朝黑还是朝白由**背景**明暗决定；这里是「底色已定，白黑二选一」，
  /// 方向必须由底色与黑白两色的对比度决定。拿 `inkFor(白, 橙)` 会得到
  /// 白色本身（它朝白逼近），而橙底白字只有 2.23:1。
  static Color onSolid(Color background) =>
      contrastRatio(Colors.white, background) >=
              contrastRatio(Colors.black, background)
          ? Colors.white
          : Colors.black;
}
