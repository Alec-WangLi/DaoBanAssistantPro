import 'package:flutter/material.dart';

import '../design_tokens.dart';
import '../app_motion.dart';
import '../nav_tokens.dart';
import '../glass/glass.dart';
import '../glass/liquid_lens_controller.dart';
import '../glass/liquid_lens_metrics.dart';
import '../haptics.dart';
import 'hit_target.dart';
import 'liquid_track.dart';

/// 玻璃开关：圆钮 + 玻璃轨道 + Q弹回弹。
///
/// 用于替换系统 Switch / Checkbox，统一「液态玻璃 + Q弹」设计语言。
///
/// **两条档位两棵树**（与底栏、分段器同一套写法）：关掉液态玻璃时走 [_buildStandard]，
/// 与加这一档之前**逐像素相同**。置灰（[enabled] `false`）**一律走标准档那棵** ——
/// 它的语义是「这台机器打不开那个效果」，与「那个效果作用于哪里」无关。
///
/// ## 液态档这一棵长什么样
///
/// 轨道**玻璃化**（`GlassBlur` + `navFill` / `navBorder`），**开的时候**在玻璃里叠一层
/// 主色淡染表示「已打开」。钮是一枚**主色玻璃滴** —— 与底栏、分段器**同一件东西**
/// （用户 2026-10-01：「颜色变浅了，尤其是跟主题模式等，有明显的颜色差别。理论上
/// 它们应该都是一样的」；原来它是白球，材质与另两处根本不同）。
///
/// 升程也**与另两处统一**（`LiquidLensMetrics.forCapsule`，纵横一起长）。
/// v0.10.9 那版传的是 `protrude: 8, liftWidth: 0`「只长个儿」—— 那一版是照用户
/// 当时「参考 iOS 26 往纵向放大」做的，2026-10-01 他自己推翻了：
/// 「你参考底部导航栏那个滑块……还是优先把它统一起来」。
class GlassSwitch extends StatefulWidget {
  const GlassSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.activeColor,
    this.width = 56,
    this.height = 30,
    this.enabled = true,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final Color? activeColor;
  final double width;
  final double height;

  /// 置灰并不可交互。给「这台设备不支持」的场景用（见「我的 → 外观 → 液态玻璃」
  /// 在低内存机器上的处理）—— 那时候开关若还能拨动，用户会得到一个「拨了没反应」
  /// 的开关，比直接说不可用更糟。
  ///
  /// ⚠️ **它没有跟着液态档一起回退，是有意的**（v0.10.3 把液态档收拢到底栏）：
  /// 「这台机器打不开那个效果」与「那个效果作用于哪里」无关，低内存机器上那一行
  /// 仍然是灰的。护栏在 `test/glass_switch_test.dart`。
  final bool enabled;

  @override
  State<GlassSwitch> createState() => _GlassSwitchState();
}

