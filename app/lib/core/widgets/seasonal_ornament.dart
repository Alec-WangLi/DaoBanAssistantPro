// app/lib/core/widgets/seasonal_ornament.dart
//
// 圣诞档（v0.14.29）的小挂件：只挂在具名玻璃外壳上 —— 底栏胶囊、日历年月胶囊、
// `GlassDialog`、`GlassSheetPanel`。
//
// 边界（与 `docs/decisions/ui-rules.md` 的圣诞外观条同步）：
//   · 只换颜色之外的「叠一枚静态矢量挂件」，**不换结构**：不改 padding / 尺寸 /
//     命中区、不参与布局（宿主用 `Positioned` 叠在 Stack 里）、不跟字号缩放；
//   · 只用 palette 里的角色色（金 `rim` / 松 `blobDark` + `accent` / 霜），不写
//     色值字面量（D1）；不用 emoji（各家字体长得不一样）；
//   · 静态：不跑 Ticker / 不呼吸 —— 圣诞档唯一的连续动效是日历页落雪；
//   · `AppTokens.christmasPalette == null` 时返回空盒子，宿主也不插节点 ⇒ 关档的
//     树与像素与中性档一致；
//   · 由宿主名单守门（`christmas_ornament_scope_guard_test`）：别往列表行 / 信息卡 /
//     日格 / 响铃页搬 —— 那些地方没有它的位置（v0.10.2 往列表行加光的教训）。
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../design_tokens.dart';

enum SeasonalOrnamentKind {
  /// 松枝 + 金铃：底栏右上角、日历年月胶囊、底部弹层。
  pineBell,

  /// 冬青叶 + 金果：弹窗右上角。
  hollyBerry,

  /// 胶囊上沿的一条薄雪。
  snowCap,
}

class SeasonalOrnament extends StatelessWidget {
  const SeasonalOrnament({
    super.key,
    required this.kind,
    this.scale = 1,
    this.width,
  });

  final SeasonalOrnamentKind kind;

  /// 等比缩放（默认 1）。挂在胶囊角上那种小一号用 0.7~0.85。
  final double scale;

  /// 仅 [SeasonalOrnamentKind.snowCap] 用：横向铺多宽（默认 84dp）。
  final double? width;

  /// 三枚挂件的基准尺寸（逻辑 dp）。尺寸小是刻意的：它们是「一小枝」，
  /// 抢内容的戏就变成了贴纸。
  static const double _bellW = 16;
  static const double _bellH = 22;
  static const double _hollySize = 16;
  static const double _capW = 84;
  static const double _capH = 7;

  @override
  Widget build(BuildContext context) {
    final ChristmasPalette? palette = AppTokens.christmasPalette;
    if (palette == null) return const SizedBox.shrink();
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Size size = switch (kind) {
      SeasonalOrnamentKind.pineBell => Size(_bellW * scale, _bellH * scale),
      SeasonalOrnamentKind.hollyBerry =>
        Size(_hollySize * scale, _hollySize * scale),
      SeasonalOrnamentKind.snowCap => Size(width ?? _capW, _capH * scale),
    };
    return IgnorePointer(
      child: CustomPaint(
        size: size,
        painter: _OrnamentPainter(
          kind: kind,
          palette: palette,
          isDark: isDark,
        ),
      ),
    );
  }
}

class _OrnamentPainter extends CustomPainter {
  const _OrnamentPainter({
    required this.kind,
    required this.palette,
    required this.isDark,
  });

  final SeasonalOrnamentKind kind;
  final ChristmasPalette palette;
  final bool isDark;

  /// 金：强调档（铃 / 果 / 挂绳）。
  Color get _gold => isDark ? palette.rimDark : palette.rimLight;

  /// 松针：深色下提亮一档，否则黑蓝针压在深蓝胶囊上看不见。
  Color get _pine => isDark
      ? Color.lerp(palette.blobDark, palette.accentDark, 0.45)!
      : Color.lerp(palette.blobDark, palette.accentLight, 0.18)!;

