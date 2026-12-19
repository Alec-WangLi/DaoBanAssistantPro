import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../design_tokens.dart';
import 'liquid_lens_metrics.dart';

/// 液态档的透镜：弹簧解算器（本文件）→ 水滴几何 → 渲染。
///
/// 这一层是**参数化**的：给它一帧的状态，它算出那一帧的形状；它**不读**
/// `liquidGlassActive` —— 档位判据只在 `features/home/` 里读（由
/// `test/liquid_scope_guard_test.dart` 守着）。这样它既能被单测直接驱动，
/// 也不会在没人留意的时候自己长到别的玻璃面上。

/// 一维阻尼谐振子。
///
/// 为什么不用 `TweenAnimationBuilder`：透镜要的不是「从 A 到 B 的一段补间」，
/// 而是两样补间给不了的东西 ——
///   · **速度**：拖动时形状要跟着速度拉伸（Q 弹），速度得从解算器里读；
///   · **过冲**：松手落回格子那一下要越过一点再回来，那才是「Q 弹」。
class LiquidLensSpring {
  LiquidLensSpring({
    required this.target,
    this.value = 0,
    this.velocity = 0,
    this.omega = AppTokens.lensSlideOmega,
    this.zeta = AppTokens.lensSlideZeta,
  });

  /// 固有频率（rad/s）与阻尼比。**可写** —— 提起与落下用两条不同的弹簧，
  /// 调用点在两个相位之间改这两个数（Apple 自己也是这么分的，见令牌表的说明）。
  double omega;
  double zeta;

  /// 当前位置与速度。都是公开可写的 —— 拖动时调用点会**直接**按住它们跟手走
  /// （那时不该再让弹簧插一脚），松手再交回给 [step]。
  double value;
  double velocity;
  double target;

  /// 一步积分允许的最大时间跨度。
  ///
  /// **掉帧时必须封顶**。两个理由，第二个才是硬的：① 按真实 dt 积分会让透镜在
  /// 卡顿的那一帧里「瞬移」过去；② 半隐式欧拉在 `dt > 2 / ω` 时就开始失稳，
  /// 而 `ω = 38` 那个门槛只有 **53ms** —— 现实里随便卡一下就跨过去了。
  /// 封顶的代价只是掉帧期间动画走得慢一点，那正是我们想要的。
  ///
  /// 值住在 `AppTokens` 里，因为**令牌守门不许 `lib/core/glass/` 出现
  /// `Duration(milliseconds: …)` 字面量**（`design_tokens_test`）。它不是过渡时长，
  /// 是积分步长的上限 —— 但守门扫的是写法，不是语义，所以照样得进令牌表。
  static const Duration maxStep = AppTokens.lensMaxStep;

  /// 静止判据：位移与速度都足够小。调用点据此决定还要不要再推帧
  /// （不推帧 = 这个控件一帧都不多画）。
  bool get isAtRest => (value - target).abs() < 0.01 && velocity.abs() < 1;

  /// 推进一步。半隐式欧拉：**先更新速度、再用新速度更新位置**。
  ///
  /// 不用显式欧拉（`value += velocity * dt` 之后再更新速度）：那个写法在
  /// 欠阻尼下会往系统里注入能量，几步就把弹簧积发散 —— 而发散的观感是
  /// 「透镜飞出去」，不是「有点抖」。
  void step(Duration dt) {
    final double capped =
        (dt.inMicroseconds < maxStep.inMicroseconds ? dt.inMicroseconds
            : maxStep.inMicroseconds) /
            1e6;
    final double damping = 2 * zeta * omega;
    final double a =
        -omega * omega * (value - target) - damping * velocity;
    velocity += a * capped;
    value += velocity * capped;
  }
}

/// 一帧的透镜速度（px/s，带符号）：**位置的真实帧间差分 ÷ 真实 dt**，再走一道低通。
///
/// 抽成纯函数，是为了让「**同一段位移在任何帧率下都算出同一个速度**」这条性质
/// 可以被直接断言 —— 它原来是被破坏的。
///
/// 破坏它的是分母上那个 `max(dt, 16ms)` 地板（本意只是防「除以一个极小的 dt」）：
/// **16ms 正好是一帧 60Hz**，于是在 120Hz（dt ≈ 8.33ms）上 dt 被抬到 16ms，
/// 算出来的速度**恒为真实值的一半**；而帧间隔一旦在 8.33 / 16.7 之间跳
/// （可变刷新率），同一个手指速度会算出两个不同的拉伸量 —— 那就是用户
/// 2026-10-01 说的「像帧率不够」。ticker 的时间戳不会是 0；真为 0 就返回上一帧的值，
/// 别拿一个假的 dt 去凑。
///
/// [deltaPage] 是位置变化，单位是「格」（与 [LiquidLensSpring.value] 同一套）。
double lensVelocityStep({
  required double deltaPage,
  required double itemW,
  required Duration dt,
  required double previous,
}) {
  final double seconds = dt.inMicroseconds / 1e6;
  if (seconds <= 0) return previous;
  final double raw = deltaPage * itemW / seconds;
  // 低通：原始帧间差分抖得厉害（拖动时位置是 1:1 从指针事件给的，事件不按帧到达）。
  return previous * 0.6 + raw * 0.4;
}

/// 一块玻璃的**轮廓**：四层光谱（环 / 两层光晕 / 外溢）与浮起阴影只认它，
/// **不认这个轮廓是怎么来的**。
///
/// 今天有两个实现：
/// · [LiquidLensShape] —— 单凸的那一族（胶囊 / 水滴 / 圆角方）：底栏、分段器、开关、
///   响铃页那枚药丸、日历那枚选中块都用它；
/// · `RangeBandOutline`（`features/calendar/calendar_range_band.dart`）—— 拖选那条
///   **水带**：多段圆角矩形的并集，不是凸形状，套不进上面那个模型。
///
/// 抽它出来是为了「材质只有一处实现」：四层光谱与阴影那些宽度 / 模糊 / 色相偏移，
/// 是七八轮迭代才定下来的数，抄第二份一定会走样。
abstract class LiquidLensOutline {
  /// 画布坐标里的轮廓（已含 `LiquidLens` 那 24px 画布余量对应的 `origin` 偏移）。
  Path paintPath(Offset origin);

  /// 「容器那条边被折进来」那一圈线（画布坐标）+ 它这一帧该有多实的 `fade`。
  /// `null` = 这一族没有这回事。
  ///
  /// 只有 [LiquidLensShape] 有：它依附的那个胶囊有一条 1px 的描边可以折。水带没有
  /// 容器，所以返回 null —— 那一层直接跳过。`fade` 与路径一起给，是因为它们是同一个
  /// 纯函数（`refractedCapsuleEdge`）的两个输出，分开算就等于算两遍。
  ({Path path, double fade})? refractedEdge(Offset origin);

  /// `shouldRepaint` 用的**值可比**指纹。
  ///
  /// 不能拿 `Path` 比（它没有值相等），也不能拿轮廓对象本身比（每帧都是新建的）——
  /// 那样「静止时也每帧重画一遍」。实现里用 Dart 记录（结构相等）当指纹。
  Object get outlineStamp;

  /// 光谱环／光晕／外溢那几层的门（**「动不动」，不是「多快」**）。
  double get motion;

  /// 亮峰锚在哪个方位（度；0 = 正右，顺时针）。
  double get motionAngleDeg;

  /// 四层光谱与浮起阴影的整体缩放（跟着控件尺寸走，见 [LiquidLensMetrics.rimScale]）。
  double get rimScale;
}

/// 透镜在**胶囊局部坐标**里的一帧几何。纯数据 + 纯函数，不依赖任何 widget。
///
/// 坐标原点 = 胶囊的左上角；`y = capsuleH / 2` 是竖直中轴。
///
/// **必须记住 [capsuleH]**：按住时透镜比胶囊高，`toPath()` 要竖直居中在那条中轴上
/// —— 按自己的 `height / 2` 居中的话，凸出会全部跑到下面去（上面一点不露）。
class LiquidLensShape implements LiquidLensOutline {
  LiquidLensShape._({
    required this.centerX,
    required this.width,
    required this.height,
    required this.capsuleH,
    required this.stretch,
    required this.motion,
    required this.motionAngleDeg,
    required this.movingRight,
    required this.rimScale,
    required this.cornerR,
  });

