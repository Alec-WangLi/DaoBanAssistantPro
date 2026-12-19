// app/lib/core/widgets/seasonal_ornament.dart
//
// 圣诞档（v0.14.29 起；v0.14.30 改饱满档整圈框边）的挂件：只挂在具名玻璃外壳上
// —— 底栏胶囊、日历年月胶囊、`GlassDialog`、`GlassSheetPanel`。
//
// 边界（与 `docs/decisions/ui-rules.md` 的圣诞外观条同步）：
//   · 只叠「静态矢量挂件」，**不换结构**：不改 padding / 尺寸 / 命中区、不参与布局
//     （宿主用 `Positioned` 叠在 Stack 里）、不跟字号缩放；
//   · 墨迹不变量：弹窗 / 弹层的整圈挂件只画在内边距环里（面板圆角矩形 − 内容矩形），
//     题字 / ✕ / 按钮 / 把手全在内容矩形内 ⇒ 任何字号 / 语言 / 宽度都压不到它们；
//   · 颜色只从 `ChristmasPalette` 派生（金 `rim` / 红 `berry` / 松绿 `pine` /
//     霜 `snow`），不在界面层写色值字面量（D1）；不用 emoji；
//   · 静态：不跑 Ticker / 不呼吸 —— 圣诞档唯一的连续动效是日历页落雪；挂件本身
//     不套任何 Transform（v0.14.32 起底栏挂件沉到滑块 / 透镜之下，旧透镜挤压联动已移除）。
//   · `AppTokens.christmasPalette == null` 时返回空盒子，宿主也不插节点 ⇒ 关档的
//     树与像素与中性档一致；
//   · 由宿主名单守门（`christmas_ornament_scope_guard_test`）：别往列表行 / 信息卡 /
//     日格 / 响铃页搬 —— 那些地方没有它的位置（v0.10.2 往列表行加光的教训）。
//
// 拆分：笔触 / 配色在 `seasonal_ornament_art.dart`，框边画法在
// `seasonal_ornament_frames.dart`，标题小树在 `seasonal_ornament_title.dart`
// （E14：单文件 ≤ 800 行）。
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../design_tokens.dart';
import '../seasonal_tokens.dart' show christmasPaletteFor;
import 'seasonal_ornament_art.dart';
import 'seasonal_ornament_frames.dart';
import 'seasonal_ornament_title.dart';

enum SeasonalOrnamentKind {
  /// 弹窗整圈：顶边松枝雪檐 + 双上角（冬青 / 金铃 / 星 / 暖光点）+ 底雪线 + 左下礼盒。
  dialogTrim,

  /// 底部弹层整圈：顶沿滴落雪檐 + 顶带松枝 + 两侧垂铃彩球簇 + 底雪线 + 左下礼盒。
  sheetTrim,

  /// 日历年月胶囊（仅单行档）：雪唇贴胶囊上沿轮廓 + 冬青红果 + 小星 + 双铃。
  monthTrim,

  /// 底栏胶囊上沿的全宽雪檐（`width` 给横向铺多宽）。
  snowCap,

  /// 底栏胶囊左端帽簇（松枝 / 双铃 / 冬青 / 莓 / 星）。
  navLeftCluster,

  /// 底栏胶囊右端帽簇（与左端镜像）。
  navRightCluster,

  /// 定高信息卡 / 「我的」外观卡的整圈环带（v0.14.31）：只在 `contentInset`
  /// 之外的留白环里画 —— 雪檐 / 双上角冬青 / 右沿垂铃彩球 / 左沿竖松枝 / 底雪线
  /// / 左下礼盒 / 右下山枝。不碰内容矩形，也不碰左侧装饰色条。
  cardTrim,

  /// 页面标题右上角的迷你圣诞树（48×48 基准盒，v0.14.32 重做）。
  titleCluster,

  /// 页面顶部的雪檐（铺满宽度、高 8，v0.14.31）。
  pageEave,

  /// 空态上方的圣诞花环（88×88 基准盒，v0.14.31）。
  wreath,

  /// 待办新建按钮上的圣诞帽（44×36 基准盒，v0.14.31）。
  santaHat,

  /// 「下一次响铃」行首的小金铃（12×14 基准盒，v0.14.31）。
  miniBell,
}

class SeasonalOrnament extends StatelessWidget {
  const SeasonalOrnament({
    super.key,
    required this.kind,
    this.scale = 1,
    this.width,
    this.overhang = 0,
    this.contentInset = EdgeInsets.zero,
    this.barWidth = 0,
    this.stretch = false,
    this.cornerRadius = 0,
  });

  final SeasonalOrnamentKind kind;

  /// 等比缩放（默认 1）。底栏矮屏档与窄屏降级用 0.8。
  final double scale;

