// app/test/christmas_celebration_test.dart
//
// v0.14.31 圣诞过场（烟花 + 弹性入场「圣诞快乐」贺卡 + 雪花金尘 + 彩纸）；
// v0.14.32 加圣诞夜景舞台（极光星点 / 雪地 / 两棵主树 + 小松树 + 礼盒 + 雪人 /
// 落雪），「12·25」金胶囊改挂贺卡正上方。护栏：
//   1. 时间轴是纯函数：六发烟花错峰、总时长内熄灭；爆点颗粒确定性、内外两环、带下坠；
//   2. 夜景舞台是纯函数：各元素阶段淡入 / 上浮 / 弹入、整幅舞台末尾淡出；布局各尺寸
//      两棵树不出屏、小窗不挂雪人、横屏不挂小松树；
//   3. 纯画面 `ChristmasCelebrationView`：三档在多个进度帧不抛异常、窄窗 + 1.6 倍字号
//      不溢出、标题升 pageTitle、贺卡正上方「12·25」金胶囊、淡入淡出；
//   4. 根部薄层 `ChristmasCelebrationLayer`：idle 零节点零帧回调；tick 递增播一遍、
//      播完自动卸载；只震一次 `commit`；`IgnorePointer` 不挡下层点击；
//      `disableAnimations` 与关档（palette == null）不播不震；
//   5. 真接线：`SupporterScreen` 的圣诞开关 关→开触发、开→关不触发、再关→开再触发。
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/core/design_tokens.dart';
import 'package:shiftassistantpro/core/app_motion.dart';
import 'package:shiftassistantpro/core/haptics.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/core/seasonal_tokens.dart';
import 'package:shiftassistantpro/core/widgets/christmas_celebration.dart';
import 'package:shiftassistantpro/features/profile/supporter_screen.dart';

const MethodChannel _hapticsChannel =
    MethodChannel('com.daoban.shiftassistantpro/haptics');
const Key _card = Key('christmas-celebration-card');
const Key _date = Key('christmas-celebration-date');

double _opacityOf(WidgetTester tester, Key key) {
  final Finder f = find.ancestor(
      of: find.byKey(key), matching: find.byType(Opacity));
  expect(f, findsOneWidget);
  return tester.widget<Opacity>(f).opacity;
}

Future<void> _pumpView(
  WidgetTester tester,
  double progress, {
  double width = 420,
  double height = 800,
  double textScale = 1.0,
  bool disableAnimations = false,
}) async {
  await tester.pumpWidget(MaterialApp(
    key: ValueKey<String>(
        '$progress-$width-$height-$textScale-${AppTokens.christmasLook.name}-${L10n.locale}'),
    home: MediaQuery(
      data: MediaQueryData(
        size: Size(width, height),
        disableAnimations: disableAnimations,
        textScaler: TextScaler.linear(textScale),
      ),
      child: Center(
        child: SizedBox(
          width: width,
          height: height,
          child: ChristmasCelebrationView(progress: progress),
        ),
      ),
    ),
  ));
  await tester.pump();
}