  /// 从手势状态算出这一帧的形状。
  ///
  /// [centerPage] 以「格」为单位、可为小数（跟手时是连续值）；[lift] 是升程
  /// 0..1；[velocity] 是 px/s，**带符号**（正 = 向右），只用来定方向与光谱环的门。
  /// [stretch] 是形变强度 0..1；不给就按瞬时速度现推（单测与「没有弹簧」的调用点
  /// 走这条），给了就用它 —— 底栏那条**弹簧驱动**的形变走这条。
  ///
  /// [motion] 是光谱环／光晕的门 0..1。同样：不给就按瞬时速度现推，给了就用它 ——
  /// 底栏那条**弹簧驱动**的渐入渐出走这条（用户 2026-10-01：「彩边出现得太突然了」）。
  ///
  /// [stretchY] 是**纵向**那一份形变 0..1，与 [stretch]（横向）配对。不给 = 0，
  /// 于是宽高两条算式逐字退回今天的样子（今天只有横向拉伸 + 纵向压扁）。
  /// 日历那枚块是**二维**走的（上下左右都是相邻的格子），所以按速度分量各拉各的。
  ///
  /// **这几个量必须分开**：形变要跟速度走（那是头大尾小），环的门要「一动就满」，
  /// 而亮度要有渐入渐出。拿同一个量喂三处就只能三选一 —— 而用户三轮说的正是
  /// 这三件事。
  factory LiquidLensShape.of({
    required double itemW,
    required double capsuleH,
    required double pad,
    required double centerPage,
    required double lift,
    required double velocity,
    double? stretch,
    double? stretchY,
    double? motion,
    double motionAngleDeg = spectralSweepRestAnchor,
    LiquidLensMetrics? metrics,
    double cornerR = double.infinity,
  }) {
    // 两个外扩量是**每个面各自的观感**（见 `LiquidLensMetrics` 的说明）。不给时用
    // 底栏那档的常量 —— 那正是抽共享件之前的行为，所以既有调用点的渲染一个像素都不变。
    final LiquidLensMetrics m = metrics ??
        const LiquidLensMetrics(
          protrude: AppTokens.navLensProtrude,
          liftWidth: AppTokens.lensLiftWidth,
        );
    // 形变强度 0..1：拉伸与压缩都用它一个量。不给就按瞬时速度现推 —— 用**这一面的**
    // 速度门，别用全局那个（否则 `LiquidLensMetrics.velocityRef` 的「每面各自的数」
    // 在这条路上就自相矛盾了）。
    final double s = (stretch ?? (velocity.abs() / m.velocityRef))
        .clamp(0.0, 1.0);
    // 纵向那一份形变。**不给 = 0** —— 于是下面那两条算式逐字退回今天的样子
    // （今天只有横向拉伸 + 纵向压扁，没有任何纵向拉长）。日历那枚块是二维走的，
    // 按速度分量各拉各的。
    final double sy = (stretchY ?? 0).clamp(0.0, 1.0);
    // 光谱环的门：**「动不动」，不是「多快」**（用户 2026-10-01：「一动就直接达到
    // 满效果」）。60px/s 就封顶，那以下按比例淡入只是为了慢速收尾时不眨一下。
    final double glow =
        (motion ?? (velocity.abs() / AppTokens.lensRingFullSpeed))
            .clamp(0.0, 1.0);
    // 外扩与形变都**加在/乘在基准尺寸上，不互相乘** —— 见下面 height 的说明。
    // 两个外扩量来自 [m]：底栏取「横向与纵向同量级」（纵横一起长才读得出体积），
    // 而开关取 `liftWidth: 0` —— 只长个儿不变宽（iOS 26 那种形状变化）。
    //
    // 横纵各一份形变：**沿运动方向拉长、垂直于运动方向收细**（面积近似守恒）。
    // `sy` 不给时两条算式逐字退回今天的样子。
    final double w = itemW *
            (1 + AppTokens.lensStretch * s - AppTokens.lensSquash * sy) +
        m.liftWidth * lift;
    // ⚠️ **凸出必须加在「压扁之后」的基准上，不许乘进形变里。**
    //
    // 原式 `(基准 + 2·凸出·lift) × (1 − 0.12·s)` 把压扁乘在了凸出上：lift=1 /
    // 700px/s 时高 63.4，而胶囊高 64 —— 透镜整个沉回胶囊里面，按住拖动时
    // 「一枚浮起来的玻璃滴」直接掉回「一枚躺着药丸」。**「按住」这个动作的全部
    // 读感就在那零点几个像素上。** 实测见 `test/liquid_lens_test.dart` 的扫描。
    final double h = (capsuleH - 2 * pad) *
            (1 + AppTokens.lensStretch * sy - AppTokens.lensSquash * s) +
        2 * m.protrude * lift;
    return LiquidLensShape._(
      centerX: pad + (centerPage + 0.5) * itemW,
      width: w,
      height: h,
      capsuleH: capsuleH,
      stretch: s,
      motion: glow,
      motionAngleDeg: motionAngleDeg,
      movingRight: velocity > 0,
      rimScale: m.rimScale,
      cornerR: cornerR,
    );
  }

  /// 透镜中心相对胶囊左缘的 x（含 [pad]）。
  final double centerX;

  /// 透镜的标称宽 / 高。**宽高是标称值**，实际轮廓的高度可能小于 [height]
  /// （见 [_cap] 的说明）。
  final double width;
  final double height;

  /// 它所依附的胶囊的高度。`toPath()` 竖直居中于它的中轴。
  final double capsuleH;

  /// 归一化形变强度 0..1，决定端头的不对称程度。
  final double stretch;

  /// 光谱环的门 0..1 —— **「在动」的程度，不是「多快」**。
  ///
  /// 和 [stretch] 分家是刻意的：形变要跟速度走（头大尾小），环却要「一动就满」。
  /// 喂同一个量就只能二选一 —— 而用户 2026-10-01 两次说的正是这两件事。
  @override
  final double motion;

  /// 光谱环／光晕的**亮峰在哪个方位**（度；0 = 正右，顺时针）。
  ///
  /// 默认 [spectralSweepRestAnchor]（225° = 左上）—— 那正是「光是从左上来的」，
  /// 也是四个既有调用点今天的样子。日历那枚块**飞过网格**时传的是运动方向：
  /// 前缘亮一档、尾缘暗一档（用户 2026-10-01 在方格子做不了「头大尾轻」之后
  /// 挑的那条路 —— 轮廓一个像素都不动，方向由光来承担）。
  ///
  /// 转的**只是亮峰在哪儿**：色相序列与 floor/span 都不动，所以最暗那一侧仍然有色。
  @override
  final double motionAngleDeg;

  /// 这一帧是否在向右移动（决定哪一端是「前缘」）。静止时为 false，
  /// 但那时两端半径相等，所以取哪一边都一样。
  final bool movingRight;

  /// 四层光谱与浮起阴影的**整体缩放**（见 `LiquidLensMetrics.rimScale`）。
  /// 1.0 = 底栏那一档，也就是那四个宽度被量出来的尺子。
  @override
  final double rimScale;

  /// **四角的圆角半径上限**。默认 `double.infinity` = 今天的行为（半径取到
  /// `min(高, 宽) / 2`，也就是一枚胶囊）。
  ///
  /// 给它一个比 `min(高, 宽) / 2` **小**的值，形状就从「胶囊」变成一枚**圆角方**
  /// （四角是真正的圆，不是被纵向拉长的椭圆）—— 日历那枚选中块要的正是这个：
  /// 它是格子（`radiusM` = 16），而不是一枚躺着的药丸。
  ///
  /// 给了也不一定走得到：`cornerR` 比半宽还大时（小窗 200×400 的格宽只有 21）
  /// 四角会互相吞掉，那时 `_cap` 把它钳回来、退回胶囊那两支 —— 形状仍然合法。
  ///
  /// 四个既有调用点都不传它，于是走的还是那两条老分支，**逐像素不变**。
  final double cornerR;

  /// 竖直中轴。透镜与胶囊**共用**这一条。
  double get centerY => capsuleH / 2;

  /// 端头圆的半径上限。
  ///
  /// 取 `min(高, 宽) / 2` 而不是 `高 / 2`，是**窄窗下的兜底**：透镜的宽是
  /// `itemW + 10·lift`，而小窗（200×400）里 `itemW` 只有 39 —— 按住时它反而
  /// 比高（60）还矮。水平胶囊在「宽 < 高」时**数学上不成立**（两个端头圆会
  /// 重叠，外公切线不存在），那时走 [toPath] 的竖直档（先按目标宽搭好、再纵向
  /// 拉伸）—— 形状仍然合法、仍然跟手、仍然有弹簧，**也照样凸出胶囊**。
  ///
  /// 注意 `_cap` 只在**横向档**直接当半径用；竖直档自己按宽度另算一份
  /// （见 `toPath` 里那段 —— 直接用 `_cap` 会让两端的圆互相吞掉）。
  ///
  /// 顺带一个好处：`leftRadius + rightRadius <= min(高, 宽) <= 宽` **恒成立**，
  /// 因此不需要另外再做一次钳制，也不存在「圆重叠」这个失败态。
  ///
  /// [cornerR] 比 `min(高, 宽) / 2` 小时取它 —— 那时四角不再相接，形状可以走
  /// [toPath] 的**圆角方**那一支（真圆角，不是被拉长的椭圆）。
  double get _cap =>
      math.min(cornerR, math.min(height, width) / 2);

  /// 前缘半径（运动方向上那一端）与后缘半径。
  ///
  /// 只有**后缘**变小，前缘保持满半径。计划里写的是「前缘 1.25×、后缘 0.85×」——
  /// 那样两端半径都会超过 `height / 2`，于是形状的实际高度大于 `height`，
  /// 「按住时高 = 基准 + 2×凸出」这条契约就守不住了。改成只收后缘，形状高度
  /// 恒等于 `2 × _cap`，不变量成立且不对称为 35%（观感与计划里那 40% 同量级）。
  double get _leading => _cap;
  double get _trailing => _cap * (1 - 0.35 * stretch);

  double get leftRadius => movingRight ? _trailing : _leading;
  double get rightRadius => movingRight ? _leading : _trailing;

