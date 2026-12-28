import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../app_sizes.dart';

/// 命中区扩展（D15）：**视觉尺寸不变、布局尺寸不变**，只把可点区域扩到
/// ≥ [minSize]（默认 `AppSizes.tapTargetMin` 48）。
///
/// 模型照 Flutter Material 的 `_RenderInputPadding`，但**不撑大布局**：
/// `_RenderInputPadding` 会把自身尺寸取 `max(child, 48)`，于是顶栏、分段器、
/// 小窗日历会真的长高 4–8dp（批次 4b 实测顶栏撑高、横屏右栏少 8dp、200×400
/// 小窗溢出）。这里改成 `RenderProxyBox`：尺寸 = child 尺寸，命中测试时若点落在
/// child 之外、但在以 child 为中心的 `minSize × minSize` 矩形内，就把它钳回
/// child 边界内（**保留横向位置**——分段器要靠 dx 判哪一格；纵向往边上钳），
/// 再交给 child 做命中测试。
///
/// 所以它只该套在「视觉比 48 小、但布局里没有 48 空间」的可点件上：
/// `GlassPill` 可点入口、`GlassSegment`、`GlassChoiceChip`。
class HitTarget extends SingleChildRenderObjectWidget {
  const HitTarget({
    super.key,
    this.minSize = AppSizes.tapTargetMin,
    required super.child,
  });

  /// 命中区下限（宽、高各自至少这么长，以 child 为中心）。
  final double minSize;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderHitTarget(minSize);

  @override
  void updateRenderObject(BuildContext context, RenderHitTarget renderObject) {
    renderObject.minSize = minSize;
  }
}

/// [HitTarget] 的渲染对象：尺寸 = child，命中测试把 child 外、`minSize` 内的点
/// 钳回 child（见 [HitTarget] 类文档）。
class RenderHitTarget extends RenderProxyBox {
  RenderHitTarget(this._minSize);

  double _minSize;

  set minSize(double value) {
    if (_minSize == value) return;
    _minSize = value;
    // 尺寸与 child 相同，布局不用重跑；但命中矩形变了，下一帧重新命中。
    markNeedsSemanticsUpdate();
  }

  /// 以 child 为中心、至少 `minSize × minSize` 的命中矩形（child 局部坐标）。
  Rect get _hitRect {
    final Size s = size;
    return Rect.fromCenter(
      center: s.center(Offset.zero),
      width: math.max(s.width, _minSize),
      height: math.max(s.height, _minSize),
    );
  }

  /// 语义矩形 = 命中矩形（D15）：`androidTapTargetGuideline` 量的是
  /// `SemanticsNode.rect`，它来自节点所属 renderObject 的 `semanticBounds`
  /// （默认 `Offset.zero & size`，即只报视觉尺寸 36–44）。可点件的语义本就在
  /// 这里真能接住点击，所以语义矩形必须与命中区一致（≥ [minSize]）。
  @override
  Rect get semanticBounds => _hitRect;

  /// 自成语义边界并合并后代（照 `RenderMergeSemantics`）：tap 动作来自子级
  /// （`InkWell` 的 `Semantics(onTap:)` / `GestureDetector` 的
  /// `RenderSemanticsGestureHandler`），不合并的话节点仍归子级、矩形还是视觉尺寸。
  /// 合并后节点归本对象，矩形 = [semanticBounds]，子级标签与 tap 动作原样保留。
  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config
      ..isSemanticBoundary = true
      ..isMergingSemanticsOfDescendants = true;
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    // child 范围内的点照常命中（child 自己的手势 / InkWell 拿原始坐标）。
    if (super.hitTest(result, position: position)) return true;
    if (child == null || size.isEmpty) return false;
    if (!_hitRect.contains(position)) return false;
    // 扩展区里的点：钳回 child 边界内（x 保留原值，y 钳到边上），再交给 child。
    final Offset clamped = Offset(
      position.dx.clamp(0.0, math.max(0.0, size.width - 0.01)),
      position.dy.clamp(0.0, math.max(0.0, size.height - 0.01)),
    );
    return result.addWithRawTransform(
      transform: Matrix4.identity(),
      position: clamped,
      hitTest: (BoxHitTestResult result, Offset position) =>
          child!.hitTest(result, position: position),
    );
  }
}

/// 紧父容器里的命中透传层（D15，v0.15.21）：套在**紧贴视觉尺寸**的
/// `Row` / `Wrap` 外，让后代 [HitTarget] 的扩展区仍然收得到命中。
///
/// **为什么需要**：`HitTarget` 是 `RenderProxyBox`、尺寸 = child，所以父 `Row` /
/// `Wrap` 的盒子也只有视觉那么高。Flutter 的 `RenderBox.hitTest` 在**每一层**
/// 先判 `size.contains(position)`：落在父盒之外、48dp 命中矩形之内的点会被父盒
/// 直接拒掉，轮不到后代的 `HitTarget.hitTest`（真机 C1 / C3 / C5：日历顶栏的
/// 年月与「今天」、统计翻月圆钮、请假 chip 都是这样纵向扩展失效的）。
///
/// **做法**：自身尺寸 = child（不占布局、不撑高，视觉不变）；命中测试先走正常
/// 路径，正常路径失败时把**原始坐标**直接交给 `child.hitTestChildren`（绕过
/// child 自身的 `size.contains` 闸门、不改坐标），由后代 [HitTarget] 用自己的
/// 扩展矩形判定。**不做钳制** —— 钳到 child 边界会让多行 `Wrap` 里的点落到错误
/// 的子件上。
///
/// **语义中性**：不设语义边界、不合并子语义（与 [HitTarget] 不同）—— 包一整条
/// `Row` / `Wrap` 时，一排按钮仍是各自独立的语义节点。只该包在紧盒子外（若有
/// 中间层盒子也紧贴，那层外面同样要包）；父盒本身有富余高度时不需要它。
/// 真机 C4（v0.15.22，GlassDialog 动作区）补一课：**祖先盒子也会闸** ——
/// `Positioned → Align → Wrap` 两层都要套之外，外层 `Stack` / `Column` 若也正好
/// 在按钮视觉底边收口（如面板底内边距坐在它外面），下方扩展带仍会被那层拒掉；
/// 解法是让那层盒子把底边距纳入自己（见 `glass_dialog.dart` `_body`），不是再加透传。
///
/// ⚠️ 横向：紧 Row 里相邻可点件的间距小于两者光晕之和时，光晕会在**空白间隔**
/// 里相交（例：日历顶栏 40dp 圆钮 + 6dp 间距 → 两侧各伸 4dp，在 6dp 空白里
/// 重叠 2dp，不压任何视觉区）；`Row` 的命中顺序是从后往前，交由布局顺序决定
/// 谁先接住。间距不够的现场（两行窄档 32dp + 4dp）沿用既有 32dp 胶囊的 48dp
/// 光晕，不另开例外。
class HitTargetPassthrough extends SingleChildRenderObjectWidget {
  const HitTargetPassthrough({super.key, required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderHitTargetPassthrough();
}

/// [HitTargetPassthrough] 的渲染对象：尺寸 = child；正常命中失败时把原始坐标
/// 交给 child 的子级命中链（见 [HitTargetPassthrough]）。
class RenderHitTargetPassthrough extends RenderProxyBox {
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (super.hitTest(result, position: position)) return true;
    final RenderBox? c = child;
    if (c == null || size.isEmpty) return false;
    return c.hitTestChildren(result, position: position);
  }
}
