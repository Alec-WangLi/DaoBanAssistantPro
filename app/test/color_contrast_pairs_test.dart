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
// 批次 4 补（本批不写断言，等新令牌落地后按实测校准）：
//   - danger / dangerSolid / onDanger / dangerInk（现状 danger 压白 4.23 不达标）；
//   - warning / onWarning / warningContainer / onWarningContainer；
//   - scrim（遮罩，不适用对比度门槛）。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/core/design_tokens.dart';
import 'package:shiftassistantpro/core/nav_tokens.dart';
import 'package:shiftassistantpro/core/theme/app_colors.dart';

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
}
