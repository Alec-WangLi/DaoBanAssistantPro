// app/test/christmas_theme_test.dart
//
// 支持者专属圣诞外观（A · 极夜霜光）的四条底线：
//   1. 关掉时一个字节都不变 —— 主题、玻璃、底栏全是原配方。
//   2. 强调色换成霜蓝之后，按钮上的字仍然读得清（D3 的 4.5:1）。
//   3. 金色只上三处具名面（底栏 / 顶栏胶囊 / 场景卡），普通卡片边仍是中性色。
//   4. 响铃页在圣诞档里**保持中性** —— 夜里被闹钟叫醒时不换一套语言。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/core/design_tokens.dart';
import 'package:shiftassistantpro/core/nav_tokens.dart';
import 'package:shiftassistantpro/core/theme/app_colors.dart';
import 'package:shiftassistantpro/core/theme/app_theme.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

int _maxChannelShift(Color a, Color b) {
  int delta(double x, double y) => ((x - y).abs() * 255).round();
  return <int>[
    delta(a.r, b.r),
    delta(a.g, b.g),
    delta(a.b, b.b),
  ].reduce((x, y) => x > y ? x : y);
}

void main() {
  tearDown(() => AppTokens.christmasLook = ChristmasLook.off);

  group('关掉时原样', () {
    test('主题里没有霜色：背景、主色、按钮字全是旧值', () {
      AppTokens.christmasLook = ChristmasLook.off;
      expect(AppTokens.christmasPalette, isNull);

      final light = buildLightTheme();
      final dark = buildDarkTheme();
      expect(light.scaffoldBackgroundColor, AppTokens.bgLight);
      expect(dark.scaffoldBackgroundColor, AppTokens.bgDark);
      expect(light.colorScheme.primary, AppColors.primary);
      expect(dark.colorScheme.primary, AppColors.primary);
      expect(light.colorScheme.onPrimary, Colors.white);
      expect(dark.colorScheme.onPrimary, Colors.white);
    });

    test('玻璃与底栏回到中性配方', () {
      AppTokens.christmasLook = ChristmasLook.off;
      expect(AppTokens.glassChipBorder(false),
          Colors.white.withValues(alpha: 0.95));
      expect(NavTokens.navBorder(false),
          AppTokens.inkLight.withValues(alpha: 0.14));
    });
  });

  group('霜色档', () {
    test('强调色上的字 ≥ 4.5:1，强调色压在页面上 ≥ 3:1', () {
      AppTokens.christmasLook = AppTokens.christmasDefaultLook;
      final palette = AppTokens.christmasPalette!;

      for (final c in <({Color accent, Color bg, String name})>[
        (accent: palette.accentLight, bg: palette.bgLight, name: '浅色'),
        (accent: palette.accentDark, bg: palette.bgDark, name: '深色'),
      ]) {
        expect(_contrast(AppTokens.onSolid(c.accent), c.accent),
            greaterThanOrEqualTo(4.5),
            reason: '${c.name}：实心强调钮上的文字要能读');
        expect(_contrast(AppTokens.solidAccent(c.accent), c.bg),
            greaterThanOrEqualTo(3.0),
            reason: '${c.name}：实心主操作压在页面上要分得开');
      }
    });

    test('场景卡的奶油字在恒深底上 ≥ 4.5:1', () {
      AppTokens.christmasLook = AppTokens.christmasDefaultLook;
      final palette = AppTokens.christmasPalette!;
      expect(_contrast(palette.sceneText, palette.bgDark),
          greaterThanOrEqualTo(4.5),
          reason: '霜窗卡深浅模式都保持深底，字必须一直可读');
    });

    test('金色只上具名面：普通卡片边几乎不动，顶栏与底栏明显偏金', () {
      AppTokens.christmasLook = ChristmasLook.off;
      final neutralGlass = AppTokens.glassBorder(false);
      final neutralChip = AppTokens.glassChipBorder(false);
      final neutralNav = NavTokens.navBorder(false);

      AppTokens.christmasLook = AppTokens.christmasDefaultLook;
      final frostGlass = AppTokens.glassBorder(false);
      final frostChip = AppTokens.glassChipBorder(false);
      final frostNav = NavTokens.navBorder(false);

      expect(_maxChannelShift(neutralGlass, frostGlass), lessThanOrEqualTo(8),
          reason: '普通卡片边只混 5% 霜色；上金就会变成「金色边框主题」');
      expect(_maxChannelShift(neutralChip, frostChip), greaterThan(20),
          reason: '顶栏胶囊是具名金边面');
      expect(_maxChannelShift(neutralNav, frostNav), greaterThan(20),
          reason: '底栏是具名金边面');
    });

    test('玻璃混色不改 alpha —— 省电档的「更实」不能被悄悄抹淡', () {
      AppTokens.christmasLook = ChristmasLook.off;
      final neutral = AppTokens.glassSurface(false, false).first;
      AppTokens.christmasLook = AppTokens.christmasDefaultLook;
      final frost = AppTokens.glassSurface(false, false).first;
      expect(frost.a, moreOrLessEquals(neutral.a, epsilon: 0.001));
    });

    test('响铃页用 seasonal:false，即使圣诞开着也是中性深色', () {
      AppTokens.christmasLook = AppTokens.christmasDefaultLook;
      expect(buildDarkTheme(seasonal: false).scaffoldBackgroundColor,
          AppTokens.bgDark);
      expect(buildDarkTheme(seasonal: false).colorScheme.primary,
          AppColors.primary);
      expect(buildDarkTheme().scaffoldBackgroundColor,
          AppTokens.christmasPalette!.bgDark,
          reason: '同一时间其余页面确实是霜色档');
    });
  });
}
