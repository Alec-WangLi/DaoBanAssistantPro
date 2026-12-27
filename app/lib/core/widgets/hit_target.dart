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
