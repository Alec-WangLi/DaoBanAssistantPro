// app/test/color_contrast_pairs_test.dart
//
// 对比度配对表（D19，批次 2 建表）。用 `AppTokens.contrastRatio` 逐对断言**当前
// 已达标**的颜色角色配对：正文 / 卡片、正文 / 页面底、inkMuted（按真实主题
// `onSurface@0.62` 合成后实测）、solidAccent / onSolid（5 个主色候选）、
// success 配 inkLight、navInactiveForeground（3:1，非文字可交互口径）。
//
// 豁免清单（不参与阈值断言，有意低于 AA）：
//   - inkFaint（onSurface@0.35）：禁用态 / 占位 / 已完成，低对比就是用途；
//   - 禁用态容器 / 禁用内容：不考核对比度。
//
// 批次 4a 已补：
//   - dangerSolid / onDanger（0.92 端压白口径 + 两档底色）、dangerInk 明暗压页面底/卡片；
//   - warning / onWarning / warningContainer / onWarningContainer 明暗成对；
//   - scrim 记录值（遮罩，不适用对比度门槛）。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/core/design_tokens.dart';
import 'package:shiftassistantpro/core/nav_tokens.dart';
import 'package:shiftassistantpro/core/theme/app_colors.dart';
import 'package:shiftassistantpro/core/theme/app_theme.dart';

/// 把半透明的 [fg] 压到不透明的 [bg] 上（对比度按**真正画出来**的那层算）。
Color _over(Color fg, Color bg) => Color.fromARGB(
      255,
      (fg.r * 255 * fg.a + bg.r * 255 * (1 - fg.a)).round(),
      (fg.g * 255 * fg.a + bg.g * 255 * (1 - fg.a)).round(),
      (fg.b * 255 * fg.a + bg.b * 255 * (1 - fg.a)).round(),
    );

/// 与 `buildLightTheme` / `buildDarkTheme` 同源的中性 seed（M3 派生 onSurface）。
/// 不直接调 `buildLightTheme`：那条路带圣诞档/种子参数，这里只取「默认档」的
/// `onSurface` 真实值，与令牌注释里写的 `#1A1B20` 对齐。
ColorScheme _scheme(Brightness brightness) => ColorScheme.fromSeed(
      seedColor: const Color(0xFF9AA0B4),
      brightness: brightness,
    );

/// 正文门槛（WCAG AA）。
const double _bodyMin = 4.5;

/// 非文字可交互门槛（图标 / 边框 / 焦点环 / 开关 / 勾选框）。
const double _nonTextMin = 3.0;