  /// 端头圆在**横轴**（`capsuleH` 那一轴）上的实际半径 —— **横向档折边要的是这一对**。
  ///
  /// ⚠️ **别拿 [leftRadius] / [rightRadius] 去折边。** 那两个是**沿运动方向那一轴**
  /// 的半径；而在**竖直档**（`宽 <= 高`，即「比宽还高」的那些滴）里它们被
  /// `_cap = min(高, 宽) / 2` 钳住 —— 那道钳位是「两个端头圆不许互相吞掉」的兜底，
  /// 代价是它**永远够不到胶囊的边**。
  ///
  /// 竖直档那支**不用这一对**：它的凸出量直接由 `(高 − capsuleH) / 2` 给
  /// （见 [refractedCapsuleEdge]）—— 竖直档的端头圆半径是 `宽 / 2`，而折边那两条
  /// 边线躺在**竖直轴**的 `capsuleH` 两端，两者本来就不在同一个轴上。
  ///
  /// 横向档下 `_cap` 恰好就等于 `height / 2`（那一档只在 `宽 > 高` 时走到，
  /// 于是 `min` 取到的总是高），所以这一对**对底栏与分段器的渲染一个像素都不变**。
  double get leftCrossRadius => movingRight ? _trailingCross : _leadingCross;
  double get rightCrossRadius => movingRight ? _leadingCross : _trailingCross;

  double get _leadingCross => height / 2;
  double get _trailingCross => height / 2 * (1 - 0.35 * stretch);

  /// [LiquidLensOutline] 那一维（四层材质与形状解耦，见那个接口的说明）。
  ///
  /// 指纹取**恰好是今天三个 `shouldRepaint` 比的那五个字段** —— 一个不多一个不少，
  /// 所以「什么时候重画」这件事在这一抽里逐字没变。
  @override
  Object get outlineStamp => (centerX, width, height, leftRadius, rightRadius);

  @override
  Path paintPath(Offset origin) => toPath().shift(origin);

  /// 折边那两条线（胶囊上下沿各一条），合在一个 `Path` 里。
  ///
  /// 画法原先住在 `_LensBodyPainter` 里，搬过来时**逻辑一字未动**：判据仍由
  /// [refractedCapsuleEdge] 那个纯函数给（它的失败方式只有出图才看得见，所以
  /// 它单独可测），`fade` 也一并带出去给 painter 取 alpha。
  @override
  ({Path path, double fade})? refractedEdge(Offset origin) {
    final ({double xL, double xR, double bow, double fade})? e =
        refractedCapsuleEdge(this);
    if (e == null) return null;
    // ⚠️ `Path.shift` **不是变更操作**（它返回一条新的）—— 写成级联 `..shift(origin)`
    // 会把结果丢掉，折线整条画到胶囊外头去。
    final Path p = Path()
      ..addPath(
        Path()
          ..moveTo(e.xL, 0)
          ..quadraticBezierTo(centerX, e.bow, e.xR, 0),
        Offset.zero,
      )
      ..addPath(
        Path()
          ..moveTo(e.xL, capsuleH)
          ..quadraticBezierTo(centerX, capsuleH - e.bow, e.xR, capsuleH),
        Offset.zero,
      );
    return (path: p.shift(origin), fade: e.fade);
  }

  /// 轮廓：两端是**圆心同在水平中轴、半径可以不同**的圆，中间用两段**外公切线**
  /// 连起来。半径相等时退化成标准胶囊。
  ///
  /// 用闭式解而不是贝塞尔近似，是为了让「半径相等 ⇒ 就是胶囊」这条性质**精确**
  /// 成立 —— 单测据此直接断言，而近似写法只能断言「差不多」。
  Path toPath() {
    final double rl = leftRadius;
    final double rr = rightRadius;
    final double cy = centerY;
    final Offset c1 = Offset(centerX - width / 2 + rl, cy);
    final Offset c2 = Offset(centerX + width / 2 - rr, cy);
    final double d = c2.dx - c1.dx;

    // **圆角方档**（`cornerR` 给了个比半高小的值）：四角不相接，形状本来就
    // 不是胶囊 —— 直接按两个圆角半径搭一枚圆角方，四角是**真正的圆**。
    //
    // 走下面那两条老分支都不对：竖直那支会把半径**纵向拉长**成椭圆，贴在一张
    // `radiusM` 的卡片上，四角差那两三像素就够读成「没对齐」。
    // `cornerR = ∞`（今天那四个调用点）时 `2·_cap == min(高,宽)`，这条**永不进**。
    if (2 * _cap < math.min(width, height) - 0.01) {
      return _roundedRect(
          centerX: centerX, cy: cy, w: width, h: height, rad: _cap);
    }

    // **退化档：`宽 <= 高`**（独立审查抓出来的 Critical）。
    //
    // 这时水平胶囊**数学上不成立**：前后缘半径之差（`0.35·s·_cap`）恰好等于圆心距
    // `d`（`width − rl − rr`），于是 `mx` 正好是 **1** —— 外公切线塌成一条**竖线**，
    // 而右端那段圆弧的扫描角正好是 **2π**。**`Path.arcTo` 在扫描角为 2π 时什么都不
    // 画**（`sky_engine/lib/ui/painting.dart` 的文档写着），实测整条路径面积为 0、
    // `getBounds()` 退化成 `Rect.zero`：**透镜整个消失**，而死区边界由浮点舍入决定 ——
    // 表现是拖动中**一闪一没**。
    //
    // 哪些尺寸会掉进来：`itemW + 10·lift <= 52 + 20·lift`，也就是 `itemW` 小于约 62
    // 的窗口。**200×400 那个工装档（itemW 39）在 lift=1 时一半的速度都在死区里。**
    //
    // 改成**竖直的胶囊**：两个圆心落在竖直中轴、半径 = 目标宽 / 2 的**正圆**，
    // 中间用外公切线连（见 `_verticalCapsule`）。宽度与高度都保住 —— 于是「按住时
    // 凸出胶囊」这个信号在窄窗里照样成立，比退成一枚圆团更好（圆团会把高度一起丢掉）。
    //
    // ⚠️ **上一版是「按目标宽搭好、再纵向拉伸」**：那会把两端压成椭圆（开关 1.56 倍、
    // 药丸 1.91 倍）。用户 2026-11-05 直接点名：「按住拖动变大后形状是椭圆形，不好看。
    // 我想要它变成正好相切的两个半圆」。所以这里不再交两端半径 —— 正半圆的半径由
    // 短边定死，方向感交给光谱环。
    //
    // ⚠️ **上一版的上一版**并三个子路径还有个更贵的代价：填色对，**描边会把三段
    // 边界全画出来**，包括互相重叠的内部接缝。四层光谱全是描边，于是在钮的内部留下
    // 横线与内侧弧 —— 用户 2026-10-01：「彩边穿到滑块里边了，而且还不规则，也不贴边」。
    // 现在是一条**闭合子路径**，没有这个问题。
    if (width <= height) {
      return _verticalCapsule(
        centerX: centerX,
        cy: cy,
        w: width,
        h: height,
      );
    }

    final double mx = ((rl - rr) / d).clamp(-1.0, 1.0);
    final double my = math.sqrt(math.max(0.0, 1 - mx * mx));
    final double theta = math.atan2(my, mx);

    final Path p = Path()
      // 上切线：左圆 → 右圆
      ..moveTo(c1.dx + rl * mx, cy - rl * my)
      ..lineTo(c2.dx + rr * mx, cy - rr * my)
      // 绕过右端（角度从 −θ 走到 +θ，途中经过 0 = 最右点）
      ..arcTo(Rect.fromCircle(center: c2, radius: rr), -theta, 2 * theta, false)
      // 下切线：右圆 → 左圆
      ..lineTo(c1.dx + rl * mx, cy + rl * my)
      // 绕过左端（角度从 +θ 走到 −θ，途中经过 π = 最左点）
      ..arcTo(Rect.fromCircle(center: c1, radius: rl), theta,
          2 * (math.pi - theta), false)
      ..close();
    return p;
  }
}

/// 透镜给自己留的一圈画布余量。
///
/// **为什么需要**：`ClipPath` 与 `BackdropFilter` 都只在自己的**布局边界**内生效 ——
/// 透镜按住时会凸出胶囊，画布若就只有胶囊那一格大，凸出来的部分会被裁掉，而
/// 「凸出」正是这一档的全部。客观需要的余量是 `navLensProtrude − pad`（= 4px），
/// 这里给到 24 是留够动画期间的中间态，也免得将来调参刚好卡在边界上。
const double _lensCanvasPad = 24;

/// 液态档的那枚透镜：会凸出胶囊、会形变、边缘带彩色光的一枚玻璃滴。
///
/// **它是一个参数化的 widget** —— 给它一帧几何、一个升降程度、一个主色，它就把
/// 那一帧画出来。它**不读** `liquidGlassActive`（档位判据只在 `features/home/`
/// 里读，由 `test/liquid_scope_guard_test.dart` 守着），因此既能被单测直接驱动，
/// 也不会在没人留意的时候自己长到别的玻璃面上。
class LiquidLens extends StatelessWidget {
  const LiquidLens({
    super.key,
    required this.size,
    required this.outline,
    required this.lift,
    required this.isDark,
    required this.accent,
    this.fill,
    this.showRingCore = true,
    this.showRefractedEdge = true,
    this.spectral = true,
    this.restEdge = 0,
  });

  /// 它依附的那块胶囊的完整尺寸（局部坐标的边界，原点在胶囊左上角）。
  final Size size;

