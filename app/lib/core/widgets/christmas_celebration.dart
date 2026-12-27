// app/lib/core/widgets/christmas_celebration.dart
//
// 打开「圣诞外观」那一刻的全屏一次性过场（v0.14.31 起）：烟花 + 弹性弹入的
// 「圣诞快乐」贺卡 + 雪花金尘爆散 + 彩纸；v0.14.32 加圣诞夜景舞台（极光星点、
// 上浮雪地、两棵圣诞树、小松树、礼盒、雪人、落雪——见 `christmas_celebration_art.dart`）。
// 总时长一条令牌 `AppMotion.durCelebration`。
//
// 接法：
//   · 根 `ShiftAssistantApp.builder` 在 `child` 之上叠一层 `ChristmasCelebrationLayer`
//     （`IgnorePointer`：不挡任何点击，不新增路由，不进返回栈）；
//   · `SupporterScreen` 的圣诞外观开关从关拨到开时把
//     `christmasCelebrationTickProvider` +1；层里 `ref.listen` 收到就播一遍，
//     播完自己卸载（idle 时零节点、零像素、零帧回调）。
//
// 规矩：
//   · `disableAnimations`（系统移除动画）→ 整层不播（不是压成静止帧：过场没有信息量，
//     直接切主题）；从开拨到关不播；已经关着时什么都不播；
//   · 颜色只从 `ChristmasPalette` + `OrnamentColors` 派生，不写色值字面量（D1）；
//     字号 / 圆角 / 时长只用角色令牌；
//   · 画面是 `progress` 0..1 的**纯函数**（`ChristmasCelebrationPainter` +
//     `ChristmasCelebrationView`）—— 工装能截任意进度帧，用例能钉时间轴；
//   · 触觉只在「第一发烟花上天」时来一记 `Haptics.commit()`（动作落实），不是每发都震；
//   · 不用 `MaskFilter.blur` / `saveLayer`：光晕靠径向渐变。
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design_tokens.dart';
import '../app_motion.dart';
import '../haptics.dart';
import '../l10n.dart';
import 'christmas_celebration_art.dart';
import 'seasonal_ornament_art.dart';

export 'christmas_celebration_art.dart'
    show
        CelebrationStageLayout,
        ChristmasCelebrationPainter,
        celebrationBurstPoint,
        celebrationGiftEnter,
        celebrationGroundLift,
        celebrationPineEnter,
        celebrationRocketRise,
        celebrationSceneFade,
        celebrationShotCount,
        celebrationShotDelays,
        celebrationShotLocal,
        celebrationShotOrigins,
        celebrationShotSpan,
        celebrationSkyFade,
        celebrationSnowfallFade,
        celebrationSnowmanEnter,
        celebrationStageLayout,
        celebrationTreeCount,
        celebrationTreeEnter;

/// 过场播放的触发器：`SupporterScreen` 把圣诞外观从关拨到开时 +1。
final StateProvider<int> christmasCelebrationTickProvider =
    StateProvider<int>((Ref ref) => 0);

// ── 画面 ────────────────────────────────────────────────────────────────────

/// 过场的纯画面（无状态、无 Ticker）：给 [progress]（0..1）就画那一帧。
class ChristmasCelebrationView extends StatelessWidget {
  const ChristmasCelebrationView({
    super.key,
    required this.progress,
    this.palette,
  });

  final double progress;
  final ChristmasPalette? palette;