class _GlassSwitchState extends State<GlassSwitch>
    with SingleTickerProviderStateMixin {
  /// 开关这一枚的四个数（用户 2026-10-01 拍的板）。
  ///
  /// ⚠️ **写死的，不再跟 `widget.height` 走。** 全仓九个调用点都用默认的 56 × 30
  /// （没人传过 `height`），而 `velocityRef` 是绝对速度（px/s）、`liftWidth: -2`
  /// 也是绝对值 —— 它们本来就没法按高度等比推出来，留着 `forCapsule` 只会给出
  /// 一个「看起来会自适应、其实一半是硬的」的假象。要改尺寸的话这四个数一起重算。
  static const LiquidLensMetrics _metrics = LiquidLensMetrics(
    // 纵向拉长：满升程 **27 × 42**（基准 24 + 每侧 9）。42 这个高度是用户
    // 2026-11-05 明确留下的（当时给的另一个候选是 32 高），理由是「液态玻璃的
    // 统一理念：底栏的滑块也是按住拖动时放大、超出底栏」。别拿底栏的比例来套 ——
    // 底栏是 52 的钮每侧探出 4（7.7%），这里是 24 的钮探出 6（25%）；差在**内缩**
    // 上，`protrude` 是从内缩后的基准量的（底栏内缩 6，开关只内缩 `padChipV` = 3）。
    // 按底栏那个比例收，开关每侧只越过槽边 3dp = 9 物理像素（3x），比底栏的
    // 12 像素还弱 —— 钮看着根本没提起来。
    //
    // 因此下限是一条**绝对值**规则、不是百分比：**每侧至少越过容器边 4dp**。
    // 底栏现在是 4、这里是 6，都过；把这行收到 6（越出 3dp）就红 —— 由
    // `test/liquid_lift_clearance_test.dart` 盯着（那条用例分别钉「≥ 4」的规则
    // 与「底栏 4 / 开关 6」的现状，往上调不算违规，往下调才报错）。
    protrude: 9,
    // 满升程 27 × 42。**这个数现在只管「钮拉多长」。**
    // v0.10.10 那一版它连「上下有多尖」一起管：端头是被纵向拉长的椭圆，顶点曲率
    // 半径 = 宽² ÷ (2 × 高) —— `-2` 时只有 6.3（用户 2026-10-01 真机：「上下有点
    // 尖尖的」），`+2` 回到 8.7，取 +2。2026-11-05 用户点名「按住拖动变大后是椭圆，
    // 我要正好相切的两个半圆」，端头已改成半径 = 宽 / 2 = 13.5 的**真半圆**，
    // 尖不尖不再由这个数决定（直边 42 − 27 = 15）。
    liftWidth: 2,
    // 彩边：内晕往轮廓里伸进去的**占比**与底栏对齐。底栏 8%，而 `30/64 = 0.469`
    // 时开关是 16%（钮只有 23 宽，同一份绝对宽度占掉两倍）。
    rimScale: 0.25,
    // 一格只有 25px，全局 900 会把尾巴掐掉三分之二（峰值形变 0.22~0.28）。
    velocityRef: 180,
  );

  late final LiquidLensController _lens;

  double _lastPage = 0;
  bool _lastPressed = false;
  int? _lastPreview;

  @override
  void initState() {
    super.initState();
    _lastPage = widget.value ? 1 : 0;
    _lens = LiquidLensController(
      slots: 2,
      // 内缩 = `padChipV`（3）—— 标准档那棵树用的也是它，且钮径 `height - 6` 的
      // 内缩正好是 (28 − 22) / 2 = 3，两棵树的钮一样大。
      pad: AppTokens.padChipV,
      liftWidth: _metrics.liftWidth,
      vsync: this,
      initialSlot: widget.value ? 1 : 0,
      // 开关不可拖：提起之后钮**不朝手指走**（见 `followFinger` 的说明）。
      followFinger: false,
      velocityRef: _metrics.velocityRef,
    );
    _lens.addListener(_onLensChanged);
  }

  @override
  void dispose() {
    _lens.removeListener(_onLensChanged);
    _lens.dispose();
    super.dispose();
  }

  void _onLensChanged() {
    if (_lens.page == _lastPage &&
        _lens.pressed == _lastPressed &&
        _lens.previewIndex == _lastPreview) {
      return;
    }
    _lastPage = _lens.page;
    _lastPressed = _lens.pressed;
    _lastPreview = _lens.previewIndex;
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(GlassSwitch oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 外面把 value 改了（或者我们刚点了它）→ 钮滑到那一端。
    if (oldWidget.value != widget.value) {
      _lens.snapTo(widget.value ? 1.5 : 0.5);
    }
  }

  void _toggle() {
    if (!widget.enabled) return;
    Haptics.select();
    widget.onChanged(!widget.value);
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color accent = widget.activeColor ?? Theme.of(context).colorScheme.primary;
    final double thumbSize = widget.height - 6;

    // 档位判据只在这里读。**置灰一律走标准档** —— 见 [GlassSwitch.enabled]。
    final Widget body = ValueListenableBuilder<bool>(
      valueListenable: liquidGlassActive,
      builder: (BuildContext context, bool liquid, Widget? _) =>
          (liquid && widget.enabled)
              ? _buildLiquid(context, isDark, accent)
              : _buildStandard(isDark, accent, thumbSize),
    );
    // D15（v0.15.21，真机 C7）：开关 56×30 套 HitTarget —— 命中区与语义矩形补到 48
    // 高（不占布局、视觉不变）。置灰（enabled=false）不可点，不套（与 GlassPill 无
    // onTap 不套同一条口径）。
    return widget.enabled ? HitTarget(child: body) : body;
  }

  /// **标准档**：加液态档之前那一棵，一个字都没改。
  Widget _buildStandard(bool isDark, Color accent, double thumbSize) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.enabled ? _toggle : null,
      child: AnimatedContainer(
        duration: AppMotion.durMed,
        curve: AppMotion.curveEnter,
        width: widget.width,
        height: widget.height,
        padding: const EdgeInsets.all(AppTokens.padChipV),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(widget.height / 2),
          color: !widget.enabled
              ? AppTokens.glassBorder(isDark).withValues(alpha: 0.25)
              : widget.value
                  // 开的那一档是**实心主色面**，上面压着白钮 —— 与按钮/导航选中
                  // 同一条规矩，用 `solidAccent`（原主色下 teal / orange 的白钮
                  // 只有 2.6:1，见 `AppTokens.solidAccent`）。
                  ? AppTokens.solidAccent(accent)
                  // 关的那一档走 `navFill` / `navBorder`，与液态档的轨道同一份配方：
                  // 浅色下 `glassBorder` 是白色 @0.90，压在纯白弹窗 / 实心弹层上
                  // **轨道整条消失**（与 `GlassSegment` 同一个根因，2026-12-07 一起修）。
                  // 数值上浅色 0.56 ≈ 原 0.54、深色 0.09 ≈ 原 0.096，页面上的观感
                  // 几乎不动；换的是描边 —— 浅色下从白线变成可见的深色细线。
                  : NavTokens.navFill(isDark).first,
          border: Border.all(
            color: !widget.enabled
                ? AppTokens.glassBorder(isDark).withValues(alpha: 0.5)
                : widget.value
                    ? accent.withValues(alpha: 0.55)
                    : NavTokens.navBorder(isDark),
          ),
        ),
        child: AnimatedAlign(
          duration: AppMotion.durMed,
          curve: AppMotion.curveOvershoot,
          alignment: widget.value ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            width: thumbSize,
            height: thumbSize,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: widget.enabled
                  ? Colors.white
                  : Colors.white.withValues(alpha: 0.55),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.18),
                  blurRadius: 4,
                  offset: const Offset(0, 1.5),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// **液态档**：玻璃轨道 + 一枚按住会纵向拉长的**主色玻璃滴**（与底栏、分段器同款）。
  ///
  /// 手势层（`GestureDetector`）在 v0.15.21 挪到了整个 56×30 盒子的最外层（原来是
  /// 内缩 `padChipV` 的 50×24 内容区）：① 视觉上整条轨道都可点，与标准档一致；
  /// ② 外层 `HitTarget` 把扩展区的点钳回盒子边界时落在手势层上（落在 3dp 边圈
  /// 里会没人接住）。坐标减 `padChipV` 换算回内容区，按下 / 拖动与原来一致。
  Widget _buildLiquid(BuildContext context, bool isDark, Color accent) {
    // 与 `LiquidTrack` 的 `(maxWidth − 2·pad) / slots` 同值：56 → (56−6)/2 = 25。
    final double itemW = (widget.width - 2 * AppTokens.padChipV) / 2;
    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        // ⚠️ **先 `setItemW`**：不给的话控制器里的每格宽度还是默认的 1，
        // `press` 拿它去算「手指在第几格」会算出几十格，钮被甩出轨道外面。
        onTapDown: (d) {
          _lens.setItemW(itemW);
          // **`moveToSlot: false`** —— 开关点哪儿都只是拨一下，钮不跟着手指跑。
          _lens.press(_contentDx(d.localPosition.dx), moveToSlot: false);
        },
        onTapUp: (_) {
          _lens.release();
          _toggle();
        },
        onTapCancel: _lens.tapCancel,
        // **拖动**（用户 2026-10-01：「长按想拖动的时候，它拖不动，好像没有加这个
        // 动作」）。松手时钮落在哪一端就切到哪一端；拖回原处则什么都不做。
        //
        // **不设「必须先按住 110ms」的闸门**：那个闸门只管「拉长」这个视觉，
        // 不该管能不能拖。`press` 那边仍然是 `moveToSlot: false`、控制器仍然是
        // `followFinger: false` —— 点按不挪钮，只有真横向拖起来才走。
        onHorizontalDragStart: (DragStartDetails d) {
          _lens.setItemW(itemW);
          _lens.dragStart(_contentDx(d.localPosition.dx));
        },
        onHorizontalDragUpdate: (DragUpdateDetails d) {
          _lens.setItemW(itemW);
          _lens.dragUpdate(_contentDx(d.localPosition.dx));
        },
        onHorizontalDragEnd: (DragEndDetails _) {
          if (_lens.release() != (widget.value ? 1 : 0)) _toggle();
        },
        onHorizontalDragCancel: () {
          // 拖动被系统打断：**位置也要回退**。`cancel()` 自己不动 `_page`，底栏与
          // 分段器都是在调用点补一发 `snapTo` —— 开关原先漏了这一发，于是那一次
          // 之后 `_page` 停在拖到的位置，**下一次**拖动会按陈旧的值算抓取偏移、
          // 钮跳一下。
          if (_lens.cancel()) _lens.snapTo(widget.value ? 1.5 : 0.5);
        },
        child: LiquidTrack(
          slots: 2,
          capsuleH: widget.height,
          pad: AppTokens.padChipV,
          controller: _lens,
          metrics: _metrics,
          // 白芯在小钮上是坏的：它会渲成一道**横穿钮身的白线**（放大看很清楚）。
          // v0.10.9 关掉它的理由是「白上画白等于没画」—— 那按的是**钮的颜色**，
          // 于是钮一改成主色它就带着缺陷回来了。这里按**控件尺寸**判，与颜色无关。
          showRingCore: false,
          // 这一层是**底栏特有**的读法，46px 宽的轨道上它是几道乱线（样图实测）。
          showRefractedEdge: false,
          // 「已打开」= 玻璃里叠一层主色淡染。**浓度跟着滴的位置走**（见
          // `LiquidTrack.trackTint` 的说明）—— 原先读的是 `widget.value`，那只能在
          // 松手那一刻跳一下，而滴还在弹簧上慢慢滑。
          trackTint: (double t) => accent.withValues(alpha: 0.35 * t),
          // 内容区只剩布局占位（视觉由 LiquidTrack 自己画）；手势在外层。
          contentBuilder: (BuildContext context, double _) =>
              const SizedBox.expand(),
        ),
      ),
    );
  }

  /// 外层手势坐标（整盒原点）→ 内容区坐标（内缩 `padChipV`），与原内容区坐标一致。
  double _contentDx(double dx) => dx - AppTokens.padChipV;
}