  /// 这一帧的几何（轮廓那一维是**协议**，见 [LiquidLensOutline]）。
  final LiquidLensOutline outline;

  /// ⚠️ **只对单凸那一族有效**（底栏 / 分段器 / 开关 / 响铃页那枚药丸 / 日历那枚选中块
  /// —— 也就是**全部既有调用点**）。它们的轮廓就是 [LiquidLensShape]，而二十来个既有
  /// 断言读的正是这一族才有的几何（宽高、圆心、两端半径）。
  ///
  /// 留着这个窄口子，是为了不把那些断言在一次重构里全搅进去；而拖选那条水带的轮廓
  /// **不是** `LiquidLensShape`，在它身上读这个会当场抛 —— 那种地方一律走 [outline]。
  LiquidLensShape get shape => outline as LiquidLensShape;

  /// 升程 0..1。**0 时一个像素都不画**（连阴影都不画）—— 这是「静止时不凸出」
  /// 与「与标准档逐像素相同」的保证。
  final double lift;

  final bool isDark;

  /// 主色：本体的渐变与（Task 7 的）光谱环都锚在它上面。
  final Color accent;

  /// 本体填充。不给 = `AppTokens.accentGradient(accent)`（主色玻璃滴）。
  ///
  /// 本体填充。**当前三个调用点都不传它**（底栏 / 分段器 / 开关都用默认的主色
  /// 渐变滴）；开关那枚 v0.10.9 时是白玻璃，v0.10.10 起改成主色滴就是为了与另两处
  /// 统一。留着这个参数是为了那种「压在淡染轨道上、主色滴会糊成一片」的场合。
  final List<Color>? fill;

  /// 压在轮廓上的那条白芯。**白本体的那一档要关掉它** —— 白上画白等于没画，
  /// 反而把轮廓读没了。
  final bool showRingCore;

  /// 把容器的边「折进来」那条线（见 [_LensBodyPainter._paintRefractedCapsuleEdge]）。
  ///
  /// 小控件上要关掉：它画的是**容器**的上下沿在透镜里的弯折，而开关的钮只有 22px
  /// 宽，那几道弧读起来是乱线。
  final bool showRefractedEdge;

  /// 那几层**画出来的**光谱（彩线 / 两层内晕 / 外溢）开不开。默认开。
  ///
  /// 底栏是唯一传 `false` 的地方，理由在 2026-11 那一轮的需求里定死：
  /// **判据是「对齐 iOS 26」**。真 iOS 的 UI 玻璃几乎没有虹彩 ——
  /// `liquid_glass_widgets` 给 iOS 26 那档甚至主动把色散校准成 0，它自己的注释写着
  /// 「真实的 iOS UI 玻璃几乎没有虹彩」；而本 App 的底色是刻意的极简黑白，
  /// 那圈彩虹只能**画**出来（见 `_paintSpectralRing` 的说明），于是它注定是装饰而
  /// 不是物理 —— 装饰就该为「像不像 iOS」让路。
  ///
  /// 关掉之后底栏那圈彩边的位置由**真折射**接手：`GlassRefract` 在容器边缘做逐像素
  /// 位移，三波长各偏一点点 —— 那是从背景里算出来的，不是画上去的。
  ///
  /// ⚠️ **默认 true，其余几处（分段器 / 开关 / 勾 / 响铃页药丸 / 日历块与水带）
  /// 一位都不动** —— 它们有「逐像素不变」的验收在，而且不在这轮范围内。
  final bool spectral;

  /// **静止时也画的那一圈边缘高光**（0 = 不画，默认）。
  ///
  /// 光谱那几层全被 `motion` 关着 ——「静止时一个彩色像素都没有」是 v0.10.7 为底栏
  /// 定的规矩，而底栏那枚旁边有图标与胶囊衬着、不缺这一圈。**落在深色页面上的独苗**
  /// 不一样：静止时它只是一块平色，读起来像漆不像玻璃 ——「响铃页那枚上滑关闭的
  /// 药丸」就是（用户 2026-10-01：「给它一档边缘高光，它会立刻读成玻璃」）。
  ///
  /// ⚠️ **默认 0，既有四处（底栏 / 分段器 / 开关 / 勾）一位都不动** —— 它们有
  /// 「逐像素不变」的验收在。0 时那一层**连加都不加**（不是画一层透明的）。
  final double restEdge;

  @override
  Widget build(BuildContext context) {
    const double m = _lensCanvasPad;
    final Size box = Size(size.width + 2 * m, size.height + 2 * m);
    const Offset origin = Offset(m, m);

    final Widget body = ClipPath(
      clipper: _LensClipper(outline: outline, origin: origin),
      child: CustomPaint(
        size: box,
        painter: _LensBodyPainter(
            outline: outline,
            origin: origin,
            isDark: isDark,
            accent: accent,
            fill: fill,
            showRingCore: showRingCore,
            showRefractedEdge: showRefractedEdge,
            spectral: spectral),
      ),
    );

    return Stack(clipBehavior: Clip.none, children: <Widget>[
      // ① 浮起阴影：**在裁剪之外**。被裁掉的阴影会被切平，读不出「浮起来」。
      Positioned(
        left: -m,
        top: -m,
        width: box.width,
        height: box.height,
        child: IgnorePointer(
          child: CustomPaint(
            painter:
                _LensShadowPainter(outline: outline, origin: origin, lift: lift),
          ),
        ),
      ),
      // ①b 外溢光晕：**同样在裁剪之外** —— 本体画不到轮廓外面（那正是「只往内散」
      // 的实现方式），所以往外那一份只能单开一层。
      Positioned(
        left: -m,
        top: -m,
        width: box.width,
        height: box.height,
        child: IgnorePointer(
          child: CustomPaint(
            painter: _LensGlowPainter(
                outline: outline,
                origin: origin,
                lift: lift,
                accent: accent,
                spectral: spectral),
          ),
        ),
      ),
      // ② 本体：被轮廓裁住。
      Positioned(
        left: -m,
        top: -m,
        width: box.width,
        height: box.height,
        child: IgnorePointer(child: body),
      ),
      // ③ 静止时也画的那圈边缘高光（见 [restEdge]）。**压在轮廓上**（内一半、
      // 外一半）—— 挂进本体那层 `ClipPath` 的话只剩内半边，读起来是一条内衬线。
      if (restEdge > 0)
        Positioned(
          left: -m,
          top: -m,
          width: box.width,
          height: box.height,
          child: IgnorePointer(
            child: CustomPaint(
              painter: _LensEdgePainter(
                  outline: outline, origin: origin, amount: restEdge),
            ),
          ),
        ),
    ]);
  }
}

/// **静止时也画的那一圈边缘高光**（见 [LiquidLens.restEdge]）。
///
/// 用**竖直渐变**（上亮下淡）而不是等宽纯白：与 `CapsuleRimPainter` 同一套读法，
/// 等宽白线会读成「贴了一圈贴纸」。
class _LensEdgePainter extends CustomPainter {
  const _LensEdgePainter({
    required this.outline,
    required this.origin,
    required this.amount,
  });

  final LiquidLensOutline outline;
  final Offset origin;

  /// 0..1 的浓度。
  final double amount;

  @override
  void paint(Canvas canvas, Size size) {
    final Path p = outline.paintPath(origin);
    canvas.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Colors.white.withValues(alpha: 0.40 * amount),
            Colors.white.withValues(alpha: 0.06 * amount),
          ],
        ).createShader(p.getBounds()),
    );
  }

  @override
  bool shouldRepaint(_LensEdgePainter old) =>
      old.amount != amount ||
      old.origin != origin ||
      // ⚠️ 这里原来只比三个字段（centerX / width / height），统一成 `outlineStamp`
      // 之后**变宽**了（多比了半径与圆角）。宽只会「偶尔多画一帧」，收窄才会留下
      // 「该画没画」的坑 —— 所以别为了「与今天逐字一样」把它拆回去。
      old.outline.outlineStamp != outline.outlineStamp;
}

/// **圆角方**（四角是真正的圆）—— 给 `cornerR` 比半高小的那些面用。
///
/// 与横向那支的闭式解**等价**（两个半径 r 的圆 + 平行于中轴的外公切线 = 圆角方），
/// 但这里直接按四段弧 + 四条直边搭：看得清，也不必再处理「切线塌成竖线」那类退化。
/// 与 [toPath] 另两条的差别是它**不受 `宽 <= 高` 的限制** —— 圆角方本来就允许
/// 高比宽大（日历的格子正是 52 × 81）。
///
/// ⚠️ **四个角共用一个半径，不收后缘。** 胶囊那族的「后缘半径 ×(1−0.35·stretch)」
/// 是给**端头**用的（那里的半径就是半高，收一点就看得出来）；圆角方上收半径只是
/// 把一个角磨尖，而它**必须与卡片的 `radiusM` 逐像素对齐** —— 差一档就是那两个角
/// 各露出一条月牙（v0.7.3 真机反馈的那一类）。
Path _roundedRect({
  required double centerX,
  required double cy,
  required double w,
  required double h,
  required double rad,
}) {
  final double l = centerX - w / 2;
  final double r = centerX + w / 2;
  final double t = cy - h / 2;
  final double b = cy + h / 2;
  return Path()
    ..moveTo(l + rad, t)
    ..lineTo(r - rad, t)
    ..arcToPoint(Offset(r, t + rad), radius: Radius.circular(rad))
    ..lineTo(r, b - rad)
    ..arcToPoint(Offset(r - rad, b), radius: Radius.circular(rad))
    ..lineTo(l + rad, b)
    ..arcToPoint(Offset(l, b - rad), radius: Radius.circular(rad))
    ..lineTo(l, t + rad)
    ..arcToPoint(Offset(l + rad, t), radius: Radius.circular(rad))
    ..close();
}

