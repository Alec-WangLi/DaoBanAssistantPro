// app/lib/core/seasonal_tokens.dart
//
// 季节外观的调色板与档位。放在 `lib/core/` 根下（扫描网外），因为这里是唯一
// 允许写 `Color(0x…)` 字面量的季节层；界面层仍然只能引用 `AppTokens` 角色。
//
// 三个档位（frost / festive / playful）只用于设计对比；正式版由
// `AppTokens.christmasDefaultLook` 选定一档。`off` 永远是默认。
import 'package:flutter/material.dart';

/// 圣诞外观的候选档位（支持者专属）。
enum ChristmasLook { off, frost, festive, playful }

/// 一档圣诞外观的完整配色。
///
/// **只允许改「氛围」和「玻璃表面」，不许动班次数据色**（D11）：班次的淡染、
/// 描边、文字色仍走 `shift_palette.dart` / `inkFor`，圣诞层一个像素都不碰。
class ChristmasPalette {
  const ChristmasPalette({
    required this.bgLight,
    required this.bgDark,
    required this.blobLight,
    required this.blobDark,
    required this.blobAccentLight,
    required this.blobAccentDark,
    required this.glassTintLight,
    required this.glassTintDark,
    required this.rimLight,
    required this.rimDark,
    required this.snowLight,
    required this.snowDark,
    required this.snowAlpha,
    required this.accentLight,
    required this.accentDark,
    required this.sceneText,
    required this.berryLight,
    required this.berryDark,
    required this.pineLight,
    required this.pineDark,
  });

  /// 页面底色（Scaffold）。浅色档偏冷，深色档偏午夜蓝，玻璃才有东西可透。
  final Color bgLight;
  final Color bgDark;

  /// 流动光晕的两团主色（`FlowingBackground`）。
  final Color blobLight;
  final Color blobDark;

  /// 流动光晕的第二色（暖窗 / 金光），与主色错开相位。
  final Color blobAccentLight;
  final Color blobAccentDark;

  /// 玻璃卡片的轻染色；只混 8–10%，不改变卡片的半透明结构。
  final Color glassTintLight;
  final Color glassTintDark;

  /// 玻璃描边（边缘光）。只给底栏、顶栏胶囊、支持者场景卡三处具名面。
  final Color rimLight;
  final Color rimDark;

  /// 光尘颜色与透明度。透明度为 0 表示这一档不画雪。
  final Color snowLight;
  final Color snowDark;
  final double snowAlpha;

  /// 圣诞档的强调色。会**临时覆盖**用户在「外观」里选的主色。
  ///
  /// **亮暗必须分开**：同一个 `#35657F` 在深色午夜底上只有 2.87:1，
  /// 全库 70 处 `colorScheme.primary` 当**前景**用会掉到 3:1 以下。
  final Color accentLight;
  final Color accentDark;

  /// 场景卡上的文字色。A 的霜窗卡深浅模式都用深色底，文字必须按**卡片自己的底**
  /// 取色，不能再用 `inkMuted(context)`（浅色主题下会掉到 3.24:1）。
  final Color sceneText;

  /// 圣诞红（莓果 / 礼盒 / 蝴蝶结）与松绿（松枝 / 花环）—— v0.14.30 起挂件的
  /// 节日色角色。**只上挂件**：不进边框 / 底色 / 正文（D11 / ui-rules 圣诞条 ②），
  /// 所以不替代 `accent`（那是会覆盖用户主色的强调色）。
  ///
  /// 亮暗分开取：深色午夜底上要红得起来又不荧光，浅色纸白上要压得住不发灰。
  final Color berryLight;
  final Color berryDark;
  final Color pineLight;
  final Color pineDark;
}