  /// 冬青叶：比松针更偏冷（accent）一点。
  Color get _leaf => isDark
      ? Color.lerp(palette.blobDark, palette.accentDark, 0.62)!
      : Color.lerp(palette.blobDark, palette.accentLight, 0.42)!;

  /// 霜：深色用白；浅色下白压在白玻璃上看不见 —— 用带冷调的一档。
  Color get _frost => isDark
      ? palette.snowDark
      : Color.lerp(palette.glassTintLight, palette.accentLight, 0.32)!;

  Paint _stroke(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  @override
  void paint(Canvas canvas, Size size) {
    switch (kind) {
      case SeasonalOrnamentKind.pineBell:
        _paintPineBell(canvas, size);
      case SeasonalOrnamentKind.hollyBerry:
        _paintHollyBerry(canvas, size);
      case SeasonalOrnamentKind.snowCap:
        _paintSnowCap(canvas, size);
    }
  }

  /// 松枝金铃：一根挂绳从顶边垂下，铃悬在右半边；一小枝松针斜向左侧。
  void _paintPineBell(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;

    // 挂绳：顶端出边，接到铃顶（铃顶在 0.44h）。
    canvas.drawLine(
      Offset(w * 0.56, 0),
      Offset(w * 0.56, h * 0.45),
      _stroke(_gold.withValues(alpha: 0.85), math.max(1.0, w * 0.06)),
    );

    // 松枝：主枝从铃左侧斜向左下，六根松针。
    final Paint pine = _stroke(_pine, math.max(1.0, w * 0.07));
    final Path stem = Path()
      ..moveTo(w * 0.56, h * 0.32)
      ..quadraticBezierTo(w * 0.36, h * 0.35, w * 0.10, h * 0.58);
    canvas.drawPath(stem, pine);
    canvas.drawLine(Offset(w * 0.47, h * 0.31), Offset(w * 0.33, h * 0.15), pine);
    canvas.drawLine(Offset(w * 0.41, h * 0.33), Offset(w * 0.21, h * 0.23), pine);
    canvas.drawLine(Offset(w * 0.33, h * 0.39), Offset(w * 0.12, h * 0.33), pine);
    canvas.drawLine(Offset(w * 0.24, h * 0.45), Offset(w * 0.06, h * 0.45), pine);
    canvas.drawLine(Offset(w * 0.28, h * 0.43), Offset(w * 0.30, h * 0.60), pine);
    canvas.drawLine(Offset(w * 0.40, h * 0.36), Offset(w * 0.45, h * 0.52), pine);

    // 金铃：圆顶钟形。
    final Path bell = Path()
      ..moveTo(w * 0.33, h * 0.76)
      ..quadraticBezierTo(w * 0.40, h * 0.72, w * 0.40, h * 0.60)
      ..quadraticBezierTo(w * 0.40, h * 0.44, w * 0.56, h * 0.44)
      ..quadraticBezierTo(w * 0.72, h * 0.44, w * 0.72, h * 0.60)
      ..quadraticBezierTo(w * 0.72, h * 0.72, w * 0.79, h * 0.76)
      ..close();
    canvas.drawPath(bell, Paint()..color = _gold);
    // 铃口暗线 + 铃舌。
    canvas.drawLine(
      Offset(w * 0.33, h * 0.76),
      Offset(w * 0.79, h * 0.76),
      _stroke(Color.lerp(_gold, palette.blobDark, 0.45)!, w * 0.07),
    );
    canvas.drawCircle(
        Offset(w * 0.56, h * 0.85), w * 0.09, Paint()..color = _gold);
    // 铃身一道高光。
    canvas.drawLine(
      Offset(w * 0.47, h * 0.54),
      Offset(w * 0.47, h * 0.66),
      _stroke(_frost.withValues(alpha: 0.7), math.max(0.9, w * 0.06)),
    );
  }

  /// 冬青霜果：三片叶（左上 / 右上 / 下）+ 三粒金果。
  void _paintHollyBerry(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;

    canvas.drawPath(
      _leafShape(Offset(w * 0.48, h * 0.58), Offset(w * 0.08, h * 0.14), w * 0.17),
      Paint()..color = _leaf,
    );
    canvas.drawPath(
      _leafShape(Offset(w * 0.52, h * 0.58), Offset(w * 0.92, h * 0.14), w * 0.17),
      Paint()..color = _leaf,
    );
    canvas.drawPath(
      _leafShape(Offset(w * 0.50, h * 0.64), Offset(w * 0.50, h * 0.98), w * 0.14),
      Paint()..color = Color.lerp(_leaf, palette.blobDark, 0.28)!,
    );
    // 叶脉。
    final Paint vein = _stroke(_frost.withValues(alpha: 0.42), math.max(0.8, w * 0.045));
    canvas.drawLine(Offset(w * 0.46, h * 0.56), Offset(w * 0.19, h * 0.27), vein);
    canvas.drawLine(Offset(w * 0.54, h * 0.56), Offset(w * 0.81, h * 0.27), vein);

    // 三粒金果（小的是霜点高光）。
    final List<(Offset, double)> berries = <(Offset, double)>[
      (Offset(w * 0.50, h * 0.42), w * 0.17),
      (Offset(w * 0.32, h * 0.66), w * 0.14),
      (Offset(w * 0.70, h * 0.68), w * 0.13),
    ];
    for (final (Offset c, double r) in berries) {
      canvas.drawCircle(c, r, Paint()..color = _gold);
      canvas.drawCircle(
        c + Offset(-r * 0.32, -r * 0.34),
        r * 0.30,
        Paint()..color = _frost.withValues(alpha: 0.75),
      );
    }
  }

  /// 雪帽：沿顶边一溜柔和的雪包（底边贴平，顶上有起伏）。
  void _paintSnowCap(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    if (w <= 0) return;
    const int bumps = 5;
    final double step = w / bumps;
    final double base = h * 0.92;
    final Path cap = Path()..moveTo(0, base);
    for (var i = 0; i < bumps; i++) {
      final double x0 = i * step;
      // 高矮错落：偶次高一点、奇次矮一点，别像一排齿轮。
      final double peak = h * (i.isEven ? 0.14 : 0.34);
      // 二次曲线中点 = (起点 + 终点)/4 × 2 + 控制点/2 ⇒ 控制点 = 2×峰 - 底。
      cap.quadraticBezierTo(
          x0 + step * 0.5, 2 * peak - base, x0 + step, base);
    }
    cap
      ..lineTo(w, base)
      ..lineTo(0, base)
      ..close();
    canvas.drawPath(
      cap,
      Paint()..color = _frost.withValues(alpha: isDark ? 0.85 : 0.90),
    );
    // 贴边一层很淡的投影，让雪「坐在」胶囊沿上。
    canvas.drawLine(
      Offset(w * 0.08, base),
      Offset(w * 0.92, base),
      _stroke(_frost.withValues(alpha: isDark ? 0.22 : 0.30), 1.0),
    );
  }

  /// 一片尖头叶：底在 [base]、尖在 [tip]，两侧各鼓出 [bulge]。
  static Path _leafShape(Offset base, Offset tip, double bulge) {
    final Offset d = tip - base;
    final double len = d.distance;
    if (len == 0) return Path();
    final Offset n = Offset(-d.dy, d.dx) / len;
    final Offset mid = Offset.lerp(base, tip, 0.5)!;
    final Offset a = mid + n * bulge;
    final Offset b = mid - n * bulge;
    return Path()
      ..moveTo(base.dx, base.dy)
      ..quadraticBezierTo(a.dx, a.dy, tip.dx, tip.dy)
      ..quadraticBezierTo(b.dx, b.dy, base.dx, base.dy)
      ..close();
  }

  @override
  bool shouldRepaint(covariant _OrnamentPainter old) =>
      old.kind != kind || old.palette != palette || old.isDark != isDark;
}