/// **竖直**的胶囊 —— 两个圆心落在竖直中轴、半径 = 宽 / 2 的**正圆**，中间用外公切线连。
///
/// 用户 2026-11-05：「按住拖动变大后，形状是椭圆形，不好看。我想要它变成正好相切的
/// 两个半圆」。于是这一档**不再纵向拉伸** —— 拉伸会把两端压成椭圆，拉伸系数
/// `h / w`（开关 42/27 = 1.56、响铃药丸 84/44 = 1.91），肉眼一眼就读出来。
///
/// ⚠️ **这一档因此不再表达「头大尾轻」。** 正半圆的半径被短边（宽）定死，两端必然
/// 同半径 —— 方向感交给光谱环（`motionAngleDeg` + 「一动就满」的 `motion`）。
/// 这是用户与独立审查都认过的代价，不是遗漏。
///
/// 边界：
///   · `宽 == 高` 时 `capY == 0`，两段半圆拼成一枚**正圆** —— 两条 `arcTo` 各扫 π，
///     不碰「`arcTo` 扫 2π 什么都不画」那个坑（见 [toPath] 顶上那段）。
///   · 200×400 小窗那档（`itemW 39`）也跟着从椭圆变胶囊：它是兜底档，
///     `test/alarm_ringing_liquid_test.dart` 的小窗用例重跑过。
Path _verticalCapsule({
  required double centerX,
  required double cy,
  required double w,
  required double h,
}) {
  final double r = w / 2;
  // 这一档的前提是 `h >= w`，所以 `capY >= 0`；等于 0 时两圆重合成正圆。
  final double capY = math.max(0.0, h / 2 - r);
  final Offset top = Offset(centerX, cy - capY);
  final Offset bottom = Offset(centerX, cy + capY);
  return Path()
    // 上圆的**左切点**，沿左边直边下去
    ..moveTo(centerX - r, cy - capY)
    ..lineTo(centerX - r, cy + capY)
    // 绕过下端：π → 0，**负向扫 π**（途中经过 π/2 = 最下点）
    //
    // ⚠️ **这里必须负向扫。** `dart:ui` 的弧长方向是「角度增大 = 朝 +y」，也就是
    // 屏幕上**顺时针**；从 π 正向扫到 2π 会绕到**上端**去（那是下端圆的顶部），
    // 路径于是塌成两条直边加两段内部弧，包围盒只有 `2·capY` 高 —— 2026-11-05
    // 实测踩过（探针：`bounds=(4, 5.5, 27, 24.5)`，而标称高 42）。
    ..arcTo(Rect.fromCircle(center: bottom, radius: r), math.pi, -math.pi, false)
    // 右切点，沿右边直边上来
    ..lineTo(centerX + r, cy - capY)
    // 绕过上端：0 → −π，途中经过 −π/2 = 最上点
    ..arcTo(Rect.fromCircle(center: top, radius: r), 0, -math.pi, false)
    ..close();
}

class _LensClipper extends CustomClipper<Path> {
  const _LensClipper({required this.outline, required this.origin});

  final LiquidLensOutline outline;
  final Offset origin;

  @override
  Path getClip(Size size) => outline.paintPath(origin);

  @override
  bool shouldReclip(_LensClipper old) =>
      old.outline.outlineStamp != outline.outlineStamp ||
      old.origin != origin;
}

/// 透镜浮起时投在胶囊上的影子。**升程为 0 时一个像素都不画**。
class _LensShadowPainter extends CustomPainter {
  const _LensShadowPainter({
    required this.outline,
    required this.origin,
    required this.lift,
  });

  final LiquidLensOutline outline;
  final Offset origin;
  final double lift;

  @override
  void paint(Canvas canvas, Size size) {
    if (lift <= 0.01) return;
    // 影子往下偏一点、越浮越深越散 —— 「浮起来」这件事几乎全靠它。
    // 偏移与模糊都跟着透镜尺寸缩：小控件上照 64 高那档的量投，会得到一圈比钮还大的
    // 灰晕（与彩边同一个毛病）。
    final double k = outline.rimScale;
    canvas.drawPath(
      outline.paintPath(origin).shift(Offset(0, (2 + 3 * lift) * k)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.08 + 0.14 * lift)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, (5 + 5 * lift) * k),
    );
  }

  @override
  bool shouldRepaint(_LensShadowPainter old) =>
      old.lift != lift ||
      old.origin != origin ||
      old.outline.outlineStamp != outline.outlineStamp;
}

/// **外溢光晕**：透镜轮廓**之外**那一圈彩色。
///
/// 必须是单独一层：本体挂在 `ClipPath` 底下，外面根本画不出来 —— 那正是「只往内散」
/// 的实现方式。这一层与浮起阴影同一层位（都在裁剪之外）。
///
/// 用户 2026-10-01：「往外也散一点」。真的折射会在玻璃边外侧留下一条亮边，
/// 代价是那枚水滴的轮廓会被一圈很淡的颜色裹住 —— 那是**有意**的。
///
/// 门与光谱环**共用**（`motion`）：不按就不散，静止时轮廓外一个彩色像素都没有。
class _LensGlowPainter extends CustomPainter {
  const _LensGlowPainter({
    required this.outline,
    required this.origin,
    required this.lift,
    required this.accent,
    required this.spectral,
  });

  final LiquidLensOutline outline;
  final Offset origin;
  final double lift;
  final Color accent;

  /// 见 [LiquidLens.spectral]。`false` 时这一层整个不存在（不是画一层透明的）。
  final bool spectral;

  @override
  void paint(Canvas canvas, Size size) {
    if (!spectral) return;
    if (outline.motion <= 0.05) return;
    final Path p = outline.paintPath(origin);
    final double k = outline.rimScale;
    canvas.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = AppTokens.lensGlowWidth * k
        ..maskFilter =
            MaskFilter.blur(BlurStyle.normal, AppTokens.lensGlowBlur * k)
        ..shader = spectralSweep(
          accent: accent,
          alpha: 0.28 * outline.motion,
          floor: 0.36,
          span: 0.64,
          pow2: false,
          anchorDeg: outline.motionAngleDeg,
          // 与里面那两层再错一个色相：三层叠起来才是「摊开的光谱」。
          hueLag: -12,
        ).createShader(p.getBounds()),
    );
  }

  @override
  bool shouldRepaint(_LensGlowPainter old) =>
      old.lift != lift ||
      old.accent != accent ||
      old.origin != origin ||
      // 彩边开不开**运行期会变**（底栏那圈是折射的替身：折射活不活着由
      // `liquidRefractionEnabled` 实时决定）。⚠️ 这条是**防御性正确**，不是被
      // 像素用例守着的那一类：这层光晕与本体在**同一个图层**里，本体一重绘整幅
      // picture 就重录了，所以删掉这一行没有任何用例会红（我试过）。留着是因为
      // 「painter 的每个入参都要进 shouldRepaint」这条纪律本身值钱 —— 哪天有人给
      // 光晕套一层 RepaintBoundary（比如为了单独做混合模式），它就是唯一的守门。
      old.spectral != spectral ||
      old.outline.outlineStamp != outline.outlineStamp ||
      old.outline.motion != outline.motion ||
      // 亮峰换了一侧也要重画：几何一模一样、光的方向在转（日历那枚块滑行时）。
      old.outline.motionAngleDeg != outline.motionAngleDeg;
}