  @override
  Widget build(BuildContext context) {
    final ChristmasPalette? p = palette ?? AppTokens.christmasPalette;
    if (p == null) return const SizedBox.shrink();
    final double t = progress.clamp(0.0, 1.0);
    final OrnamentColors c = OrnamentColors(p, isDark: true);

    // 贺卡：0.10 起弹入（easeOutBack），0.84 后退场。
    final double enter = celebrationRamp(t, 0.10, 0.30);
    final double exit = 1 - celebrationRamp(t, 0.84, 1.0);
    final double cardFade = math.min(celebrationRamp(t, 0.08, 0.20), exit);
    final double cardScale = 0.72 + 0.28 * celebrationEaseOutBack(enter);
    // 「12·25」金胶囊稍晚一拍落位，挂在贺卡正上方（不再放视口右上角——贴着
    // 底层顶栏的「今天 / 12·25 天」会叠成重影，v0.14.32）。
    final double dateEnter = celebrationRamp(t, 0.16, 0.32);
    final double dateFade = math.min(dateEnter, exit);

    final Widget card = Container(
      key: const Key('christmas-celebration-card'),
      constraints: const BoxConstraints(maxWidth: 320),
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.space2xl,
        vertical: AppTokens.spaceXl,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppTokens.radiusXL),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            Color.lerp(p.bgDark, Colors.black, 0.20)!.withValues(alpha: 0.92),
            Color.lerp(p.blobDark, p.bgDark, 0.28)!.withValues(alpha: 0.90),
          ],
        ),
        border: Border.all(
          color: c.gold.withValues(alpha: 0.72),
          width: 1.2,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: c.gold.withValues(alpha: 0.24),
            blurRadius: 28,
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.38),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            L10n.t('圣诞限定外观', 'CHRISTMAS LOOK'),
            textAlign: TextAlign.center,
            style: AppTokens.microStrong.copyWith(
              color: c.goldHi,
              letterSpacing: 2.2,
            ),
          ),
          const SizedBox(height: AppTokens.spaceSm),
          Text(
            L10n.t('圣诞快乐', 'Merry Christmas'),
            key: const Key('christmas-celebration-title'),
            textAlign: TextAlign.center,
            style: AppTokens.pageTitle.copyWith(
              color: p.sceneText,
              shadows: <Shadow>[
                Shadow(
                  color: c.gold.withValues(alpha: 0.45),
                  blurRadius: 12,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.spaceSm),
          Text(
            L10n.t('愿这个冬天，班表都顺', 'May your winter shifts be kind'),
            key: const Key('christmas-celebration-subtitle'),
            textAlign: TextAlign.center,
            style: AppTokens.rowSecondary.copyWith(
              color: p.sceneText.withValues(alpha: 0.86),
            ),
          ),
        ],
      ),
    );

    final Widget datePill = Container(
      key: const Key('christmas-celebration-date'),
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.spaceMd,
        vertical: AppTokens.spaceXs,
      ),
      decoration: BoxDecoration(
        color: Color.lerp(p.bgDark, c.gold, 0.22)!.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(AppTokens.radiusM),
        border: Border.all(
          color: c.goldHi.withValues(alpha: 0.72),
          width: 1,
        ),
      ),
      child: Text(
        '12·25',
        style: AppTokens.microStrong.copyWith(
          color: c.goldHi,
          letterSpacing: 0.8,
        ),
      ),
    );

    // 过场层挂在根 Navigator 之上，没有 `Material` 祖先：不显式垫一层
    // `DefaultTextStyle` 的话会继承到「无 Material」的黄色下划线兜底样式，
    // 字体族也丢了（测试工装里会退成 Ahem 方块）。
    final TextStyle base = (Theme.of(context).textTheme.bodyMedium ??
            AppTokens.rowPrimary)
        .merge(AppTokens.rowPrimary.copyWith(color: p.sceneText));
    return DefaultTextStyle(
      style: base,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          CustomPaint(
            key: const Key('christmas-celebration-paint'),
            painter: ChristmasCelebrationPainter(progress: t, palette: p),
          ),
          Center(
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: AppTokens.spaceXl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Opacity(
                    opacity: dateFade,
                    child: Transform.translate(
                      offset:
                          Offset(0, -AppTokens.spaceSm * (1 - dateEnter)),
                      child: datePill,
                    ),
                  ),
                  const SizedBox(height: AppTokens.spaceMd),
                  Opacity(
                    opacity: cardFade,
                    child: Transform.scale(scale: cardScale, child: card),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 会自己播的一遍过场：进场 `forward()`，播完回调 [onCompleted]。
class ChristmasCelebration extends StatefulWidget {
  const ChristmasCelebration({super.key, this.onCompleted});

  final VoidCallback? onCompleted;

  @override
  State<ChristmasCelebration> createState() => _ChristmasCelebrationState();
}

class _ChristmasCelebrationState extends State<ChristmasCelebration>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppMotion.durCelebration,
  );

  @override
  void initState() {
    super.initState();
    _controller.addStatusListener((AnimationStatus status) {
      if (status == AnimationStatus.completed) {
        widget.onCompleted?.call();
      }
    });
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (BuildContext context, Widget? child) =>
            ChristmasCelebrationView(progress: _controller.value),
      ),
    );
  }
}

/// 根部常驻的薄层：idle 时零节点；`christmasCelebrationTickProvider` 递增就播一遍，
/// 播完卸载。`disableAnimations` 或没开圣诞外观时不播。
class ChristmasCelebrationLayer extends ConsumerStatefulWidget {
  const ChristmasCelebrationLayer({super.key});

  @override
  ConsumerState<ChristmasCelebrationLayer> createState() =>
      _ChristmasCelebrationLayerState();
}

class _ChristmasCelebrationLayerState
    extends ConsumerState<ChristmasCelebrationLayer> {
  bool _playing = false;
  int _playId = 0;

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(christmasCelebrationTickProvider, (int? prev, int next) {
      if (next == (prev ?? 0)) return;
      // 关着圣诞外观（palette == null）不播。
      if (AppTokens.christmasPalette == null) return;
      // 系统「移除动画」整层不播 —— 过场没有信息量，直接让主题切完就好。
      if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) return;
      if (!mounted) return;
      // 第一发烟花上天：动作落实一记 commit（只此一下，不是每发都震）。
      Haptics.commit();
      setState(() {
        _playId++;
        _playing = true;
      });
    });

    if (!_playing) return const SizedBox.shrink();
    return IgnorePointer(
      child: ChristmasCelebration(
        key: ValueKey<int>(_playId),
        onCompleted: () {
          if (!mounted) return;
          setState(() => _playing = false);
        },
      ),
    );
  }
}