  /// 仅 [SeasonalOrnamentKind.snowCap] 用：横向铺多宽（dp）。
  final double? width;

  /// 仅 [SeasonalOrnamentKind.monthTrim] 用：盒子在胶囊上沿之上多出的高度（dp）。
  final double overhang;

  /// 仅 [SeasonalOrnamentKind.cardTrim] 用：卡片内容矩形相对盒子四边的内缩
  /// （含 GlassPanel 的 1dp 描边）—— 墨迹只画在这个矩形之外。
  final EdgeInsets contentInset;

  /// 仅 [SeasonalOrnamentKind.cardTrim] 用：左侧装饰色条宽（0 = 没有色条）；
  /// 色条占据 `x∈[0,barWidth]`，挂件绕开它。
  final double barWidth;

  /// 仅 [SeasonalOrnamentKind.snowCap] 用：不按固有宽度、拉伸铺满宿主给的盒子
  /// （待办标题行「重复待办」胶囊顶上的小雪帽）。
  final bool stretch;

  /// 仅 [SeasonalOrnamentKind.snowCap] 用：宿主胶囊的圆角半径（> 0 时两端雪包
  /// 按圆角收薄；0 = 沿用旧算式）。底栏全宽雪檐传胶囊高的一半。
  final double cornerRadius;

  /// 雪帽基准高（正常档 10、矮屏档 × 0.8 = 8）。
  static const double snowCapHeight = 10;

  /// 底栏帽簇基准盒。
  static const double navClusterW = 26;
  static const double navClusterH = 34;

  /// 标题角簇 / 花环 / 圣诞帽 / 小金铃基准盒（v0.14.31）。
  static const double titleClusterSize = 48;
  static const double wreathSize = 88;
  static const double santaHatW = 44;
  static const double santaHatH = 36;
  static const double miniBellW = 16;
  static const double miniBellH = 16;

  /// 有固有尺寸的挂件返回盒子尺寸；整圈 / 环带 / 雪檐拉伸几种铺满宿主给的矩形，
  /// 返回 null。
  static Size? sizeOf(
    SeasonalOrnamentKind kind, {
    double scale = 1,
    double? width,
    bool stretch = false,
  }) {
    switch (kind) {
      case SeasonalOrnamentKind.snowCap:
        if (stretch) return null;
        return Size(width ?? 140, snowCapHeight * scale);
      case SeasonalOrnamentKind.navLeftCluster:
      case SeasonalOrnamentKind.navRightCluster:
        return Size(navClusterW * scale, navClusterH * scale);
      case SeasonalOrnamentKind.titleCluster:
        return Size(titleClusterSize * scale, titleClusterSize * scale);
      case SeasonalOrnamentKind.wreath:
        return Size(wreathSize * scale, wreathSize * scale);
      case SeasonalOrnamentKind.santaHat:
        return Size(santaHatW * scale, santaHatH * scale);
      case SeasonalOrnamentKind.miniBell:
        return Size(miniBellW * scale, miniBellH * scale);
      case SeasonalOrnamentKind.dialogTrim:
      case SeasonalOrnamentKind.sheetTrim:
      case SeasonalOrnamentKind.monthTrim:
      case SeasonalOrnamentKind.cardTrim:
      case SeasonalOrnamentKind.pageEave:
        return null;
    }
  }

  /// 几何用例用：按**同一组绘制路径**回报墨迹外接矩形（逻辑坐标，相对挂件盒）。
  ///
  /// 真正的自检在测试里逐条与标题 / 关闭钮 / 按钮 / 把手 / 图标文字求交 —— 这里
  /// 不另抄一张「安全区」表，所以改了画法不会出现「表没改、护栏却绿」。
  @visibleForTesting
  static List<Rect> debugInkRects(
    SeasonalOrnamentKind kind,
    Size size, {
    double overhang = 0,
    ChristmasLook look = ChristmasLook.frost,
    bool isDark = true,
    EdgeInsets contentInset = EdgeInsets.zero,
    double barWidth = 0,
    double cornerRadius = 0,
  }) {
    final ChristmasPalette palette = christmasPaletteFor(look)!;
    final List<Rect> out = <Rect>[];
    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final Canvas canvas = Canvas(recorder, Offset.zero & size);
    paintOrnament(
      canvas,
      kind,
      size,
      OrnamentColors(palette, isDark: isDark),
      overhang: overhang,
      contentInset: contentInset,
      barWidth: barWidth,
      cornerRadius: cornerRadius,
      ink: out.add,
    );
    recorder.endRecording().dispose();
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final ChristmasPalette? palette = AppTokens.christmasPalette;
    if (palette == null) return const SizedBox.shrink();
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Size? fixed =
        sizeOf(kind, scale: scale, width: width, stretch: stretch);
    final CustomPainter painter = _OrnamentPainter(
      kind: kind,
      palette: palette,
      isDark: isDark,
      overhang: overhang,
      contentInset: contentInset,
      barWidth: barWidth,
      cornerRadius: cornerRadius,
    );
    final Widget paint = fixed == null
        ? CustomPaint(painter: painter, child: const SizedBox.expand())
        : CustomPaint(size: fixed, painter: painter);
    // `RepaintBoundary` 只包在开档分支里：入场缩放 / 底栏拖动 / 换月滑动时装饰层
    // 不必跟着重光栅化；关档早退，一个节点都不多。
    return IgnorePointer(child: RepaintBoundary(child: paint));
  }
}

