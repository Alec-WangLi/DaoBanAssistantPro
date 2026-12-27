// app/lib/core/app_sizes.dart
//
// 尺寸令牌（批次 2 从 `design_tokens.dart` 拆出，D20）：共享件高度、命中区、
// 弹窗宽、描边宽度。界面层引用这里的名字，不写控件尺寸字面量。
// 本批只定义 + 同值替换调用点（零视觉改动）；48dp 命中区、GlassSegment 特例并回
// 等观感改动留给批次 4。

/// 尺寸令牌单一事实来源：共享件高度 / 触达下限 / 弹窗宽 / 描边宽度。
class AppSizes {
  AppSizes._();

  /// 命中区下限（D15，48dp）。批次 4b 起：共享件可点入口按此撑命中区（视觉不变）。
  static const double tapTargetMin = 48;

  /// 字号总倍率上限（D13）：`min(1.5, 系统字号倍率 × App 字号档)`。图标同比例、同一上限。
  static const double fontScaleMax = 1.5;

  /// 大图标（空态 / 大图，48dp）：收编 4 处 `iconLg * 2`，批次 3 换用。
  static const double iconXl = 48;

  /// 紧凑入口胶囊高度（分组标题旁、列表行 trailing 的 `GlassPill`，36dp）。
  static const double sizePillCompact = 36;

  /// `GlassPill` 默认高度（顶栏年月 / 动作入口，40dp）。
  static const double sizePill = 40;

  /// 高胶囊高度（日期选择器标题、步进钮、统计期间条，44dp）。
  static const double sizePillTall = 44;

  /// `GlassSegment` 默认高度（44dp；批次 4b 三个特例 38/34/40 已并回默认）。
  static const double sizeSegment = 44;

  /// `GlassButton` 默认高度（主操作按钮，56dp）。
  static const double sizeButton = 56;

  /// 紧凑按钮高度（编辑页保存胶囊，48dp）。
  static const double sizeButtonCompact = 48;

  /// 页面底部操作条高度（闹钟 / 排班管理 / 待办，56dp）。
  static const double sizeActionBar = 56;

  /// 底栏胶囊高度（常规屏，64dp）。
  static const double sizeNavCapsule = 64;

  /// 底栏胶囊高度（短屏，52dp）。
  static const double sizeNavCapsuleShort = 52;

  /// 弹窗最大宽度（420dp）。
  static const double dialogMaxWidth = 420;

  /// 发丝描边宽度（1dp）。
  static const double strokeHair = 1;

  /// 粗描边宽度（2dp）。
  static const double strokeThick = 2;
}