/// 胶囊那条边被透镜**折进去**的那一帧几何。纯函数 —— `null` = 这一帧不画。
///
/// **为什么要有这个函数**：这段逻辑原先整个住在 painter 里，于是它的失败方式
/// （在哪些 (lift, 速度) 上不画）**只有出图才看得见**。抽出来之后它可以被扫一遍
/// 参数空间 —— 而扫出来的是一个硬缺陷：
///
/// 原早退条件是「**两个端头半径都**大于胶囊半高」，可速度一上来后缘半径
/// （`×(1 − 0.35·stretch)`）必然先掉下去，于是**整条折边被一票否决**。实测
/// lift=1 时超过约 150px/s 它就完全消失，而常态拖动是 300~1000px/s ——
/// 也就是说这个效果**只在「按住而且手指不动」时存在**，恰好是唯一不会去拖的状态。
///
/// 现在两处都改成连续的：
///   · 门开在「**至少一端**够到」（`reach = (高 − capsuleH) / 2 > 0`）；
///   · 够不到的那一端把半径**钳到刚好相切**，交点连续地退化成 0，而不是整条不画；
///   · 再按 [AppTokens.lensEdgeFade] 让不透明度**随凸出量淡入** —— 于是它既不会
///     在高速下开天窗，也不会「啪」地出现或消失。
({double xL, double xR, double bow, double fade})? refractedCapsuleEdge(
    LiquidLensShape shape) {
  final double cy = shape.centerY;
  // 凸出量 = 透镜每侧越过胶囊边界多少。**两个轴上是同一个数**：
  // 横向档的端头半径就是 `高 / 2`、竖直档的沿轴半高也是 `高 / 2`，两边都减
  // 胶囊半高 `capsuleH / 2`。写成一条是为了让两档不再各拿各的量算（竖直档原先
  // 借的是 `leftCrossRadius`，那是横向轴上的数，只是数值恰好相等）。
  final double reach = (shape.height - shape.capsuleH) / 2;
  if (reach <= 0) return null;

  // 钳到相切：`r = cy` 时 `sqrt(r² − cy²) = 0`，端点落在端头圆的竖直切线上。
  // 于是 r 从 cy 上方往下掉时，那一端是**连续地往回收**，不是整条消失。
  final double xL;
  final double xR;
  if (shape.width <= shape.height) {
    // **竖直档**：一枚两端半径 = `宽 / 2` 的**真胶囊**（`_verticalCapsule`）。
    // 边线（局部的 `y = 0` / `capsuleH`，距透镜中心 `cy`）切在哪儿：
    //   · 还没越过头顶那个圆的圆心（`cy <= (高 − 宽) / 2`）→ 切到的是**直边**，
    //     半宽就是 `宽 / 2`；
    //   · 越过去了 → 切在上/下正圆上，半宽 = `√(r² − d²)`，`d` = 越过圆心的量。
    //
    // ⚠️ **别再用椭圆那条 `宽 · √(1 − (2·cy / 高)²)`**：形状已经不是拉伸出来的
    // 椭圆了，那条算式会给出比实际窄一截的弦（药丸上 11.3，实际 15.1），折边
    // 就画在空气里。同理也不能用横向档那套：那里的圆心是 `centerX ± (宽/2 − r)`，
    // 而竖直档的半径比 `宽 / 2` 还大，两个圆心会跑到对方的另一侧。
    final double r = shape.width / 2;
    final double capY = math.max(0.0, (shape.height - shape.width) / 2);
    final double d = (cy - capY).clamp(0.0, r);
    final double half = math.sqrt(math.max(0, r * r - d * d));
    xL = shape.centerX - half;
    xR = shape.centerX + half;
  } else {
    final double rl = shape.leftCrossRadius;
    final double rr = shape.rightCrossRadius;
    final double sL = math.sqrt(math.max(0, rl * rl - cy * cy));
    final double sR = math.sqrt(math.max(0, rr * rr - cy * cy));
    xL = shape.centerX - shape.width / 2 + rl - sL;
    xR = shape.centerX + shape.width / 2 - rr + sR;
  }
  // 纯防御：可达区间（lift ≥ 0.6）里这个跨度约 35~74，够不着。
  if (xR - xL < 2) return null;

  return (
    xL: xL,
    xR: xR,
    // 鼓多少：凸出越多越明显，但封顶 —— 鼓过头就成了「透镜里有个钩子」。
    bow: math.min(8, reach * 0.9 + 3),
    fade: (reach / AppTokens.lensEdgeFade).clamp(0.0, 1.0),
  );
}

/// 透镜本体：主色**半透明**渐变 + 一圈白描边。
///
/// **用的就是标准档那枚滑块的同一套配方**（`AppTokens.accentGradient`）。这一条
/// 不只是好看：换成不透明主色会把导航选中项的白字对比度从 4.7~8.2 压到
/// 2.35~4.43 —— 五种主色在深色下**全部跌破 AA**（v0.10.1 的独立审查算出来的）。
class _LensBodyPainter extends CustomPainter {
  const _LensBodyPainter({
    required this.outline,
    required this.origin,
    required this.isDark,
    required this.accent,
    required this.fill,
    required this.showRingCore,
    required this.showRefractedEdge,
    required this.spectral,
  });

  final List<Color>? fill;
  final bool showRingCore;
  final bool showRefractedEdge;

  /// 见 [LiquidLens.spectral]。
  final bool spectral;

  final LiquidLensOutline outline;
  final Offset origin;
  final bool isDark;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final Path p = outline.paintPath(origin);
    canvas.drawPath(
      p,
      Paint()
        ..shader = (fill == null
                ? AppTokens.accentGradient(accent)
                : LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: fill!))
            .createShader(p.getBounds()),
    );
    // 静止时**连画都不画**：不是「画一层透明的」，而是这一整趟省掉。
    // 门用 `motion`（「在动」）而不是 `stretch`（「多快」）—— 见 `motion` 的说明。
    //
    // 底栏传 `spectral: false`：那圈彩虹是**画**出来的装饰，真 iOS 的玻璃没有它，
    // 而底栏这一档的真折射已经由 `GlassRefract` 接手（见 [LiquidLens.spectral]）。
    if (spectral && outline.motion > 0.05) {
      // 顺序要紧：**光晕在下、彩线在上**。反过来的话那条细线会浮在光晕外面，
      // 又读回「贴了一层彩带」。
      _paintHalo(canvas, p);
      _paintSpectralRing(canvas, p);
    }
    // 白色高光芯压在环上 —— **这一层是「读作光」的关键**：一条纯彩色的环读起来是
    // 「贴了一圈彩虹贴纸」，而「一圈被点亮的玻璃边」需要一条白芯把颜色挤到两侧去。
    // 浅色 0.85 → 0.70、宽 1.2 → 1.0（2026-10-01）：它自己也是一条硬边，收一档
    // 免得又把「彩带」的读感带回来。
    if (showRingCore) {
      canvas.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = AppTokens.lensRingCoreWidth * outline.rimScale
          ..color = Colors.white.withValues(alpha: isDark ? 0.28 : 0.70),
      );
    }
    // 白芯**不跟速度走**：它不是折射，是这块玻璃自己的边（标准档那枚滑块也有一条
    // 同样明度的白边）。收掉它的话静止时透镜就没有轮廓了。
    if (showRefractedEdge) _paintRefractedCapsuleEdge(canvas);
  }

  /// 胶囊那条边被透镜**折进去**。
  ///
  /// 真实折射应该是逐像素把底下的东西扭曲 —— 那要 shader，而且**要透镜在屏幕上的
  /// 绝对位置**（`ImageFilter.matrix` 的坐标空间永远是根坐标，四条探针验过：
  /// `Positioned` 的偏移、`Transform.translate`、`BackdropGroup` 都搬不动它）。
  /// 底栏外面又套着一层会动的 `QScale`，所以那条路不划算。
  ///
  /// 换成**自己画**：透镜凸出胶囊时，胶囊那条边在透镜里不再是直线，而是朝透镜
  /// 中心鼓一段。在 1px 的宽度上，这与真折射读起来是同一件事，而且完全可控。
  ///
  /// 这一帧**画不画、画多鼓、多淡**全由 [refractedCapsuleEdge] 那个纯函数定
  /// （它是可单测的，说明也在那边）。
  void _paintRefractedCapsuleEdge(Canvas canvas) {
    final ({Path path, double fade})? e = outline.refractedEdge(origin);
    if (e == null) return;

    final Paint stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      // 乘 `fade`：凸出 0 → lensEdgeFade 走 0 → 满。**这是「不再啪地出现」的
      // 全部依据** —— 门一开就给满亮度的话，观感还是断的。
      ..color = Colors.white
          .withValues(alpha: (isDark ? 0.45 : 0.62) * e.fade);
    // 几何在 `outline.refractedEdge` 那边（连画布坐标都搬好了）—— 这一层只管
    // 「用哪个颜色画」，因为 alpha 要看深/浅色。
    canvas.drawPath(e.path, stroke);
  }

  @override
  bool shouldRepaint(_LensBodyPainter old) =>
      old.outline.outlineStamp != outline.outlineStamp ||
      // **`motion` 必须比**：形状可以一模一样而环的明暗在变（同样的几何、
      // 速度从 0 到 60）。漏掉它，环就会卡在上一帧的亮度上不动。
      old.outline.motion != outline.motion ||
      // 同上：亮峰换侧而几何不变时也必须重画。
      old.outline.motionAngleDeg != outline.motionAngleDeg ||
      old.origin != origin ||
      old.isDark != isDark ||
      old.accent != accent ||
      !listEquals(old.fill, fill) ||
      old.showRingCore != showRingCore ||
      old.showRefractedEdge != showRefractedEdge ||
      old.spectral != spectral;
  /// **折射光晕**：同一条扫掠渐变，画得又宽又糊 —— 这是「光晕」而不是「彩带」的
  /// 全部来源。
  ///
  /// 用户 2026-10-01：「现在给我的感觉就像在这个滑块的边缘加了一层彩带一样。
  /// 我们想要的是加一层折射的光晕。」拆开就是四件事：等宽 → 从边缘**向内衰减**、
  /// 等亮 → 亮在边缘、**硬边** → 糊开、贴在表面 → 在玻璃**里面**。这一层办后三件，
  /// [AppTokens.lensRingWidth] 那条细线办「边缘那一下」。
  ///
  /// 它挂在本体那层 `ClipPath` 底下，所以外半边被裁掉 —— **只往轮廓里面散**。
  /// 往外那一份由 [_LensGlowPainter] 单开一层负责（本体画不到轮廓外面）。
  ///
  /// 两层、色相各偏一点（−30° 与 +22°）：真色散会把光谱**摊开**，同一处边缘能
  /// 同时看到相邻的两个色调。一层的话仍然只是「一个颜色一个位置」。
  void _paintHalo(Canvas canvas, Path p) {
    final Rect b = p.getBounds();
    final double k = outline.rimScale;
    canvas.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = AppTokens.lensHaloWidth * k
        ..maskFilter =
            MaskFilter.blur(BlurStyle.normal, AppTokens.lensHaloBlur * k)
        ..shader = spectralSweep(
          accent: accent,
          alpha: 0.42 * outline.motion,
          floor: 0.36,
          span: 0.64,
          pow2: false,
          anchorDeg: outline.motionAngleDeg,
          hueLag: -30,
        ).createShader(b),
    );
    canvas.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = AppTokens.lensHaloInnerWidth * k
        ..maskFilter =
            MaskFilter.blur(BlurStyle.normal, AppTokens.lensHaloInnerBlur * k)
        ..shader = spectralSweep(
          accent: accent,
          alpha: 0.52 * outline.motion,
          floor: 0.40,
          span: 0.60,
          pow2: false,
          anchorDeg: outline.motionAngleDeg,
          hueLag: 22,
        ).createShader(b),
    );
  }

  /// 光谱环：沿透镜轮廓走一圈**色相**，左上略亮。
  ///
  /// **为什么是「画」而不是「算」**：色散只把**已经存在**的颜色分开 —— 主色是青的，
  /// 折射出来的还是青的，变不出彩虹。iOS 底栏那圈彩虹来自它背后那块彩色背景
  /// （照片、图标、彩色内容），而本 App 的底色是刻意的极简黑白。想在这里看见彩色，
  /// 只能画出来。这也正是 `liquid_glass_widgets` 给 iOS 26 那档校准**主动把色散关成
  /// 0** 的原因（它自己的注释写着「真实的 iOS UI 玻璃几乎没有虹彩」）—— 我们比它
  /// 更显眼，因为我们是**刻意**让它显眼的。
  ///
  /// 颜色锚在 `accent` 的**色相**上：绕一圈走**满 360°**（2026-10-15 之前是 300°，
  /// 那会在正右方留一道 60° 的硬边，见 [spectralSweep] 里那段），于是它既
  /// 「五颜六色」又始终属于这个主题。
  void _paintSpectralRing(Canvas canvas, Path lensPath) {
    canvas.drawPath(
      lensPath,
      Paint()
        ..style = PaintingStyle.stroke
        // 跟着透镜尺寸缩（见 `rimScale`）：不缩的话这条 2.4px 的线在小钮上会与那两层
        // 光晕一起把钮整个盖住。
        ..strokeWidth = AppTokens.lensRingWidth * outline.rimScale
        ..shader = spectralSweep(
          accent: accent,
          // **整体乘的是「动不动」而不是「多快」**（用户 2026-10-01：「彩色边缘
          // 不明显，还是恢复成一动就直接达到满效果吧」）。乘的是 `motion` 而不是
          // `stretch` —— 形变要跟速度走，彩边只问「在不在动」。
          alpha: outline.motion,
          // 底面 0.58：原来是 `0.06 + 0.86·toward²`，右下那两个方向实际只有
          // 0.06~0.08 —— 等于没有颜色（用户 2026-10-01：「只有左边和上边有彩边，
          // 右边和下边缘都没有」）。抬上来之后**四面八方都有色**，左上只是略亮。
          floor: 0.58,
          span: 0.42,
          pow2: true,
          // 亮峰跟着这一帧的方向走（不给就是 225°，与既有四个调用点一致）。
          anchorDeg: outline.motionAngleDeg,
        ).createShader(lensPath.getBounds()),
    );
  }
}

