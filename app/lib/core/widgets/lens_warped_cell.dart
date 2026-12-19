import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../glass/liquid_lens.dart';
import '../glass/liquid_lens_controller.dart';

/// 「**这一格的内容被透镜边缘挤了一下**」—— 套在每一格外面的一层仿射变换。
///
/// 用户 2026-10-01：「滑块的彩虹边缘碰到图标时，图标和文字也应该适当扭曲」。
/// 底栏从 v0.10.4 起就有这段，v0.10.10 抽出来让**分段器**也用同一份 ——
/// 抄两份迟早走样，与 [LiquidLensController] 同一条理由。
///
/// 变换本身是纯函数 [lensIconWarp]，这里是它的 widget 外壳。这里只做三件事：
///
/// 1. **每帧只重建外面那层 `Transform`** —— `child` 由 `ListenableBuilder` 透传，
///    图标 / 文字那两个 widget 本身不重建（底栏那条的观感与开销都压在这上面）；
/// 2. **恒等就一层都不套** —— `Transform` 的 identity 也是要付代价的；
/// 3. 把「透镜中心在哪儿」的换算收在这里，调用点只报**这一格内容的中心**。
///
/// **它不读档位**（`liquidGlassActive`）—— 那是调用点的事，与本仓既有纪律一致。
///
/// ⚠️ **两处的坐标系不同构**，调用点报 [iconCenterX] 与 [itemW] 时要照自己那边算：
/// 底栏的格子是**内缩之后**排的（`pad + (i+0.5)×itemW`）；分段器的格子**铺满全宽**
/// （`(i+0.5)×内容宽÷格数`）。而 [itemW] 与 [lensPad] 永远是**透镜那一套**的
/// （`LiquidLensShape` 用的那个），两个数相减才有意义。
class LensWarpedCell extends StatelessWidget {
  const LensWarpedCell({
    super.key,
    required this.controller,
    required this.iconCenterX,
    required this.lensPad,
    required this.itemW,
    required this.halfWidth,
    required this.child,
  });

  final LiquidLensController controller;

  /// 这一格内容中心在**胶囊局部坐标**里的 x（与 `LiquidLensShape` 同一套坐标，
  /// 都从胶囊左缘量起，所以两个数可以直接相减）。
  final double iconCenterX;

  /// 透镜位置换算成 px 用的内边距（底栏 = `innerPad`，分段器 = `padChipV`）。
  final double lensPad;

  /// **透镜那一套**的每格宽度。
  final double itemW;

  /// 透镜的半宽，用**满升程**那个值 —— 它随升程只变 ~5%，不值得每帧再算一次；
  /// 而 `lensIconWarp` 的权重本来就是一条软的钟形。
  final double halfWidth;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      child: child,
      builder: (BuildContext context, Widget? child) {
        final ({double scaleX, double scaleY, double dx}) warp = lensIconWarp(
          iconCenterX: iconCenterX,
          lensCenterX: lensPad + controller.position * itemW,
          lensHalfWidth: halfWidth,
        );
        if (warp.scaleX == 1.0 && warp.dx == 0.0) return child!;
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..translateByDouble(warp.dx, 0, 0, 1)
            ..scaleByDouble(warp.scaleX, warp.scaleY, 1, 1),
          child: child,
        );
      },
    );
  }
}

/// 与 [LensWarpedCell] 同一套透镜边缘挤压，给**底栏挂件**用（v0.14.30）。
///
/// 底栏那三簇（雪帽 + 两端帽簇）画在胶囊玻璃外面一层，天然进不了
/// `LensWarpedCell`（它只包图标格）也进不了 `GlassRefract`（它采样的是背后已画
/// 好的内容）。这里把 `LiquidLensController` 接进来：透镜边缘扫过挂件时，挂件与
/// 图标一样被挤一下、朝外推、被顶起，并把 [OrnamentLensOptics]（权重 + 方向）
/// 交给调用点画冷暖色散鬼影。
///
/// 与 [LensWarpedCell] 的两处不同：
///   · **门控** `max(controller.motion, controller.dragging ? 1 : 0)` —— 挂件挂在
///     格与格之间而不是格中心，不门控的话静止时也在透镜边缘权重里、会被永久压扁；
///     静止 / 长按不动为 0（一层 `Transform` 都不套），拖动与换页滑行才有值；
///   · **不传 `child:`**：`builder` 每帧拿到新的光学参数重建挂件（挂件本身很小，
///     `CustomPainter` 只在权重 / 方向变了时重绘）。
///
/// 文件里不出现挂件的类型名、也不读档位 —— 名单与纪律同 [LensWarpedCell]。
class LensWarpedOrnament extends StatelessWidget {
  const LensWarpedOrnament({
    super.key,
    required this.controller,
    required this.centerX,
    required this.lensPad,
    required this.itemW,
    required this.halfWidth,
    required this.builder,
  });