Future<ProviderContainer> _pumpLayer(
  WidgetTester tester, {
  required bool disableAnimations,
  required int taps,
  required void Function() onTap,
}) async {
  final ProviderContainer container = ProviderContainer();
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      key: ValueKey<bool>(disableAnimations),
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(420, 800),
          disableAnimations: disableAnimations,
        ),
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            Material(
              child: Center(
                child: ElevatedButton(
                  key: const Key('under-button'),
                  onPressed: onTap,
                  child: const Text('下层按钮'),
                ),
              ),
            ),
            const ChristmasCelebrationLayer(),
          ],
        ),
      ),
    ),
  ));
  await tester.pump();
  return container;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<Object?> fired;
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() {
    fired = <Object?>[];
    hapticsDisabled = false;
    L10n.locale = 'zh';
    AppTokens.christmasLook = ChristmasLook.off;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    messenger.setMockMethodCallHandler(_hapticsChannel, (MethodCall call) async {
      if (call.method == 'play') fired.add(call.arguments);
      return null;
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(_hapticsChannel, null);
    hapticsDisabled = false;
    AppTokens.christmasLook = ChristmasLook.off;
  });

  group('时间轴纯函数', () {
    test('六发烟花：延迟递增、各发都在总时长内熄灭', () {
      expect(celebrationShotOrigins.length, celebrationShotCount);
      expect(celebrationShotDelays.length, celebrationShotCount);
      expect(celebrationShotCount, 6);
      for (var i = 0; i < celebrationShotCount; i++) {
        final Offset o = celebrationShotOrigins[i];
        expect(o.dx, inInclusiveRange(0.0, 1.0));
        expect(o.dy, inInclusiveRange(0.0, 1.0));
        final double d = celebrationShotDelays[i];
        expect(d, inInclusiveRange(0.0, 1.0));
        if (i > 0) {
          expect(d, greaterThan(celebrationShotDelays[i - 1]),
              reason: '六发要错峰出场');
        }
        expect(celebrationShotLocal(d - 0.001, i), lessThan(0),
            reason: '第 $i 发在出场前未开始');
        expect(celebrationShotLocal(d, i), closeTo(0, 1e-9));
        expect(celebrationShotLocal(d + celebrationShotSpan, i),
            closeTo(1, 1e-9));
        expect(d + celebrationShotSpan, lessThanOrEqualTo(1.0),
            reason: '第 $i 发必须在总时长内熄灭');
        expect(celebrationShotLocal(d + celebrationShotSpan + 0.01, i),
            greaterThan(1));
      }
      // 开场 t=0 时第一发（延迟 0.02）还没出场；t=1 时最后一发早已熄灭。
      expect(celebrationShotLocal(0.0, 0), lessThan(0));
      expect(celebrationShotLocal(0.0, celebrationShotCount - 1), lessThan(0));
      expect(celebrationShotLocal(1.0, celebrationShotCount - 1), greaterThan(1));
    });

    test('爆点颗粒：从爆点出发 → 内外两环铺开 → 带下坠，确定且分散', () {
      const Offset origin = Offset(100, 80);
      const int n = 16;
      const double radius = 60;
      // local 0：全在爆点。
      for (var j = 0; j < n; j++) {
        final Offset p = celebrationBurstPoint(
            origin: origin,
            shot: 0,
            particle: j,
            particles: n,
            local: 0,
            radius: radius);
        expect((p - origin).distance, lessThan(1e-9));
      }
      // local 1：偶数外环、奇数内环，且都因重力比纯径向更低；确定可复现。
      final Set<String> distinct = <String>{};
      for (var j = 0; j < n; j++) {
        final Offset p = celebrationBurstPoint(
            origin: origin,
            shot: 0,
            particle: j,
            particles: n,
            local: 1,
            radius: radius);
        final Offset again = celebrationBurstPoint(
            origin: origin,
            shot: 0,
            particle: j,
            particles: n,
            local: 1,
            radius: radius);
        expect(p, again, reason: '同一输入必须画在同一位置');
        final double ring = j.isEven ? 1.0 : 0.60;
        final double pureDist = radius * ring;
        final double gravity = radius * 0.24;
        expect((p - origin).dx.abs(), lessThanOrEqualTo(pureDist + 1e-6));
        expect(p.dy - origin.dy, greaterThanOrEqualTo(gravity - pureDist - 1e-6));
        // 径向距离 = |环半径 ± 重力| 之间（向上飞的那几颗被下坠吃掉一截）。
        expect((p - origin).distance,
            inInclusiveRange(pureDist - gravity - 1e-6, pureDist + gravity + 1e-6));
        distinct.add('${p.dx.toStringAsFixed(2)},${p.dy.toStringAsFixed(2)}');
      }
      expect(distinct.length, n, reason: '同一发里颗粒不应重位');
      // local 0.5 介于两者之间（中途还在飞）。
      final Offset mid = celebrationBurstPoint(
          origin: origin, shot: 0, particle: 0, particles: n, local: 0.5, radius: radius);
      final Offset end = celebrationBurstPoint(
          origin: origin, shot: 0, particle: 0, particles: n, local: 1, radius: radius);
      expect((mid - origin).distance, lessThan((end - origin).distance));
    });
  });

  group('圣诞夜景舞台（v0.14.32）', () {
    test('舞台时间轴：各元素按阶段淡入 / 上浮 / 弹入，整幅舞台末尾淡出', () {
      expect(celebrationSceneFade(0.0), 1.0);
      expect(celebrationSceneFade(0.84), closeTo(1.0, 1e-9));
      expect(celebrationSceneFade(0.92), closeTo(0.5, 1e-9));
      expect(celebrationSceneFade(1.0), 0.0);
      expect(celebrationSkyFade(0.02), 0.0);
      expect(celebrationSkyFade(0.16), 1.0);
      expect(celebrationGroundLift(0.02), 0.0);
      expect(celebrationGroundLift(0.20), 1.0);
      expect(celebrationGroundLift(0.11), closeTo(0.875, 1e-6),
          reason: 'easeOutCubic(0.5) = 1 − 0.5³');
      expect(celebrationGroundLift(0.15),
          greaterThan(celebrationGroundLift(0.10)));
      expect(celebrationSnowfallFade(0.04), 0.0);
      expect(celebrationSnowfallFade(0.14), 1.0);
      expect(celebrationTreeCount, 2);
      for (int i = 0; i < celebrationTreeCount; i++) {
        expect(celebrationTreeEnter(0.11 + i * 0.03, i), 0.0);
        expect(celebrationTreeEnter(0.30 + i * 0.03, i), 1.0);
      }
      expect(celebrationTreeEnter(0.2, 0),
          greaterThan(celebrationTreeEnter(0.2, 1)),
          reason: '左树先起');
      expect(celebrationPineEnter(0.18), 0.0);
      expect(celebrationPineEnter(0.36), 1.0);
      expect(celebrationGiftEnter(0.21, 0), 0.0);
      expect(celebrationGiftEnter(0.36, 0), 1.0);
      expect(celebrationGiftEnter(0.3, 0),
          greaterThan(celebrationGiftEnter(0.3, 3)),
          reason: '礼盒错峰');
      expect(celebrationSnowmanEnter(0.24), 0.0);
      expect(celebrationSnowmanEnter(0.40), 1.0);
    });

    test('舞台布局：竖屏 / 横屏 / 小窗都不出屏，两棵主树分居两侧', () {
      for (final Size s in const <Size>[
        Size(420, 900),
        Size(360, 800),
        Size(320, 640),
        Size(200, 400),
        Size(900, 420),
      ]) {
        final lay = celebrationStageLayout(s);
        expect(lay.gy, closeTo(s.height * 0.78, 1e-9));
        expect(lay.baseY, closeTo(s.height * 0.90, 1e-9));
        expect(lay.treeH, inInclusiveRange(48, 176));
        expect(lay.rightTreeH, closeTo(lay.treeH * 0.86, 1e-9));
        final double halfL = 0.43 * lay.treeH;
        final double halfR = 0.43 * lay.rightTreeH;
        expect(lay.treeLeftX - halfL, greaterThanOrEqualTo(-1e-9),
            reason: '$s 左树出屏');
        expect(lay.treeRightX + halfR, lessThanOrEqualTo(s.width + 1e-9),
            reason: '$s 右树出屏');
        expect(lay.treeLeftX, lessThan(lay.treeRightX));
        expect(lay.treeLeftX, closeTo(s.width - lay.treeRightX, 1e-9));
        expect(lay.pineH, closeTo(lay.treeH * 0.56, 1e-9));
        expect(lay.baseY - lay.treeH, greaterThan(0), reason: '$s 树顶在屏内');
      }
      final portrait = celebrationStageLayout(const Size(420, 900));
      expect(portrait.smallPine, isTrue, reason: '竖屏且够宽：中间挂小松树');
      expect(portrait.snowman, isTrue);
      expect(portrait.snowmanBase.dx, closeTo(210, 1e-9));
      expect(portrait.snowmanBase.dy, closeTo(900 * 0.975, 1e-9));
      expect(portrait.snowmanScale, inInclusiveRange(0.36, 0.62));

      final landscape = celebrationStageLayout(const Size(900, 420));
      expect(landscape.smallPine, isFalse, reason: '横屏中间不塞小松树');
      expect(landscape.snowman, isTrue);
      expect(landscape.snowmanBase.dx, 40);
      expect(landscape.snowmanScale, 0.60);

      final tiny = celebrationStageLayout(const Size(200, 400));
      expect(tiny.smallPine, isFalse);
      expect(tiny.snowman, isFalse, reason: '小窗不挂雪人（会压字形）');
    });

    testWidgets('舞台各阶段帧：0.16 / 0.24 / 0.46 / 0.90 三档都画出东西且不抛异常',
        (tester) async {
      for (final ChristmasLook look in const <ChristmasLook>[
        ChristmasLook.frost,
        ChristmasLook.festive,
        ChristmasLook.playful,
      ]) {
        AppTokens.christmasLook = look;
        for (final double p in const <double>[0.16, 0.24, 0.46, 0.90]) {
          await _pumpView(tester, p);
          expect(tester.takeException(), isNull, reason: '$look @ $p 抛异常');
          expect(find.byKey(const Key('christmas-celebration-paint')),
              findsOneWidget);
        }
      }
    });
  });

  group('纯画面 ChristmasCelebrationView', () {
    testWidgets('三档 × 九个进度帧：不抛异常、贺卡淡入 → 停留 → 淡出', (tester) async {
      for (final ChristmasLook look in const <ChristmasLook>[
        ChristmasLook.frost,
        ChristmasLook.festive,
        ChristmasLook.playful,
      ]) {
        AppTokens.christmasLook = look;
        for (final double p in const <double>[
          0.0,
          0.05,
          0.12,
          0.20,
          0.35,
          0.50,
          0.72,
          0.90,
          1.0,
        ]) {
          await _pumpView(tester, p);
          expect(tester.takeException(), isNull, reason: '$look @ $p 抛异常');
          final double cardFade = _opacityOf(tester, _card);
          final double dateFade = _opacityOf(tester, _date);
          if (p == 0.0) {
            expect(cardFade, 0, reason: '开场前贺卡不可见');
            expect(dateFade, 0);
          } else if (p >= 0.35 && p <= 0.72) {
            expect(cardFade, 1, reason: '$look @ $p 贺卡完全显形');
            expect(dateFade, 1, reason: '$look @ $p 日期胶囊完全显形');
          } else if (p == 1.0) {
            expect(cardFade, 0, reason: '结束帧贺卡淡出');
            expect(dateFade, 0);
          }
          // 帧里贺卡不出画面范围（测试里高度被 800×600 视口钳到 600）。
          final Rect viewRect =
              tester.getRect(find.byType(ChristmasCelebrationView));
          final Rect cardRect = tester.getRect(find.byKey(_card));
          expect(cardRect.width, lessThanOrEqualTo(viewRect.width + 0.01));
          expect(cardRect.height, lessThanOrEqualTo(viewRect.height + 0.01));
          if (p >= 0.35 && p <= 0.72) {
            expect(cardRect.left, greaterThanOrEqualTo(viewRect.left - 0.01));
            expect(cardRect.right, lessThanOrEqualTo(viewRect.right + 0.01));
          }
        }
      }
    });

    testWidgets('贺卡内容：圣诞快乐升 pageTitle、英文眉题、「12·25」金胶囊、副标', (tester) async {
      AppTokens.christmasLook = ChristmasLook.frost;
      await _pumpView(tester, 0.40);
      final Text title =
          tester.widget<Text>(find.byKey(const Key('christmas-celebration-title')));
      expect(title.data, '圣诞快乐');
      expect(title.style?.fontSize, AppTokens.pageTitle.fontSize);
      expect(title.style?.fontWeight, AppTokens.pageTitle.fontWeight);
      expect(title.style?.color, kChristmasFrost.sceneText);
      expect(find.text('圣诞限定外观'), findsOneWidget);
      expect(find.text('12·25'), findsOneWidget);
      expect(find.text('愿这个冬天，班表都顺'), findsOneWidget);
      // 贺卡与日期胶囊水平居中；「12·25」金胶囊挂在贺卡正上方（v0.14.32）。
      final Rect viewRect =
          tester.getRect(find.byType(ChristmasCelebrationView));
      final Rect cardRect = tester.getRect(find.byKey(_card));
      expect(cardRect.center.dx, closeTo(viewRect.center.dx, 1.0));
      final Rect dateRect = tester.getRect(find.byKey(_date));
      expect(dateRect.center.dx, closeTo(viewRect.center.dx, 1.0));
      expect(dateRect.right, lessThan(viewRect.right));
      expect(dateRect.top, greaterThanOrEqualTo(viewRect.top));
      expect(dateRect.bottom, lessThanOrEqualTo(cardRect.top + 0.01),
          reason: '日期胶囊在贺卡正上方，不压贺卡');
      expect(cardRect.overlaps(dateRect), isFalse, reason: '日期胶囊不压贺卡');
      expect(find.byType(CustomPaint), findsWidgets);
    });

    testWidgets('窄窗 200×400 + 1.6 倍字号：不溢出、文字与胶囊都在屏内', (tester) async {
      for (final ChristmasLook look in const <ChristmasLook>[
        ChristmasLook.frost,
        ChristmasLook.playful,
      ]) {
        AppTokens.christmasLook = look;
        await _pumpView(tester, 0.40,
            width: 200, height: 400, textScale: 1.6);
        expect(tester.takeException(), isNull, reason: '$look 200×400 溢出');
        final Rect viewRect =
            tester.getRect(find.byType(ChristmasCelebrationView));
        expect(viewRect.size, const Size(200, 400));
        final Rect cardRect = tester.getRect(find.byKey(_card));
        expect(cardRect.left, greaterThanOrEqualTo(viewRect.left - 0.01));
        expect(cardRect.right, lessThanOrEqualTo(viewRect.right + 0.01));
        expect(cardRect.top, greaterThanOrEqualTo(viewRect.top - 0.01));
        expect(cardRect.bottom, lessThanOrEqualTo(viewRect.bottom + 0.01));
        final Rect dateRect = tester.getRect(find.byKey(_date));
        expect(dateRect.left, greaterThanOrEqualTo(viewRect.left - 0.01));
        expect(dateRect.right, lessThanOrEqualTo(viewRect.right + 0.01));
        expect(dateRect.top, greaterThanOrEqualTo(viewRect.top - 0.01));
      }
    });

    testWidgets('英文档：Merry Christmas / May your winter shifts be kind', (tester) async {
      L10n.locale = 'en';
      AppTokens.christmasLook = ChristmasLook.festive;
      await _pumpView(tester, 0.40);
      expect(find.text('CHRISTMAS LOOK'), findsOneWidget);
      expect(find.text('Merry Christmas'), findsOneWidget);
      expect(find.text('May your winter shifts be kind'), findsOneWidget);
    });
  });

  group('ChristmasCelebrationLayer', () {
    testWidgets('idle：零节点、零瞬时回调', (tester) async {
      AppTokens.christmasLook = ChristmasLook.frost;
      await _pumpLayer(tester,
          disableAnimations: false, taps: 0, onTap: () {});
      expect(find.byType(ChristmasCelebration), findsNothing);
      expect(find.byKey(_card), findsNothing);
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('tick 递增：播一遍 → 播完自动卸载；只震一次 commit；播放中点击穿透', (tester) async {
      AppTokens.christmasLook = ChristmasLook.frost;
      int taps = 0;
      final ProviderContainer container = await _pumpLayer(tester,
          disableAnimations: false, taps: 0, onTap: () => taps++);
      container.read(christmasCelebrationTickProvider.notifier).state++;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.byType(ChristmasCelebration), findsOneWidget);
      expect(find.byKey(_card), findsOneWidget);
      expect(find.text('圣诞快乐'), findsOneWidget);
      expect(tester.binding.transientCallbackCount, greaterThan(0),
          reason: '过场动画在走');
      expect(fired, <Object?>['commit'], reason: '第一发上天震一记，且只震一下');
      // 过场盖住整屏也不挡下层按钮。
      await tester.tap(find.byKey(const Key('under-button')));
      await tester.pump();
      expect(taps, 1, reason: '过场层是 IgnorePointer，点击要穿透');
      // 中段还在（progress ≈ 0.65）。
      await tester.pump(const Duration(milliseconds: 1600));
      expect(find.byType(ChristmasCelebration), findsOneWidget);
      // 播完自动卸载。
      await tester.pump(const Duration(milliseconds: 1000));
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.byType(ChristmasCelebration), findsNothing,
          reason: '播完要卸载，不能常驻在树上');
      expect(tester.binding.transientCallbackCount, 0);
      expect(find.byKey(Key('christmas-celebration-card')), findsNothing);
      expect(fired, <Object?>['commit'], reason: '整场只震一次');
    });

    testWidgets('disableAnimations：不播、不震、零瞬时回调', (tester) async {
      AppTokens.christmasLook = ChristmasLook.frost;
      final ProviderContainer container = await _pumpLayer(tester,
          disableAnimations: true, taps: 0, onTap: () {});
      container.read(christmasCelebrationTickProvider.notifier).state++;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(ChristmasCelebration), findsNothing);
      expect(find.byKey(_card), findsNothing);
      expect(tester.binding.transientCallbackCount, 0);
      expect(fired, isEmpty, reason: '不播就不震');
    });

    testWidgets('关档（palette == null）：tick 递增不播不震', (tester) async {
      AppTokens.christmasLook = ChristmasLook.off;
      final ProviderContainer container = await _pumpLayer(tester,
          disableAnimations: false, taps: 0, onTap: () {});
      container.read(christmasCelebrationTickProvider.notifier).state++;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(ChristmasCelebration), findsNothing);
      expect(tester.binding.transientCallbackCount, 0);
      expect(fired, isEmpty);
    });
  });

  group('真接线 SupporterScreen', () {
    testWidgets('关→开触发过场；开→关不播；再关→开再播；各自播完卸载', (tester) async {
      final ProviderContainer container = ProviderContainer();
      addTearDown(container.dispose);
      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          builder: (BuildContext context, Widget? child) => Stack(
            fit: StackFit.expand,
            children: <Widget>[
              child!,
              const ChristmasCelebrationLayer(),
            ],
          ),
          home: const SupporterScreen(),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.byType(SupporterScreen), findsOneWidget);
      expect(find.byType(ChristmasCelebration), findsNothing);
      final Finder sw = find.byKey(const Key('supporter-christmas-switch'));
      expect(sw, findsOneWidget);
      // v0.15.4 起工资计算开关卡插在来信与圣诞外观之间，先滚到圣诞开关。
      await tester.scrollUntilVisible(sw, 200,
          scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();

      // ① 关 → 开：播。
      await tester.tap(sw);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(container.read(christmasCelebrationTickProvider), 1);
      expect(find.byType(ChristmasCelebration), findsOneWidget);
      expect(find.byKey(const Key('christmas-celebration-title')), findsOneWidget);
      await tester.pump(AppMotion.durCelebration);
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.byType(ChristmasCelebration), findsNothing);

      // ② 开 → 关：不播、不递增。
      await tester.tap(sw);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(container.read(christmasCelebrationTickProvider), 1);
      expect(find.byType(ChristmasCelebration), findsNothing);
      expect(AppTokens.christmasLook, ChristmasLook.off);

      // ③ 再关 → 开：再播一遍。
      await tester.tap(sw);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(container.read(christmasCelebrationTickProvider), 2);
      expect(find.byType(ChristmasCelebration), findsOneWidget);
      // 过场播放中立刻点开关关掉：不叠加第二场。
      await tester.tap(sw);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(container.read(christmasCelebrationTickProvider), 2);
      expect(AppTokens.christmasLook, ChristmasLook.off,
          reason: '过场播放中点开关要穿透生效（关掉圣诞外观）');
      await tester.pump(AppMotion.durCelebration);
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.byType(ChristmasCelebration), findsNothing);
      // 过场已卸载；页面上其他收尾动画（如开关槽的 AnimatedContainer）还会
      // 走一小会儿——有界推进到静止，再断言树里一点帧回调都不剩。
      for (var i = 0; i < 30 && tester.binding.transientCallbackCount > 0; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(tester.binding.transientCallbackCount, 0);
    });
  });
}