/// 页面最上沿的雪檐（v0.14.31）：`palette == null` 时**原样返回** [child]（不加
/// Stack、不插节点）；开档时在页面顶部的 12dp 顶留白里叠一条 8dp 雪檐。
///
/// `StackFit.passthrough` 让页面继续拿到与原来完全相同的约束；雪檐是 `Positioned`
/// 的定位子节点，不参与布局 ⇒ 页面尺寸与内容位置一字不动。
class SeasonalPageEave extends StatelessWidget {
  const SeasonalPageEave({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (AppTokens.christmasPalette == null) return child;
    return Stack(
      fit: StackFit.passthrough,
      children: <Widget>[
        child,
        const Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: 8,
          child: SeasonalOrnament(kind: SeasonalOrnamentKind.pageEave),
        ),
      ],
    );
  }
}

/// 按 [kind] 分发到对应框边画法，并叠加底栏三簇的透镜色散鬼影 + 镜面高光。
void paintOrnament(
  Canvas canvas,
  SeasonalOrnamentKind kind,
  Size size,
  OrnamentColors colors, {
  double overhang = 0,
  EdgeInsets contentInset = EdgeInsets.zero,
  double barWidth = 0,
  double cornerRadius = 0,
  InkSink? ink,
}) {
  switch (kind) {
    case SeasonalOrnamentKind.dialogTrim:
      paintDialogTrim(canvas, size, colors, ink: ink);
    case SeasonalOrnamentKind.sheetTrim:
      paintSheetTrim(canvas, size, colors, ink: ink);
    case SeasonalOrnamentKind.monthTrim:
      paintMonthTrim(canvas, size, colors, overhang: overhang, ink: ink);
    case SeasonalOrnamentKind.snowCap:
      paintSnowCap(canvas, size, colors,
          cornerRadius: cornerRadius, ink: ink);
    case SeasonalOrnamentKind.navLeftCluster:
      paintNavCluster(canvas, size, colors, right: false, ink: ink);
    case SeasonalOrnamentKind.navRightCluster:
      paintNavCluster(canvas, size, colors, right: true, ink: ink);
    case SeasonalOrnamentKind.cardTrim:
      paintCardTrim(canvas, size, colors,
          contentInset: contentInset, barWidth: barWidth, ink: ink);
    case SeasonalOrnamentKind.titleCluster:
      paintTitleCluster(canvas, size, colors, ink: ink);
    case SeasonalOrnamentKind.pageEave:
      paintPageEave(canvas, size, colors, ink: ink);
    case SeasonalOrnamentKind.wreath:
      paintWreath(canvas, size, colors, ink: ink);
    case SeasonalOrnamentKind.santaHat:
      paintSantaHat(canvas, size, colors, ink: ink);
    case SeasonalOrnamentKind.miniBell:
      paintMiniBell(canvas, size, colors, ink: ink);
  }
}

class _OrnamentPainter extends CustomPainter {
  const _OrnamentPainter({
    required this.kind,
    required this.palette,
    required this.isDark,
    required this.overhang,
    required this.contentInset,
    required this.barWidth,
    required this.cornerRadius,
  });

  final SeasonalOrnamentKind kind;
  final ChristmasPalette palette;
  final bool isDark;
  final double overhang;
  final EdgeInsets contentInset;
  final double barWidth;
  final double cornerRadius;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    paintOrnament(
      canvas,
      kind,
      size,
      OrnamentColors(palette, isDark: isDark),
      overhang: overhang,
      contentInset: contentInset,
      barWidth: barWidth,
      cornerRadius: cornerRadius,
    );
  }

  @override
  bool shouldRepaint(covariant _OrnamentPainter old) =>
      old.kind != kind ||
      old.palette != palette ||
      old.isDark != isDark ||
      old.overhang != overhang ||
      old.contentInset != contentInset ||
      old.barWidth != barWidth ||
      old.cornerRadius != cornerRadius;
}