/// A · 极夜霜光：冷调午夜蓝 + 香槟金，雪极少，节日感靠光和边缘。
///
/// 浅色纸刻意压到 `#E9EFF6`：原 `#F1F4F8` 与原版 `#F5F6FA` 只差 1.022，
/// 开着像没开。暖光在日历页还要乘 `intensity≈0.65`，光斑的有效峰值必须按
/// 乘完之后的数来定。
const ChristmasPalette kChristmasFrost = ChristmasPalette(
  bgLight: Color(0xFFE9EFF6),
  bgDark: Color(0xFF0A1626),
  blobLight: Color(0xFFDCE8F2),
  blobDark: Color(0xFF16324D),
  blobAccentLight: Color(0xFFEFDFBF),
  blobAccentDark: Color(0xFFC79A4E),
  glassTintLight: Color(0xFFE7F0F5),
  glassTintDark: Color(0xFFBFD9E8),
  rimLight: Color(0xFFA98545),
  rimDark: Color(0xFFE7C98B),
  snowLight: Color(0xFF6F5124),
  snowDark: Color(0xFFFFFFFF),
  snowAlpha: 0.55,
  accentLight: Color(0xFF35657F),
  accentDark: Color(0xFF6FA9C4),
  sceneText: Color(0xFFF2EDE4),
  berryLight: Color(0xFF9C3340),
  berryDark: Color(0xFFD96A74),
  pineLight: Color(0xFF2F6B4F),
  pineDark: Color(0xFF4FA57A),
);

/// B · 玻璃圣诞：深绿 + 暖金 + 一点莓红，玻璃边缘是金线，雪从容地落。
const ChristmasPalette kChristmasFestive = ChristmasPalette(
  bgLight: Color(0xFFF7F2E8),
  bgDark: Color(0xFF08120E),
  blobLight: Color(0xFFD8E8DC),
  blobDark: Color(0xFF0F4A32),
  blobAccentLight: Color(0xFFEBD6A8),
  blobAccentDark: Color(0xFF8A5A1E),
  glassTintLight: Color(0xFFF3EBDD),
  glassTintDark: Color(0xFFC9A24A),
  rimLight: Color(0xFFB8892E),
  rimDark: Color(0xFFE3B75A),
  snowLight: Color(0xFFD9B56A),
  snowDark: Color(0xFFFFFFFF),
  snowAlpha: 0.40,
  accentLight: Color(0xFF1F6B4A),
  accentDark: Color(0xFF7FCBA8),
  sceneText: Color(0xFFF2EDE4),
  berryLight: Color(0xFFB02A23),
  berryDark: Color(0xFFE2685A),
  pineLight: Color(0xFF2A6444),
  pineDark: Color(0xFF6FBF8E),
);

/// C · 圣诞小物：莓红 + 奶油白 + 松绿，更俏皮，颜色也更暖。
const ChristmasPalette kChristmasPlayful = ChristmasPalette(
  bgLight: Color(0xFFFBF1EE),
  bgDark: Color(0xFF140A10),
  blobLight: Color(0xFFF3D9D6),
  blobDark: Color(0xFF5A1830),
  blobAccentLight: Color(0xFFD9E8D3),
  blobAccentDark: Color(0xFF2E6A44),
  glassTintLight: Color(0xFFFBE9E0),
  glassTintDark: Color(0xFFE8C9C0),
  rimLight: Color(0xFFC23B4A),
  rimDark: Color(0xFFF08080),
  snowLight: Color(0xFFE39AA4),
  snowDark: Color(0xFFFFFFFF),
  snowAlpha: 0.46,
  accentLight: Color(0xFFB02A3C),
  accentDark: Color(0xFFF08080),
  sceneText: Color(0xFFF2EDE4),
  berryLight: Color(0xFFC23B4A),
  berryDark: Color(0xFFF08080),
  pineLight: Color(0xFF327050),
  pineDark: Color(0xFF7CC79A),
);

ChristmasPalette? christmasPaletteFor(ChristmasLook look) => switch (look) {
      ChristmasLook.off => null,
      ChristmasLook.frost => kChristmasFrost,
      ChristmasLook.festive => kChristmasFestive,
      ChristmasLook.playful => kChristmasPlayful,
    };

/// 圣诞季（12 月 1 日 – 次年 1 月 6 日）之外为真。
///
/// 只用于外观页那一行「圣诞季已过，可随时关闭」的提示（v0.14.29）——
/// **不自动关**用户开着的主题：开不开由用户决定。时刻从 `appNow()` 传进来，
/// 测试用固定时钟钉得住。
bool christmasSeasonOver(DateTime now) {
  if (now.month == 12) return false;
  if (now.month == 1) return now.day > 6;
  return true;
}