/// 那圈光谱**不给方向**时的锚点（度）：225° = 左上。
///
/// 理由见 [spectralSweep]（「光是从左上来的」）。它现在是一个常量而不是写死在
/// 算式里的数，是因为日历那枚块滑行时要让亮峰**跟着运动方向走** ——
/// 而**不给方向的调用点必须一个像素都不变**，所以默认值就是它。
const double spectralSweepRestAnchor = 225;

/// 沿透镜轮廓走一圈的**色相**渐变 —— 光谱环、两层光晕、外溢那一层共用同一份。
///
/// `SweepGradient` 的角度从 **+x（正右）** 起算、屏幕上顺时针，于是
/// `t = 0` 是右边、`0.25` 下、`0.5` 左、`0.75` 上。亮度峰值默认锚在 **225°（左上）**
/// （[spectralSweepRestAnchor]），因为光是从左上来的。
///
/// **[floor] / [span] 决定「最暗那个方向有多亮」，而这一对数是踩过坑的。**
/// 原先是 `0.06 + 0.86·toward²`，`toward` 峰值锚在 225° **且又平方一次** ——
/// 代进八个方位：左上 **0.92** / 左 0.69 / 上 0.69 / 右上 0.28 / 左下 0.28 /
/// 右 **0.08** / 下 **0.08** / 右下 **0.06**。后三档等于没有颜色。
///
/// 用户 2026-10-01 报的「不管往左滑还是往右滑，感觉只有左边和上边有彩边」就是它，
/// 而且**与往哪边滑无关**（用户观察到的正是这一点）—— 这圈颜色画在**固定的屏幕
/// 方位**上，不跟运动方向走。护栏在 `test/liquid_lens_test.dart` 的
/// 「彩边四面八方都有颜色」。
///
/// [hueLag] 是相对主色的整体色相偏移，用来把两层光晕**错开成光谱**。
///
/// [anchorDeg] 是**亮峰在哪个方位**。给它一个运动方向，那圈光就朝前亮、朝后暗
/// （日历那枚块飞过网格时用的就是它）。转的**只是亮峰在哪儿**：色相序列、[floor] /
/// [span] 一个字不动 —— 而且因为最暗那一侧仍有 [floor]，转起来**不会**把某一侧
/// 转成空的（那正是上面那个坑）。
SweepGradient spectralSweep({
  required Color accent,
  required double alpha,
  required double floor,
  required double span,
  required bool pow2,
  double hueLag = 0,
  double anchorDeg = spectralSweepRestAnchor,
  int steps = 24,
}) {
  final HSLColor base = HSLColor.fromColor(accent);
  final List<Color> colors = <Color>[];
  final List<double> stops = <double>[];
  for (int i = 0; i <= steps; i++) {
    final double t = i / steps;
    final double toward =
        (1 + math.cos((t * 360 - anchorDeg) * math.pi / 180)) / 2;
    final double w = pow2 ? toward * toward : toward;
    colors.add(HSLColor.fromAHSL(
      (floor + span * w).clamp(0.0, 1.0) * alpha,
      // **走满 360°，不是 300°。** `SweepGradient` 的 `t = 0` 与 `t = 1` 落在
      // **同一个屏幕方位**（正右方），走 300° 会让那里留一道 60° 的色相硬边 ——
      // 真机上沿轮廓量到那一步跳 **62°**，而别的地方每 5° 只有 0~11°。用户
      // 2026-10-15 的原话就是「右边两个颜色的交界处过渡不自然，像是被一刀切了一样」。
      // 走满一圈之后两端同色，边就不存在了。
      //
      // **别改成往复活（0°→300°→0°）**：那也接得上，但色相在轮廓上会变成镜像对称的，
      // 读起来像两半拼的。也别把接缝「挪到最暗处」—— 接缝那一点的亮度是
      // `floor + span × 0.0214` ≈ 满亮的 59%，本来就不暗，挪到哪都一样看得见。
      (base.hue + hueLag + 360 * t) % 360,
      base.saturation.clamp(0.55, 0.95),
      0.66,
    ).toColor());
    stops.add(t);
  }
  return SweepGradient(colors: colors, stops: stops);
}

/// 胶囊那一圈**方向性边光**。
///
/// 从 `glass.dart` 搬过来的（v0.10.3）：那一版里它和一个 painter 画透镜本体混在一起，
/// 而透镜现在已经由 [LiquidLens] 负责 —— 留下的只有「静止的玻璃面上那圈光」。
///
/// 一圈**方向性**描边（左上高光 → 右下收边）。浅色档的配方是「左上高光 + 右下轻收」
/// 而不是「一圈白」—— 白光照白底**结构性地**看不见，这是量出来的。
///
/// ⚠️ **它原来还画第二条东西：「光跟随滑块」的亮带**（滑块所在那一段胶囊边亮起来，
/// 深色下白 @0.95 + 模糊 3 + 加宽 1.4 倍）。2026-10-01 拆掉了 —— 用户原话：
/// 「中间边缘怎么都会发光啊？尤其是在深色模式下很明显」。它在这几个面上都不成立：
/// 滴几乎填满胶囊高，亮带只剩**溢出到胶囊外**的那半截能看见，读起来像「边缘漏了个
/// 光斑」；而它本来想提示的「药丸在哪儿」本来就不需要提示，药丸自己就是画面里最大
/// 那块颜色。护栏见 `test/liquid_track_test.dart` 的「边光是水平均匀的」。
class CapsuleRimPainter extends CustomPainter {
  const CapsuleRimPainter({
    required this.radius,
    required this.isDark,
    this.compact = false,
  });

  final double radius;
  final bool isDark;

