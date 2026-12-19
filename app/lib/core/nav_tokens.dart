// app/lib/core/nav_tokens.dart
//
// 底部悬浮导航胶囊的色彩角色。从 `design_tokens.dart` 拆出（E14）：
// 只是搬家，数值一个不动（E19）。放在 `lib/core/` 根下，避免
// `design_tokens_test` 对 `core/theme` / `core/glass` 的字面量扫描。
import 'package:flutter/material.dart';

import 'design_tokens.dart';

class NavTokens {
  NavTokens._();

  // ── 底部悬浮导航胶囊（半透明磨砂玻璃：真实模糊 + 通透白 tint） ──
  static List<Color> navFill(bool isDark) => isDark
      ? [
          Colors.white.withValues(alpha: 0.09),
          Colors.white.withValues(alpha: 0.035),
        ]
      : [
          Colors.white.withValues(alpha: 0.56),
          Colors.white.withValues(alpha: 0.24),
        ];

  /// 胶囊描边：亮色转深色细线勾勒轮廓（白底上白描边会隐身），暗色保持白描边。
  ///
  /// 圣诞档换成金线：底栏是整页最大的一块玻璃，金边是最省的一处「节日信号」。
  static Color navBorder(bool isDark) {
    final palette = AppTokens.christmasPalette;
    if (palette != null) {
      return (isDark ? palette.rimDark : palette.rimLight)
          .withValues(alpha: isDark ? 0.34 : 0.45);
    }
    return isDark
        ? Colors.white.withValues(alpha: 0.16)
        : AppTokens.inkLight.withValues(alpha: 0.14);
  }

  /// 胶囊滑块**选中项**的前景（图标与文字）—— 由**它压着的那块底**决定。
  ///
  /// 跟 `AppTokens.onSolid` 同一族：按真正的底取，五种主色两档主题都恒为白。
  static Color navForeground(Color accent) =>
      AppTokens.onSolid(AppTokens.solidAccent(accent));

  /// 导航胶囊上**未选中**项的前景（图标与文字）。
  ///
  /// 胶囊是磨砂玻璃、压在任意内容之上，对比度要求与页面正文不同，所以不并入
  /// inkMuted / inkFaint 那两档。暗色下底更透，故取值比亮色更实。
  static Color navInactiveForeground(BuildContext context,
          {required bool isDark}) =>
      Theme.of(context)
          .colorScheme
          .onSurface
          .withValues(alpha: isDark ? 0.72 : 0.55);
}