  final LiquidLensController controller;

  /// 挂件中心在**胶囊局部坐标**里的 x（与 [LensWarpedCell.iconCenterX] 同一套）。
  final double centerX;

  /// 透镜位置换算成 px 用的内边距（底栏 = `innerPad`）。
  final double lensPad;

  /// 透镜那一套的每格宽度。
  final double itemW;

  /// 透镜满升程的半宽（`(itemW + lensLiftWidth) / 2`）。
  final double halfWidth;

  /// 每帧算完光学参数后重建挂件；权重为 0 时也要返回内容（恒等态）。
  final Widget Function(BuildContext context, OrnamentLensOptics optics) builder;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (BuildContext context, Widget? _) {
        final double gate = math.max(
            controller.motion, controller.dragging ? 1.0 : 0.0);
        final ({
          double scaleX,
          double scaleY,
          double dx,
          double dy,
          double weight,
          double dir,
        }) warp = ornamentLensWarp(
          centerX: centerX,
          lensCenterX: lensPad + controller.position * itemW,
          lensHalfWidth: halfWidth,
          gate: gate,
        );
        // 权重小到看不见（< 0.01）与「恒等」等价：弹簧落回 0 是渐近的，残余
        // 0.001 不该继续套一层 Transform / 画色散。
        final bool active = warp.weight >= 0.01;
        final Widget content = builder(
          context,
          (weight: active ? warp.weight : 0.0, dir: warp.dir),
        );
        if (!active) return content;
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..translateByDouble(warp.dx, warp.dy, 0, 1)
            ..scaleByDouble(warp.scaleX, warp.scaleY, 1, 1),
          child: content,
        );
      },
    );
  }
}

/// 与 [LensWarpedCell] **同一份算式、换一根轴** —— 给**竖着走**的透镜用。
///
/// 响铃页那枚「上滑关闭」的药丸是竖着走的，[LensWarpedCell] 的参数全是 x，套不上去。
/// 这里读的仍然是同一份纯函数 [lensIconWarp]，只把它的三个返回值换个轴用：位移落到
/// **dy** 上，两个缩放**互换** —— 因为「被挤」永远是**垂直于透镜运动方向**的那一根。
///
/// ⚠️ **[lensCenterY] 是个回调、每帧问一次**，不是值：透镜位置在这里由
/// `AnimationController` 驱动，只有重建时才算得出它（传值的话拿到的永远是上一帧）。
class LensWarpedVertical extends StatelessWidget {
  const LensWarpedVertical({
    super.key,
    required this.listenable,
    required this.itemCenterY,
    required this.lensCenterY,
    required this.halfHeight,
    required this.child,
  });

  /// 什么时候重算 —— 驱动透镜位置的**那一串** `Listenable` 的合并。
  final Listenable listenable;

  /// 这一块内容中心在**轨道局部坐标**里的 y（从轨道顶端量起、向下为正）。
  final double itemCenterY;

  /// 透镜中心，同一套坐标。**每帧问一次。**
  final double Function() lensCenterY;

  /// 透镜的半高，用**满升程**那个值 —— 与 [LensWarpedCell.halfWidth] 同一条理由：
  /// 它随升程只变一点点，而权重本来就是一条软的钟形。
  final double halfHeight;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: listenable,
      child: child,
      builder: (BuildContext context, Widget? child) {
        final ({double scaleX, double scaleY, double dx}) w = lensIconWarp(
          iconCenterX: itemCenterY,
          lensCenterX: lensCenterY(),
          lensHalfWidth: halfHeight,
        );
        if (w.scaleX == 1.0 && w.dx == 0.0) return child!;
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..translateByDouble(0, w.dx, 0, 1)
            ..scaleByDouble(w.scaleY, w.scaleX, 1, 1),
          child: child,
        );
      },
    );
  }
}