  /// 小控件（底栏胶囊）用更细的一圈：同一个宽度在小控件上相对更显眼。
  final bool compact;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;
    final double width = AppTokens.glassRimProbeWidth(isDark, compact: compact);
    final RRect rrect = RRect.fromRectAndRadius(
      rect.deflate(width / 2),
      Radius.circular(radius),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        // **轴是竖直的，不是对角。** 对角那版（`topLeft → bottomRight`）在近方形的
        // 卡片上读作「左上高光 + 右下收边」—— 它本来就是照卡片量的；但在 6:1 的
        // 底栏胶囊上渐变轴几乎就是水平的，于是退化成**左端纯白、右端 10% 黑**。
        // 实测（浅色 / 液态档 / 底栏）：左缘 `rgb(251,250,251)`、
        // 右缘 `rgb(203,199,204)` —— 就是用户报的「左边很浅、几乎看不清胶囊，
        // 右边有镜片效果」。
        //
        // 竖直之后 t 只跟 **y** 有关，**左右结构性地完全一致**，且与宽高比无关。
        // 别改回对角 —— `test/glass_tier_test.dart` 里有一条光栅化护栏钉着。
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const <double>[0.0, 0.45, 1.0],
          colors: AppTokens.glassRimProbe(isDark),
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(CapsuleRimPainter old) =>
      old.radius != radius ||
      old.isDark != isDark ||
      old.compact != compact;
}

/// 「这一点离透镜边缘有多近」的钟形权重（峰值在 t = 1，也就是透镜轮廓上）。
///
/// 从 [lensIconWarp] 里抽出来给挂件共用：两处必须同一条钟形，否则图标和挂在
/// 同一处的铃会出现「一个被挤、一个不挤」的错位。权重 < 0.01 一律当 0（看不见的
/// 值不配造一个矩阵）。半宽非正返回 0 —— 调用点不用判。
double lensRimWeight({
  required double centerX,
  required double lensCenterX,
  required double lensHalfWidth,
}) {
  if (lensHalfWidth <= 0) return 0.0;
  // t = 到透镜中心的距离 ÷ 半宽。**t = 1 就是透镜的边缘。**
  final double t = (centerX - lensCenterX).abs() / lensHalfWidth;
  final double u = (t - 1) / AppTokens.lensIconRingSigma;
  final double w = math.exp(-u * u);
  return w < 0.01 ? 0.0 : w;
}

/// 一枚图标（连同它下面那行文字）被**透镜边缘**影响的那一帧。
///
/// **峰值在边缘、不在中心**（用户 2026-10-01 指出的）：厚透镜**中间是平的**、
/// 只有边缘那圈曲率在折光 —— 一块平板玻璃压上去什么都不扭曲。所以图标躺在透镜
/// 正中时几乎不变形，进到内部之后反而看得清；只有**透镜的边缘（那圈彩边）扫过
/// 它**的时候才被挤一下。开源实现里那个 `circle` 衰减曲线的注释写的就是这件事
/// （「峰值在 rim，做那种利落的压缩环」）。
///
/// 纯函数，好单测。返回的是要套在这个图标上的仿射参数：
/// 横向压扁 / 纵向拉长（面积近似守恒 = 「被挤过去」），再朝远离透镜中心的方向推。
({double scaleX, double scaleY, double dx}) lensIconWarp({
  required double iconCenterX,
  required double lensCenterX,
  required double lensHalfWidth,
}) {
  final double w =
      lensRimWeight(centerX: iconCenterX, lensCenterX: lensCenterX, lensHalfWidth: lensHalfWidth);
  // 权重小到看不见就别造一个几乎恒等的矩阵 —— 那会让这个图标每帧都重绘。
  if (w <= 0) return (scaleX: 1.0, scaleY: 1.0, dx: 0.0);
  final double pinch = AppTokens.lensIconPinch * w;
  return (
    scaleX: 1 - pinch,
    scaleY: 1 + pinch,
    dx: (iconCenterX >= lensCenterX ? 1 : -1) * AppTokens.lensIconPush * w,
  );
}

/// 挂件那一层要的「透镜光学」参数：色散强度 [weight]（0..1）与方向 [dir]（±1，
/// 远离透镜中心的那一侧）。
typedef OrnamentLensOptics = ({double weight, double dir});

/// 底栏挂件版的透镜边缘挤压（v0.14.30）：与 [lensIconWarp] 同一条钟形
/// （[lensRimWeight]），但多两件事：
///
/// 1. **门控 [gate]**：图标天生立在格中心，t≈0 权重本来就见底；挂件却挂在格与格
///    之间甚至格中心上方（420 屏：雪帽中心离中间两格的透镜中心只有半格），不门控
///    的话静止时就被永久压扁。调用点传 `max(motion, dragging)` —— 静止 / 长按不动
///    为 0（恒等），拖动与换页滑行时为 1；
/// 2. **弱化 + 顶起 + 色散**：力度乘 [AppTokens.ornamentLensStrength]、往上顶
///    [AppTokens.ornamentLensLift]，并把 [weight] / [dir] 回传给调用点画冷暖色散鬼影。
///
/// 纯函数，好单测。[gate] ≤ 0、权重为 0 或半宽非正时返回恒等。
({
  double scaleX,
  double scaleY,
  double dx,
  double dy,
  double weight,
  double dir,
}) ornamentLensWarp({
  required double centerX,
  required double lensCenterX,
  required double lensHalfWidth,
  required double gate,
}) {
  const ({double scaleX, double scaleY, double dx, double dy, double weight, double dir})
      identity = (
    scaleX: 1.0,
    scaleY: 1.0,
    dx: 0.0,
    dy: 0.0,
    weight: 0.0,
    dir: 1.0,
  );
  final double g = gate.clamp(0.0, 1.0);
  if (g <= 0) return identity;
  final double w = lensRimWeight(
      centerX: centerX, lensCenterX: lensCenterX, lensHalfWidth: lensHalfWidth);
  if (w <= 0) return identity;
  final double weight = (w * g).clamp(0.0, 1.0);
  final double pinch =
      AppTokens.lensIconPinch * AppTokens.ornamentLensStrength * weight;
  final double dir = centerX >= lensCenterX ? 1.0 : -1.0;
  return (
    scaleX: 1 - pinch,
    scaleY: 1 + pinch,
    dx: dir * AppTokens.lensIconPush * weight,
    dy: -AppTokens.ornamentLensLift * weight,
    weight: weight,
    dir: dir,
  );
}

/// [lensIconWarp] 的**二维版** —— 给**四面八方都相邻**的格子用（日历的月历网格）。
///
/// 一维版只认 x（底栏与分段器那种「一排」的控件），日历里透镜是**二维**走的：
/// 它斜着穿过两格中间时，右边那格的日期被往右挤、下面那格的被往下挤。所以两件事
/// 要换：
///   · **距离**换成**椭圆归一化距离** `t = √(((cx−lx)/hw)² + ((cy−ly)/hh)²)` ——
///     `t = 1` 仍然正好落在透镜轮廓上（与一维版同一个语义，权重也是同一条钟形）；
///   · **方向**换成**径向**：沿「格子中心 → 透镜中心」的反方向压扁 + 推开，即
///     `angle = atan2(dy, dx)`，调用点按
///     `translate(dx,dy) ∘ rotate(angle) ∘ scale(scaleRadial, scaleTangent) ∘ rotate(−angle)`
///     拼矩阵。
///
/// **一维版是它在 `dy = 0` 时的特例**（`angle = 0`、两个缩放与位移逐一相等）——
/// 底栏那四处一个字都不改，靠的就是这条，`liquid_lens_test` 里有用例逐点比。
///
/// 纯函数，好单测。`hw` / `hh` 传**满升程 + 满形变**时的半宽半高：一维版也是这么
/// 干的（「它随升程只变一点点，而权重本来就是一条软的钟形」）。
({double scaleRadial, double scaleTangent, double dx, double dy, double angle})
    lensIconWarp2d({
  required double itemCenterX,
  required double itemCenterY,
  required double lensCenterX,
  required double lensCenterY,
  required double lensHalfWidth,
  required double lensHalfHeight,
}) {
  // 半宽半高非正（还没布局 / 退化档）就什么都不做 —— 别让调用点去判。
  if (lensHalfWidth <= 0 || lensHalfHeight <= 0) {
    return (
      scaleRadial: 1.0,
      scaleTangent: 1.0,
      dx: 0.0,
      dy: 0.0,
      angle: 0.0,
    );
  }
  final double ddx = itemCenterX - lensCenterX;
  final double ddy = itemCenterY - lensCenterY;
  // 椭圆归一化距离：**除以各自的半轴**再取模长 —— t = 1 就是透镜的那圈轮廓。
  final double t = math.sqrt(
      (ddx / lensHalfWidth) * (ddx / lensHalfWidth) +
          (ddy / lensHalfHeight) * (ddy / lensHalfHeight));
  final double u = (t - 1) / AppTokens.lensIconRingSigma;
  final double w = math.exp(-u * u);
  // 权重小到看不见就别造一个几乎恒等的矩阵 —— 那会让这一格每帧都重绘。
  if (w < 0.01) {
    return (
      scaleRadial: 1.0,
      scaleTangent: 1.0,
      dx: 0.0,
      dy: 0.0,
      angle: 0.0,
    );
  }
  final double pinch = AppTokens.lensIconPinch * w;
  final double push = AppTokens.lensIconPush * w;
  final double angle = math.atan2(ddy, ddx);
  return (
    scaleRadial: 1 - pinch, // 沿径向压扁
    scaleTangent: 1 + pinch, // 垂直方向拉长
    // 朝**远离透镜中心**的方向推。`dy = 0` 时 cos/sin 恰好给出与一维版同号的位移。
    dx: push * math.cos(angle),
    dy: push * math.sin(angle),
    angle: angle,
  );
}
