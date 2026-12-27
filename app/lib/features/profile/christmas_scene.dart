// app/lib/features/profile/christmas_scene.dart
//
// 支持者专属页下半屏那张「圣诞贺卡」（v0.14.16 起；v0.14.31 重做为 264dp 夜景卡）。
//
// 三档外观共用一张深色卡（像嵌在页面里的照片，奶油字 `sceneText` 在任何主题下
// 都可读），画面在 `christmas_scene_art.dart`：
//   frost   → 午夜蓝雪夜：极光、星、松林、亮窗小木屋、路灯、圣诞树、礼盒；
//   festive → 松绿金调：暖金背光、戴圣诞帽的雪人、金丝带圣诞树、礼盒；
//   playful → 莓酒红：大玻璃雪球（球里长着圣诞树）、糖果拐杖、礼盒。
//
// 动效只有两处，都很克制：
//   · 暖窗 / 路灯 / 雪球进页面时**亮一次**（`AppMotion.durSceneLight`），之后静止；
//   · 卡内落雪复用日历页的 `ChristmasSnow`（独立 Ticker + 三格图集），
//     `disableAnimations` 画静止雪不建 Ticker、退后台 / 省电档停表。
// 颜色只从 `ChristmasPalette` + `OrnamentColors` 派生，不写色值字面量（D1）。
import 'package:flutter/material.dart';

import '../../core/design_tokens.dart';
import '../../core/app_motion.dart';
import '../../core/l10n.dart';
import '../../core/theme/christmas_snow.dart';
import '../../core/widgets/seasonal_ornament_art.dart';
import 'christmas_scene_art.dart';

class ChristmasScene extends StatefulWidget {
  const ChristmasScene({super.key});

  @override
  State<ChristmasScene> createState() => _ChristmasSceneState();
}

class _ChristmasSceneState extends State<ChristmasScene>
    with SingleTickerProviderStateMixin {
  late final AnimationController _light = AnimationController(
    vsync: this,
    duration: AppMotion.durSceneLight,
  );
  bool _lit = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_lit) return;
    _lit = true;
    // 系统「移除动画」时不做过渡：直接给最终亮度。一次性的 720ms 也不该例外。
    if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) {
      _light.value = 1;
    } else {
      _light.forward();
    }
  }

  @override
  void dispose() {
    _light.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ChristmasPalette? palette = AppTokens.christmasPalette;
    if (palette == null) return const SizedBox.shrink();
    final ChristmasLook look = AppTokens.christmasLook;
    final OrnamentColors c = OrnamentColors(palette, isDark: true);
    final BorderRadius radius =
        BorderRadius.circular(AppTokens.radiusL);
    final Color bottom = switch (look) {
      ChristmasLook.playful =>
        Color.lerp(palette.bgDark, palette.blobDark, 0.74)!,
      ChristmasLook.festive =>
        Color.lerp(palette.bgDark, palette.blobDark, 0.55)!,
      _ => palette.blobDark,
    };

    return Container(
      key: const Key('christmas-scene-card'),
      height: christmasSceneHeight,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color.lerp(palette.bgDark, Colors.black, 0.18)!,
            bottom,
          ],
        ),
        border: Border.all(
          color: c.gold.withValues(alpha: 0.58),
          width: 1,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.24),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: ClipRRect(
              borderRadius: radius,
              child: AnimatedBuilder(
                animation: _light,
                builder: (context, _) => CustomPaint(
                  key: const Key('christmas-scene-art'),
                  painter: _ChristmasScenePainter(
                    palette: palette,
                    look: look,
                    light: _light.value,
                  ),
                ),
              ),
            ),
          ),
          // 卡内落雪：共用日历页那套三格图集雪花（静止档直接画静止雪）。
          Positioned.fill(
            child: ClipRRect(
              borderRadius: radius,
              child: IgnorePointer(
                child: ChristmasSnow(
                  key: const Key('christmas-scene-snow'),
                  palette: palette,
                  isDark: true,
                  freezeWhenBlurDisabled: true,
                ),
              ),
            ),
          ),
          Positioned(
            top: AppTokens.spaceLg,
            right: AppTokens.spaceLg,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTokens.spaceSm,
                vertical: AppTokens.spaceXs,
              ),
              decoration: BoxDecoration(
                color: c.gold.withValues(alpha: 0.20),
                borderRadius: BorderRadius.circular(AppTokens.radiusM),
                border: Border.all(
                  color: c.goldHi.withValues(alpha: 0.68),
                  width: 1,
                ),
              ),
              child: Text(
                '12·25',
                style: AppTokens.microStrong.copyWith(
                  color: c.goldHi,
                  letterSpacing: 0.6,
                ),
              ),
            ),
          ),
          Positioned(
            left: AppTokens.spaceXl,
            right: AppTokens.spaceXl,
            bottom: AppTokens.spaceLg,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  L10n.t('圣诞快乐', 'Merry Christmas'),
                  style: AppTokens.sectionTitle.copyWith(
                    color: palette.sceneText,
                    shadows: <Shadow>[
                      Shadow(
                        color: palette.bgDark.withValues(alpha: 0.55),
                        blurRadius: 6,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppTokens.gapHair),
                Text(
                  L10n.t(
                      '愿这个冬天，班表都顺', 'May your winter shifts be kind'),
                  style: AppTokens.rowSecondary.copyWith(
                    color: palette.sceneText.withValues(alpha: 0.84),
                    shadows: <Shadow>[
                      Shadow(
                        color: palette.bgDark.withValues(alpha: 0.45),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ChristmasScenePainter extends CustomPainter {
  _ChristmasScenePainter({
    required this.palette,
    required this.look,
    required this.light,
  });

  final ChristmasPalette palette;
  final ChristmasLook look;

  /// 暖窗 / 路灯 / 雪球的亮度 0…1：进场时一次性升到 1，此后 painter 不再变。
  final double light;

  @override
  void paint(Canvas canvas, Size size) {
    ChristmasSceneArt.paint(
      canvas,
      size,
      palette: palette,
      look: look,
      light: light,
    );
  }

  @override
  bool shouldRepaint(covariant _ChristmasScenePainter old) =>
      old.palette != palette || old.look != look || old.light != light;
}