void main() {
  test('正文：surface / 页面底 × 明暗两档 ink 过 AA', () {
    // 浅色
    expect(
        AppTokens.contrastRatio(AppTokens.inkLight, AppTokens.surfaceLight),
        greaterThanOrEqualTo(_bodyMin),
        reason: 'inkLight 压 surfaceLight 不达 AA');
    expect(AppTokens.contrastRatio(AppTokens.inkLight, AppTokens.bgLight),
        greaterThanOrEqualTo(_bodyMin),
        reason: 'inkLight 压 bgLight 不达 AA');
    // 深色
    expect(AppTokens.contrastRatio(AppTokens.inkDark, AppTokens.surfaceDark),
        greaterThanOrEqualTo(_bodyMin),
        reason: 'inkDark 压 surfaceDark 不达 AA');
    expect(AppTokens.contrastRatio(AppTokens.inkDark, AppTokens.bgDark),
        greaterThanOrEqualTo(_bodyMin),
        reason: 'inkDark 压 bgDark 不达 AA');
  });

  test('inkMuted：真实 onSurface@0.62 合成后压在四种底上过 AA', () {
    final lightOn = _scheme(Brightness.light).onSurface;
    final darkOn = _scheme(Brightness.dark).onSurface;
    final mutedLight = lightOn.withValues(alpha: AppTokens.inkMutedAlpha);
    final mutedDark = darkOn.withValues(alpha: AppTokens.inkMutedAlpha);

    // 浅色：最坏底是页面底（略暗于卡片白）。
    for (final bg in <Color>[AppTokens.surfaceLight, AppTokens.bgLight]) {
      expect(
          AppTokens.contrastRatio(_over(mutedLight, bg), bg),
          greaterThanOrEqualTo(_bodyMin),
          reason: '浅色 inkMuted 压 $bg 不达 AA（onSurface=$lightOn）');
    }
    // 深色：卡片与页面底都查。
    for (final bg in <Color>[AppTokens.surfaceDark, AppTokens.bgDark]) {
      expect(
          AppTokens.contrastRatio(_over(mutedDark, bg), bg),
          greaterThanOrEqualTo(_bodyMin),
          reason: '深色 inkMuted 压 $bg 不达 AA（onSurface=$darkOn）');
    }
  });

  test('实心主色：solidAccent(accent) 上的 onSolid 过 AA（5 个主色候选）', () {
    for (final accent in AppColors.accentPalette) {
      final solid = AppTokens.solidAccent(accent);
      final ink = AppTokens.onSolid(solid);
      expect(AppTokens.contrastRatio(ink, solid), greaterThanOrEqualTo(_bodyMin),
          reason: '$accent：onSolid 压 solidAccent 不达 AA');
    }
  });

  test('success 配深墨 inkLight 过 AA', () {
    // success #4ADE80 配白只有 1.74（不达标，故不用白字）；配 inkLight 实测 ≥4.5。
    expect(AppTokens.contrastRatio(AppTokens.inkLight, AppTokens.success),
        greaterThanOrEqualTo(_bodyMin),
        reason: 'inkLight 压 success 不达 AA');
  });

  test('navInactiveForeground 按真实 onSurface 合成后过 3:1（非文字可交互）', () {
    // 令牌实现：`onSurface.withValues(alpha: isDark ? 0.72 : 0.55)`。
    // 底取页面底与卡片里更不利的那一档（浅色页面底更暗、深色页面底更暗）。
    final lightOn = _scheme(Brightness.light).onSurface;
    final darkOn = _scheme(Brightness.dark).onSurface;
    final lightFg = lightOn.withValues(alpha: 0.55);
    final darkFg = darkOn.withValues(alpha: 0.72);

    expect(
        AppTokens.contrastRatio(_over(lightFg, AppTokens.bgLight), AppTokens.bgLight),
        greaterThanOrEqualTo(_nonTextMin),
        reason: '浅色 navInactiveForeground 压 bgLight 不足 3:1（onSurface=$lightOn）');
    expect(
        AppTokens.contrastRatio(
            _over(darkFg, AppTokens.surfaceDark), AppTokens.surfaceDark),
        greaterThanOrEqualTo(_nonTextMin),
        reason: '深色 navInactiveForeground 压 surfaceDark 不足 3:1（onSurface=$darkOn）');
    // 令牌出处也钉一下：NavTokens 那个函数必须还在（防被挪走而本表失联）。
    expect(NavTokens.navInactiveForeground, isNotNull);
  });

  test('dangerSolid / onDanger：每个渐变停靠点压最坏底色白字过 AA', () {
    final solid = AppTokens.dangerSolid(AppTokens.danger);
    final ink = AppTokens.onDanger(solid);
    expect(ink, Colors.white, reason: '危险实心面上取白字（黑字压它只有 4.25:1）');
    // 浅色：停靠点 1.0 / 0.92 压白（最坏底色）；深色：0.85 / 0.55 压 bgDark。
    for (final dark in <bool>[false, true]) {
      final g = AppTokens.dangerGradient(isDark: dark);
      expect(g.colors, hasLength(2));
      for (final stop in g.colors) {
        final bg = dark ? AppTokens.bgDark : AppTokens.surfaceLight;
        final painted = _over(stop, bg);
        expect(AppTokens.contrastRatio(ink, painted),
            greaterThanOrEqualTo(_bodyMin),
            reason: '危险按钮停靠点 α=${stop.a} 压 $bg 白字不达 AA');
      }
    }
    // 0.92 端（最浅的浅色停靠点）按 brief 口径单列。
    expect(
        AppTokens.contrastRatio(
            ink, _over(solid.withValues(alpha: 0.92), AppTokens.surfaceLight)),
        greaterThanOrEqualTo(_bodyMin));
    // 整色也过。
    expect(AppTokens.contrastRatio(ink, solid),
        greaterThanOrEqualTo(_bodyMin));
  });

  test('dangerInk：明暗两颗压页面底 / 卡片过 AA', () {
    for (final (ink, bg, name) in <(Color, Color, String)>[
      (AppTokens.dangerInkLight, AppTokens.bgLight, '浅 bgLight'),
      (AppTokens.dangerInkLight, AppTokens.surfaceLight, '浅 surfaceLight'),
      (AppTokens.dangerInkDark, AppTokens.surfaceDark, '暗 surfaceDark'),
      (AppTokens.dangerInkDark, AppTokens.bgDark, '暗 bgDark'),
    ]) {
      expect(AppTokens.contrastRatio(ink, bg), greaterThanOrEqualTo(_bodyMin),
          reason: 'dangerInk $name 不达 AA');
    }
  });

  test('warning / onWarning 明暗成对过 AA', () {
    for (final (fg, bg, name) in <(Color, Color, String)>[
      (AppTokens.warningLight, AppTokens.bgLight, 'warning 亮 / bgLight'),
      (AppTokens.warningLight, AppTokens.surfaceLight, 'warning 亮 / surfaceLight'),
      (AppTokens.warningDark, AppTokens.surfaceDark, 'warning 暗 / surfaceDark'),
      (AppTokens.warningDark, AppTokens.bgDark, 'warning 暗 / bgDark'),
      (AppTokens.onWarningLight, AppTokens.warningLight, 'onWarning 亮 / warning 亮'),
      (AppTokens.onWarningDark, AppTokens.warningDark, 'onWarning 暗 / warning 暗'),
    ]) {
      expect(AppTokens.contrastRatio(fg, bg), greaterThanOrEqualTo(_bodyMin),
          reason: '$name 不达 AA');
    }
    // 钉住浅色档取白、深色档取深墨（白压深色 warning 只有 2.15:1）。
    expect(AppTokens.contrastRatio(AppTokens.onWarningDark, AppTokens.warningLight),
        lessThan(_bodyMin),
        reason: '浅色 warning 上的深墨字不达 AA —— onWarning 必须分档');
    expect(AppTokens.contrastRatio(AppTokens.onWarningLight, AppTokens.warningDark),
        lessThan(_bodyMin),
        reason: '深色 warning 上的白字不达 AA —— onWarning 必须分档');
  });

  test('warningContainer / onWarningContainer 明暗成对过 AA', () {
    for (final (fg, bg, name) in <(Color, Color, String)>[
      (AppTokens.onWarningContainerLight, AppTokens.warningContainerLight,
          'onWarningContainer 亮'),
      (AppTokens.onWarningContainerDark, AppTokens.warningContainerDark,
          'onWarningContainer 暗'),
    ]) {
      expect(AppTokens.contrastRatio(fg, bg), greaterThanOrEqualTo(_bodyMin),
          reason: '$name 不达 AA');
    }
  });

  test('scrim：黑色 45%，深浅同值；令牌接到两档主题的遮罩入口', () {
    expect(AppTokens.scrim, const Color(0x73000000));
    expect(AppTokens.scrim.a, closeTo(0.45, 0.01));
    expect(AppTokens.contrastRatio(_over(AppTokens.scrim, AppTokens.surfaceLight),
            AppTokens.surfaceLight),
        greaterThan(1.0),
        reason: '遮罩要真的把底压暗');
  });

  test('两档主题的 IconButton 状态层走令牌（pressed 0.10 / 静止透明）', () {
    for (final theme in <ThemeData>[buildLightTheme(), buildDarkTheme()]) {
      final style = theme.iconButtonTheme.style!;
      final overlay = style.overlayColor!;
      expect(overlay.resolve(<WidgetState>{}), Colors.transparent,
          reason: '静止时不该叠底色');
      expect(overlay.resolve(<WidgetState>{WidgetState.pressed})!.a,
          closeTo(AppTokens.statePressedAlpha, 1e-9));
      expect(overlay.resolve(<WidgetState>{WidgetState.focused})!.a,
          closeTo(AppTokens.stateFocusAlpha, 1e-9));
      expect(overlay.resolve(<WidgetState>{WidgetState.dragged})!.a,
          closeTo(AppTokens.stateDraggedAlpha, 1e-9));
      final fg = style.foregroundColor!.resolve(<WidgetState>{WidgetState.disabled})!;
      expect(fg.a, closeTo(AppTokens.disabledContentAlpha, 1e-9),
          reason: '禁用内容色走 onSurface@0.38');
    }
  });

  test('Material 原生控件状态层：focus/pressed/dragged 用令牌 alpha，静止透明', () {
    expect(AppTokens.stateFocusAlpha, 0.10);
    expect(AppTokens.statePressedAlpha, 0.10);
    expect(AppTokens.stateDraggedAlpha, 0.16);
    expect(AppTokens.disabledContainerAlpha, 0.12);
    expect(AppTokens.disabledContentAlpha, 0.38);
    const ink = Color(0xFF1A1B20);
    expect(AppTokens.stateLayerFor(ink, <WidgetState>{}), Colors.transparent);
    expect(AppTokens.stateLayerFor(ink, <WidgetState>{WidgetState.pressed}).a,
        closeTo(0.10, 1e-9));
    expect(AppTokens.stateLayerFor(ink, <WidgetState>{WidgetState.focused}).a,
        closeTo(0.10, 1e-9));
    expect(AppTokens.stateLayerFor(ink, <WidgetState>{WidgetState.dragged}).a,
        closeTo(0.16, 1e-9));
  });
}
