// app/test/glass_refraction_test.dart
//
// 守门：**液态玻璃的边缘折射**（`GlassRefraction` / `GlassRefract` / `LiquidLens.spectral`）。
//
// 这一版最容易悄悄坏掉的地方，恰好是**像素用例看不见的那一层**：折射要 Impeller
// 后端才挂得上，而 `flutter test` 的渲染后端是 Skia —— 程序加载得出来、滤镜却抛
// `UnsupportedError`，于是 `GlassRefract` 在测试里永远退化成 `GlassBlur`，
// 「逐像素不变」那批用例照样全绿，而真机上底栏可能已经不弯了、或者分段器与开关
// 被顺手一起换掉了。
//
// 所以这里守的是**结构**与**判据**，不是像素：
//   1. 参数不漂移（带 / 位移 / 三波长）；
//   2. 闸门的派生规则只有一处，且是「液态档 ∧ 程序就绪」，省电档一律关；
//   3. 「程序就绪」不等于「这条链能用」—— 非 Impeller 后端必须**返回 null 而不是抛**，
//      且失败要粘住（Android 上 Impeller 回落到 Skia 的机器走的就是这条路）；
//   4. 闸门全不过时 `GlassRefract` 构造出的滤镜与 `GlassBlur` **逐字节相同**
//      —— 这是「换与不换只差真机上那一层」的唯一证据；
//   5. `LiquidTrack` 的默认值仍是「画彩虹 + 纯模糊」，且**全 app 只有底栏那一处**
//      传 `refract: true`、**没有任何一处**把彩边静态关掉（扫源码，剥过注释与字符串）；
//   6. `LiquidLens.spectral = false` 真的关掉了那圈彩色，**但没有**关掉玻璃本身
//      （凸出、白芯、折边都还在）；
//   7. 底栏那圈彩边是**折射的替身** —— 折射没挂上时它照旧画（「真空档」那条）；
//   8. 夹取参数（半径 / 带）是**纯函数**，半径小于 1 也不许抛。
//
// 还有一处**没有被守**，别以为它被守了：`_LensGlowPainter.shouldRepaint` 里的
// `old.spectral != spectral`。那层光晕与本体在同一个图层里，本体一重绘整幅 picture
// 就重录了 —— 删掉那一行没有任何用例会红（我试过）。它只是「每个入参都要进
// shouldRepaint」这条纪律的产物。
//
// 第 5 条是本轮最值钱的一条：`LiquidTrack` 是三处共用的（底栏 / 分段器 / 开关），
// 而折射的参数是按底栏那枚 64 高的胶囊量的 —— 46 宽的开关上带会被夹到 14、
// 位移 8 相当于钮高的 29%，那不是「边缘弯一点」，是整颗钮在抖。
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/core/design_tokens.dart';
import 'package:shiftassistantpro/core/app_motion.dart';
import 'package:shiftassistantpro/core/glass/glass.dart';
import 'package:shiftassistantpro/core/glass/glass_refraction.dart';
import 'package:shiftassistantpro/core/glass/liquid_lens.dart';
import 'package:shiftassistantpro/core/glass/liquid_lens_controller.dart';
import 'package:shiftassistantpro/core/widgets/liquid_track.dart';

import 'support/source_scan.dart';

/// 底栏那枚胶囊的高度。折射的三个参数都是按它量的，所以单独摆出来。
const double _navCapsuleH = 64;

/// 走一遍 `lib/`，返回「代码里（不含注释 / 字符串）出现 [needle]」的文件路径。
///
/// 排序是为了失败信息**确定**：`listSync` 的顺序取决于文件系统。
List<String> _filesMatching(String needle) {
  final hits = <String>[];
  for (final entity in Directory('lib').listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.dart')) continue;
    if (blankNonCode(entity.readAsStringSync()).contains(needle)) {
      hits.add(entity.path.replaceAll(r'\', '/'));
    }
  }
  hits.sort();
  return hits;
}

void main() {
  // ── 1. 参数 ─────────────────────────────────────────────────────────────

  test('折射参数是按底栏那枚 64 高胶囊量的，改它就得重新量一遍', () {
    // 带 20 = 胶囊高的三分之一（再宽就盖到图标下面，读起来像整块玻璃在抖）；
    // 位移 12 = 看得出弯、又不到「糊成一团」（模糊已降到 12，够结构）；
    // 厚度 0.35 = 法线被往中心拽多少；色散 0.18 = 冷暖分离的可见度上限；
    // 边光 1.0 = 菲涅尔反射的强度。
    //
    // 这几个数**同时**是「为什么不能无条件换进 LiquidTrack」的依据：46 宽的开关上
    // 带被 `clamp` 到 14、位移 12 是钮高（29）的 41%。
    final List<double> p = GlassRefraction.debugParams();
    expect(p[0], 20, reason: '折射带宽度变了 —— 这条是按 64 高胶囊量的');
    expect(p[1], 12, reason: '最大位移变了 —— 大了就糊成一团、小了看不出弯');
    expect(p[2], 0.35, reason: '法线朝中心的权重变了 —— 直边中段会失去弯折');
    expect(p[3], 0.18, reason: '色散变了 —— 大了就是彩虹环，不是玻璃');
    expect(p[4], 1.0, reason: '边光强度变了 —— 边缘会不再「发亮」');
    expect(
      p[1] / _navCapsuleH,
      lessThan(0.2),
      reason: '位移已经超过底栏胶囊高的 20% —— 那不是「边缘弯一点」',
    );
  });

  // ── 2. 闸门 ─────────────────────────────────────────────────────────────

  setUp(() {
    GlassRefraction.debugReset();
    lowEndDevice = false;
    liquidGlassEnabled.value = false;
    recomputeGlassTiers();
  });
  tearDown(() {
    GlassRefraction.debugReset();
    lowEndDevice = false;
    liquidGlassEnabled.value = false;
    recomputeGlassTiers();
  });

  test('程序没就绪时 filter 返回 null —— 闸门 2 在构造层就挡住了', () {
    expect(GlassRefraction.available, isFalse, reason: '开局就绪了 —— 闸门 2 失效');
    expect(
      GlassRefraction.filter(
        size: const Size(200, _navCapsuleH),
        dpr: 3,
        radius: _navCapsuleH / 2,
        blur: glassFilter(AppTokens.blurPanel),
      ),
      isNull,
      reason: '程序没就绪却造出了滤镜 —— 闸门 2 没起作用',
    );
  });

  test('「程序就绪」不等于「这条链能用」：非 Impeller 后端返回 null 而不是抛', () async {
    // **这是本轮最重要的一条。** 实测（探针跑在 `flutter test` 里）：
    //   · `FragmentProgram.fromAsset` 在 Skia 上**加载成功**（下面第一个断言就是它）；
    //   · 而 `ui.ImageFilter.shader` 在 Skia 上直接抛
    //     `UnsupportedError: ImageFilter.shader only supported with Impeller`。
    //
    // 于是 `isPlatformCapable` 那道闸门是**必要但不充分**的：Android 上 Impeller
    // 回落到 Skia 的机器（老设备 / Vulkan 不稳的机型 / `--no-enable-impeller` 的
    // 构建）平台判据过得去、程序也加载得出来，只有构造滤镜那一行会炸 —— 而它跑在
    // `GlassRefract.build` 里，每帧一次，底栏直接红屏，且**只在部分机型上**。
    //
    // 这条用例同时钉住三件事：加载得出来、不抛、失败粘住。
    await GlassRefraction.warmUp();
    await GlassRefraction.warmUp(); // 幂等：`main()` 与用例都可能调它
    expect(
      GlassRefraction.available,
      isTrue,
      reason: 'asset 没被打进 test bundle —— 「像素用例看不见折射」这个前提变了，'
          '这条用例与文件头那段说明都得重写',
    );

    final ui.ImageFilter? built = GlassRefraction.filter(
      size: const Size(200, _navCapsuleH),
      dpr: 3,
      radius: _navCapsuleH / 2,
      blur: glassFilter(AppTokens.blurPanel),
    );
    expect(built, isNull, reason: 'Skia 上造出了滤镜 —— 要么后端换了，要么没接住');
    expect(
      GlassRefraction.available,
      isFalse,
      reason: '失败没粘住 —— 每帧都会再抛一次',
    );
  });

  test('闸门派生规则：折射 = 液态档 ∧ 程序就绪；省电档一律关', () {
    // 判据只许有一处出口（`recomputeGlassTiers`）。别处再写一遍的话，
    // 「程序加载完成后再调一次」那条路就会漏掉一半。
    expect(
      liquidRefractionEnabled.value,
      isFalse,
      reason: '液态档关着，折射位却是 true',
    );

    liquidGlassEnabled.value = true;
    recomputeGlassTiers();
    expect(liquidGlassActive.value, isTrue, reason: '液态档没生效 —— 前提就不成立');
    expect(
      liquidRefractionEnabled.value,
      GlassRefraction.available,
      reason: '折射位必须等于「液态档 ∧ 程序就绪」—— 它不是第二个人说了算',
    );

    lowEndDevice = true;
    recomputeGlassTiers();
    expect(liquidGlassActive.value, isFalse);
    expect(
      liquidRefractionEnabled.value,
      isFalse,
      reason: '省电档下折射还开着 —— 这一档是给低端机留的，不该多付一次 backdrop',
    );
  });

  // ── 3. 退化路径与 GlassBlur 逐字节相同 ──────────────────────────────────

  testWidgets('闸门不过时 GlassRefract 挂的滤镜与 GlassBlur 完全一样', (tester) async {
    // 这是「调用点可以无条件换成 GlassRefract」的全部依据。滤镜差一点点，
    // 底栏在真机上就会比标准档糊得不一样 —— 而像素用例照样全绿。
    glassBlurDisabled.value = false;
    liquidRefractionEnabled.value = false;
    addTearDown(() => liquidRefractionEnabled.value = false);

    Future<ui.ImageFilter?> filterOf(Widget child) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(width: 200, height: _navCapsuleH, child: child),
            ),
          ),
        ),
      );
      final Finder f = find.byType(BackdropFilter);
      expect(f, findsOneWidget, reason: '这一档应该恰好挂一层 backdrop');
      return tester.widget<BackdropFilter>(f).filter;
    }

    final ui.ImageFilter? blur = await filterOf(
      const GlassBlur(sigma: AppTokens.blurPanel, child: SizedBox.expand()),
    );
    final ui.ImageFilter? refract = await filterOf(
      const GlassRefract(
        sigma: AppTokens.blurPanel,
        size: Size(200, _navCapsuleH),
        radius: _navCapsuleH / 2,
        child: SizedBox.expand(),
      ),
    );

    expect(refract, equals(blur), reason: '退化路径与 GlassBlur 不是同一个滤镜');
    expect(
      refract,
      equals(glassFilter(AppTokens.blurPanel)),
      reason: '滤镜不是 glassFilter(sigma) —— 那会把饱和度矩阵也一起换掉',
    );
  });

  testWidgets('省电档下 GlassRefract 连 backdrop 都不挂（与 GlassBlur 同一条路）', (tester) async {
    glassBlurDisabled.value = true;
    addTearDown(() => glassBlurDisabled.value = false);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 200,
              height: _navCapsuleH,
              child: GlassRefract(
                sigma: AppTokens.blurPanel,
                size: Size(200, _navCapsuleH),
                radius: _navCapsuleH / 2,
                child: SizedBox.expand(),
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.byType(BackdropFilter), findsNothing,
        reason: '省电档还挂着 backdrop —— 低端机上那是最贵的一笔');
  });

  // ── 4. 谁换了、谁没换 ───────────────────────────────────────────────────

  testWidgets('LiquidTrack 的默认值：不传时仍是「画彩虹 + 纯模糊」', (tester) async {
    // 默认值就是那三处的契约：分段器与开关**一个字都没传**，它们必须保持原样。
    final controller = LiquidLensController(
      slots: 3,
      pad: 0,
      liftWidth: AppMotion.lensLiftWidth,
      vsync: tester,
    );
    addTearDown(controller.dispose);
    final track = LiquidTrack(
      slots: 3,
      capsuleH: _navCapsuleH,
      pad: 0,
      controller: controller,
      contentBuilder: (BuildContext context, double itemW) =>
          const SizedBox.shrink(),
    );
    expect(track.spectral, isTrue, reason: '默认关掉了彩虹 —— 分段器与开关跟着一起没了');
    expect(track.refract, isFalse, reason: '默认开了折射 —— 46 宽的开关会被整颗弯掉');
  });

  testWidgets('底栏的彩边恒开：折射活没活着都照旧画', (tester) async {
    // 为什么要有这条：2026-11-05 用户报「底栏那个彩色边缘没有了」。原来的写法是
    // `spectral: refract ? !refractLive : spectral` —— 「折射活着就让彩边让位」，
    // 理由是「真 iOS 的玻璃几乎没有虹彩」。实测下来那圈折射带只有边缘几像素，
    // 而且 Skia 回落的机器上**根本没有**（`ImageFilter.shader` 在 Skia 上直接抛），
    // 于是拖动时那枚滴只剩白芯与折边。
    //
    // 现在两件同时画。这条用例守的正是那个**翻转**：闸门从 false 翻到 true，
    // 彩边必须一直在 —— 出图工装照不出来（静止帧本来就不画彩虹），只能在这里钉。
    final controller = LiquidLensController(
      slots: 3,
      pad: 0,
      liftWidth: AppMotion.lensLiftWidth,
      vsync: tester,
    );
    addTearDown(controller.dispose);
    addTearDown(() => liquidRefractionEnabled.value = false);

    Future<void> pumpTrack() async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 300,
              height: _navCapsuleH,
              // 底栏那一组参数：只有 `refract: true`，**不传 spectral**。
              // 传一个静态 `spectral: false` 正是这条用例要防的那个 bug。
              child: LiquidTrack(
                slots: 3,
                capsuleH: _navCapsuleH,
                pad: 0,
                controller: controller,
                refract: true,
                contentBuilder: (BuildContext context, double itemW) =>
                    const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
    }

    bool spectralPassed() =>
        tester.widget<LiquidLens>(find.byType(LiquidLens)).spectral;

    liquidRefractionEnabled.value = false;
    await pumpTrack();
    expect(
      spectralPassed(),
      isTrue,
      reason: '折射没挂上却把彩边收了 —— Skia 机器上这枚滴拖动时一点边缘光都没有',
    );

    liquidRefractionEnabled.value = true;
    await tester.pump();
    expect(
      spectralPassed(),
      isTrue,
      reason: '折射一活彩边就收掉了 —— 用户 2026-11-05 报的「彩色边缘没有了」'
          '正是这一条。彩边与折射是两个图层，谁也不替谁。',
    );

    // ③ 这一位仍然**是透传的**：调用方传 false 就该是 false。没有这一条，上面
    // 两条靠「把 spectral 写死成 true」也能过 —— 那会把分段器 / 开关的选择权一起没收。
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 300,
            height: _navCapsuleH,
            child: LiquidTrack(
              slots: 3,
              capsuleH: _navCapsuleH,
              pad: 0,
              controller: controller,
              refract: true,
              spectral: false,
              contentBuilder: (BuildContext context, double itemW) =>
                  const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(
      spectralPassed(),
      isFalse,
      reason: '传 false 读回来还是 true —— 这一位被写死了，调用方失去选择权',
    );
  });

  test('全 app 只有底栏那一处传 refract: true，且没有任何一处把彩边静态关掉', () {
    // 扫的是**剥过注释与字符串**的副本：否则注释里提一句就会把构建打红。
    const String navBar = 'lib/features/home/glass_nav_bar.dart';

    final refractOn = _filesMatching('refract: true');
    expect(
      refractOn,
      <String>[navBar],
      reason: '折射被开到了底栏之外。`GlassRefraction` 的三个参数是按底栏那枚 '
          '64 高胶囊量的，换到别的尺寸上就不是「边缘弯一点」了。',
    );

    // 彩边**恒开**（见 `LiquidTrack.spectral` 与上面那条用例）：任何一处写死
    // `spectral: false` 都会把那圈边缘光收掉，而折射带在 Skia 回落的机器上根本
    // 不存在 —— 拖动时只剩白芯与折边。分段器 / 开关 / 底栏三处一视同仁。
    final spectralOff = _filesMatching('spectral: false');
    expect(
      spectralOff,
      isEmpty,
      reason: '有调用点把画出来的彩虹静态关掉了 —— 折射失败时它不会自己回来，'
          '分段器 / 开关 / 底栏都会在拖动时变成「一枚没有边缘光的玻璃滴」。',
    );

    // 自证：`GlassRefract` 的调用点只有一处（`glass.dart` 是定义，不算调用）。
    final refractUses = _filesMatching('GlassRefract(')
      ..remove('lib/core/glass/glass.dart');
    expect(
      refractUses,
      <String>['lib/core/widgets/liquid_track.dart'],
      reason: 'GlassRefract 在别处被直接用了 —— 那会绕过 `refract` 那个开关，'
          '把「谁换了」这件事散到调用点上去。',
    );
  });

  // ── 4c. 底栏不叠第二圈边光 ───────────────────────────────────────────────

  testWidgets('底栏折射开着时不叠 CapsuleRimPainter —— 两圈相加就是 202 级白光',
      (tester) async {
    // 2026-11-05 用户报「深色下底栏边光太亮、刺眼」。根因不是参数调过头，是
    // **两圈边光叠在同一位置**：`CapsuleRimPainter`（探针光，0.62）＋
    // `_CapsuleEdgePainter`（厚玻璃主光，0.92），合成 1−(1−0.62)(1−0.92) ≈ 0.97 白，
    // 真机上沿 249 顶着 47 的底色（差 **202 级**）。改法是「底栏这一档不叠探针光，
    // 只留主光」，真机量到峰值 166 / 周边 45（差 120）。
    //
    // 为什么必须扫源码：把那个条件写回无条件，**像素用例一条都不会红** ——
    // 渲染工装在 Skia 上也照样画得出那圈白，没人会注意到尖峰又回到 202 级，
    // 直到用户再报一次「刺眼」。
    final code = blankNonCode(
      File('lib/core/widgets/liquid_track.dart').readAsStringSync(),
    );
    final uses = RegExp(r'CapsuleRimPainter\s*\(').allMatches(code).toList();
    expect(
      uses,
      hasLength(1),
      reason: '`liquid_track.dart` 里出现了 ${uses.length} 处 CapsuleRimPainter —— '
          '底栏只该有这一处（被 refract 包着）。多出来的那处没有人守，'
          '等于又把第二圈光加回底栏。',
    );

    final String before = code.substring(0, uses.single.start);
    final guards = RegExp(r'if \(([^)]*)\)').allMatches(before).toList();
    final guard = guards.isEmpty ? null : guards.last;
    expect(
      guard?.group(1)?.replaceAll(RegExp(r'\s+'), ''),
      '!refract',
      reason: 'CapsuleRimPainter 外面那层条件被改了（现在是 '
          '`if (${guard?.group(1)?.trim() ?? '无'} )`）。它必须是 `if (!refract)`：'
          '底栏折射开着时**不叠**这圈探针光，分段器与开关（没有第二层）照旧画。',
    );
    expect(
      before.substring(guard!.end),
      isNot(contains(';')),
      reason: '`if (!refract)` 的语句已经结束了，CapsuleRimPainter 落在条件外面 —— '
          '底栏又成了两圈光相加的 202 级。',
    );

    // 行为侧：真搭一棵 LiquidTrack，两种档位各数一次树里的这枚 painter。
    final controller = LiquidLensController(
      slots: 3,
      pad: 0,
      liftWidth: AppMotion.lensLiftWidth,
      vsync: tester,
    );
    addTearDown(controller.dispose);
    addTearDown(() => liquidRefractionEnabled.value = true);

    Future<void> pumpTrack({required bool refract}) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 300,
              height: _navCapsuleH,
              child: LiquidTrack(
                slots: 3,
                capsuleH: _navCapsuleH,
                pad: 0,
                controller: controller,
                refract: refract,
                contentBuilder: (BuildContext context, double itemW) =>
                    const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
    }

    int rims() => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .where((CustomPaint w) => w.painter is CapsuleRimPainter)
        .length;

    await pumpTrack(refract: false);
    expect(
      rims(),
      1,
      reason: '分段器 / 开关只有这一圈边光 —— 它没了，拖动时那枚滴一点亮带都不剩',
    );

    await pumpTrack(refract: true);
    expect(
      rims(),
      0,
      reason: '底栏又把探针光叠了回来：与主光合成 0.97 白，真机上沿差 202 级、刺眼',
    );
  });

  // ── 4b. 着色器的坐标前提：`uSize` 是**纹理**尺寸，不是容器 ──────────────

  test('着色器把容器尺寸另立成 uContainer —— uSize 是引擎覆写的纹理尺寸', () {
    // 这一条守的是一个**已经发生过**的 bug（v0.12.8 第一版）：着色器把 `uSize`
    // 当容器宽高用，而 `ImageFilter.shader` 会把第 0 个 vec2 uniform 覆写成
    // 「输入纹理的尺寸」。这条链的输入是上游那层高斯模糊的输出，模糊按
    // `ceil(√3·σ)` 对称外扩 —— σ=24 时每边约 42dp，而折射带只有 20dp，于是
    // 容器内**每一个像素**都满足 `-field >= uBand`，整条折射被自己的 early
    // return 吃干净：真机上「折射」== 纯模糊，一个像素都没弯过。
    //
    // 本地工装全绿也测不出来：`flutter test` 是 Skia，`filter()` 直接返回 null，
    // 着色器根本没跑过。所以这里只能守源码里的**前提**。
    final String frag =
        File('shaders/glass_refraction.frag').readAsStringSync();
    final String code = blankNonCode(frag).replaceAll(RegExp(r'\s+'), ' ');

    expect(code, contains('uniform vec2 uContainer'),
        reason: '容器尺寸没有单独一份 —— 一旦有人把它当成 uSize，折射带会整条'
            '落在容器外面（就是 v0.12.8 第一版那个 bug）');
    expect(code, contains('(uSize - uContainer)'),
        reason: '没有从两个尺寸之差反推模糊外扩出来的 padding');
    expect(code, contains('vec2 px = fragPx - pad'),
        reason: '几何没搬进容器空间');
    expect(code, contains('vec2 halfSize = uContainer * 0.5'),
        reason: '距离场的半尺寸取自了 uSize —— 容器会被算大一圈，边缘永远够不着');
    expect(code, isNot(contains('halfSize = uSize * 0.5')));
    // 采样留在纹理空间：位移加到 fragPx 上，不是容器空间的 px。
    expect(code, contains('toUv(fragPx)'));
    expect(code, contains('toUv(fragPx + bendR)'));
    expect(code, contains('toUv(fragPx + bendB)'));
  });

  test('容器尺寸灌在 floats 8/9 —— 别搬回 0/1，那两个引擎会覆写', () {
    final String src =
        File('lib/core/glass/glass_refraction.dart').readAsStringSync();
    final String code = blankNonCode(src).replaceAll(RegExp(r'\s+'), ' ');

    expect(code, contains('setFloat(8, size.width * dpr)'));
    expect(code, contains('setFloat(9, size.height * dpr)'));
    // 0/1 是 `uSize`，引擎自己会写；设了也是空操作，但留在那儿会让下一个人
    // 以为「容器尺寸已经灌进去了」，于是把着色器改回用 uSize。
    expect(code, isNot(contains('setFloat(0,')),
        reason: 'setFloat(0/1) 会被引擎覆写成纹理尺寸 —— 写在这儿是误导');
    expect(code, isNot(contains('setFloat(1,')));
  });

  // ── 5. spectral 真的关掉了什么、又没关掉什么 ───────────────────────────

  const Size canvas = Size(200, 120);
  const Size capsule = Size(120, _navCapsuleH);

  Widget capsuleStage(Widget lens) {
    final double top = (canvas.height - capsule.height) / 2;
    return SizedBox.fromSize(
      size: canvas,
      child: Stack(clipBehavior: Clip.none, children: <Widget>[
        Positioned(
          left: 0,
          top: top,
          width: capsule.width,
          height: capsule.height,
          child: const ColoredBox(color: Color(0xFFF5F6FA)),
        ),
        Positioned(
          left: 0,
          top: top,
          width: capsule.width,
          height: capsule.height,
          child: lens,
        ),
      ]),
    );
  }

  Future<List<int>> capture(WidgetTester tester, GlobalKey key) async {
    final RenderRepaintBoundary boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    late List<int> bytes;
    await tester.runAsync(() async {
      final ui.Image image = await boundary.toImage(pixelRatio: 1.0);
      bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!
          .buffer
          .asUint8List()
          .toList();
      image.dispose();
    });
    return bytes;
  }

  Future<List<int>> shot(
    WidgetTester tester, {
    required bool spectral,
    bool showRingCore = true,
    bool showRefractedEdge = true,
  }) async {
    tester.view.physicalSize = canvas;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const Color accent = Color(0xFF12B5A5);
    final LiquidLensShape shape = LiquidLensShape.of(
      itemW: capsule.width,
      capsuleH: capsule.height,
      pad: 0,
      centerPage: 0,
      lift: 1,
      velocity: AppMotion.lensVelocityRef,
      motionAngleDeg: spectralSweepRestAnchor,
    );

    final GlobalKey key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: capsuleStage(LiquidLens(
            size: capsule,
            outline: shape,
            lift: 1,
            isDark: false,
            accent: accent,
            spectral: spectral,
            showRingCore: showRingCore,
            showRefractedEdge: showRefractedEdge,
          )),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    return capture(tester, key);
  }

  /// 透镜范围内，色相离 [accent] 最远的那个像素偏了多少度。
  ///
  /// 只算**饱和度 > 0.25 且不透明**的像素：白芯与折边是低饱和的，它们的色相
  /// 是数值噪声，算进来会让断言变成抽奖。
  double maxHueDelta(List<int> px, Color accent) {
    final double base = HSLColor.fromColor(accent).hue;
    double worst = 0;
    for (int i = 0; i < px.length; i += 4) {
      if (px[i + 3] < 128) continue;
      final HSLColor c = HSLColor.fromColor(
          Color.fromARGB(px[i + 3], px[i], px[i + 1], px[i + 2]));
      if (c.saturation < 0.25) continue;
      double d = (c.hue - base).abs() % 360;
      if (d > 180) d = 360 - d;
      if (d > worst) worst = d;
    }
    return worst;
  }

  int alphaAt(List<int> px, int x, int y) =>
      px[(y * canvas.width.toInt() + x) * 4 + 3];

  /// 两张图有多少个像素不同（RGBA 任一通道）。
  ///
  /// 用来给「这一层到底画没画」当鉴别力：`showRingCore` / `showRefractedEdge`
  /// 这两层都是**细描边**，按坐标点采样的断言很容易恰好落在描边上或恰好躲开
  /// —— 全图逐像素比不会。
  int diffCount(List<int> a, List<int> b) {
    int n = 0;
    for (int i = 0; i < a.length; i += 4) {
      if (a[i] != b[i] ||
          a[i + 1] != b[i + 1] ||
          a[i + 2] != b[i + 2] ||
          a[i + 3] != b[i + 3]) {
        n++;
      }
    }
    return n;
  }

  /// 「近白」像素数：白芯那圈是 `Colors.white` 的描边压在彩色填充上（alpha 0.70），
  /// 所以合成结果不会真的到 255 —— 判据取「够亮 + 够灰」，只做**相对**比较。
  int nearWhiteCount(List<int> px) {
    int n = 0;
    for (int i = 0; i < px.length; i += 4) {
      if (px[i + 3] < 128) continue;
      final int r = px[i], g = px[i + 1], b = px[i + 2];
      final int lo = r < g ? (r < b ? r : b) : (g < b ? g : b);
      final int hi = r > g ? (r > b ? r : b) : (g > b ? g : b);
      if (lo >= 170 && hi - lo <= 60) n++;
    }
    return n;
  }

  testWidgets('spectral: false 真的关掉了那圈彩色（对照组：默认开着时它亮）', (tester) async {
    const Color accent = Color(0xFF12B5A5);
    final List<int> off = await shot(tester, spectral: false);
    final List<int> on = await shot(tester, spectral: true);

    expect(
      maxHueDelta(on, accent),
      greaterThan(30),
      reason: '对照组不亮 —— 这条用例失去鉴别力（透镜自己的光谱环没画出来）',
    );
    expect(
      maxHueDelta(off, accent),
      lessThan(12),
      reason: 'spectral: false 却还有走色相的像素 —— 底栏那圈彩虹没被关掉',
    );
  });

  testWidgets('关掉彩虹不等于关掉玻璃：凸出、白芯、折边一样都不少', (tester) async {
    // `showRingCore` / 折边那两层在 spectral 门控**之外**，是有意的：
    // 底栏关掉的只是「画出来的虹彩」，玻璃本身必须还在。
    //
    // ⚠️ 这条用例原先只断言了「凸出」（`top ± 2` 那两点的 alpha），名字里的
    // **白芯是假绿** —— 独立审查把 `if (showRingCore)` 恒关、并删掉
    // `_paintRefractedCapsuleEdge(canvas)` 那一行，用例照样全绿。现在三层各有一条：
    // 白芯用「近白像素数」的相对比较，折边用「开关前后有没有像素差别」。
    final List<int> px = await shot(tester, spectral: false);
    final List<int> noCore =
        await shot(tester, spectral: false, showRingCore: false);
    final List<int> noFold =
        await shot(tester, spectral: false, showRefractedEdge: false);
    final int top = ((canvas.height - capsule.height) / 2).round();

    expect(alphaAt(px, 60, top - 2), greaterThan(0),
        reason: 'spectral: false 之后透镜不再凸出胶囊 —— 那等于把玻璃也关了');
    expect(alphaAt(px, 60, top - 2), lessThan(255),
        reason: '凸出来的应该是玻璃，不是实心块');
    expect(alphaAt(px, 60, top + capsule.height.toInt() + 1), greaterThan(0),
        reason: '下沿没凸出 —— 同上');

    // 白芯：关掉它必须**看得见差别**，而且是「近白像素变少」这个方向。
    expect(
      nearWhiteCount(px),
      greaterThan(nearWhiteCount(noCore)),
      reason: 'showRingCore 开关没有让近白像素变少 —— 白芯那一圈根本没画',
    );
    expect(
      nearWhiteCount(px),
      greaterThan(0),
      reason: '一张没有近白像素的透镜 = 只剩一团色块，白芯丢了',
    );

    // 折边：那是一条 1.2 宽的描边，按点采样容易躲开，所以比整张图。
    expect(
      diffCount(px, noFold),
      greaterThan(0),
      reason: 'showRefractedEdge 开关没有任何像素差别 —— 折边那层根本没画',
    );

    // 关掉白芯之后玻璃本体照样凸出（这两层是叠在玻璃之上的，不是玻璃本身）。
    // ⚠️ 别断言「alpha 一模一样」：白芯那条 0.70 的白描边**就画在轮廓上**，
    // 关掉它这一点会差 2/255（249 → 247），那是正常的。
    expect(alphaAt(noCore, 60, top - 2), greaterThan(0),
        reason: '关掉白芯之后连凸出都没了 —— 那说明白芯不是描边，是轮廓本身');
    expect(alphaAt(noCore, 60, top - 2), lessThan(255),
        reason: '关掉白芯之后成了实心块 —— 同上');
  });

  // ── 6. 夹取参数是纯函数：半径小于 1 不许抛 ─────────────────────────────

  test('半径小于 1 时夹取参数不抛（`clamp` 的上下界会撞车）', () {
    // 独立审查抓出来的：`band.clamp(1.0, r)` 在 `0 < r < 1` 时下界大于上界，
    // Dart 抛 `ArgumentError`，而那一行在 `filter` 的 `try` **之前** —— 不会被
    // 「回落成 null」接住，而是每帧从 `GlassRefract.build` 抛出去、整页红屏。
    // 半径小于 1 不是理论情况：`LiquidTrack` 的半径取 `capsuleH / 2`。
    for (final double radius in <double>[0.0, 0.2, 0.5, 0.99, 1.0, 2.0, 26.0]) {
      final ({double radius, double band}) g = GlassRefraction.sanitizeGeometry(
        size: const Size(200, _navCapsuleH),
        radius: radius,
        band: GlassRefraction.debugParams()[0],
      );
      expect(g.band, greaterThanOrEqualTo(1.0),
          reason: '半径 $radius 时带被夹成了 ${g.band}');
      expect(g.radius, lessThanOrEqualTo(_navCapsuleH / 2),
          reason: '半径 $radius 没被短边夹住');
    }

    // 正常档位（底栏那枚 64 高胶囊）一个数都不该被动过。
    final ({double radius, double band}) nav = GlassRefraction.sanitizeGeometry(
      size: const Size(200, _navCapsuleH),
      radius: _navCapsuleH / 2,
      band: GlassRefraction.debugParams()[0],
    );
    expect(nav.radius, _navCapsuleH / 2);
    expect(nav.band, GlassRefraction.debugParams()[0]);
  });

  // ── 7. 边光的亮度：只钉结构不算数，渲出来量 ─────────────────────────────

  testWidgets('底栏边光亮度：深色上端压到 122 级、浅色上端压暗 85 级', (tester) async {
    // 用户报的是**亮度**（深色刺眼、浅色看不见），而亮度只活在渲出来的像素里。
    // 只钉结构（`if (!refract)` 那条）拦不住有人把 0.42 改回 0.92 —— 结构守住了、
    // 白光照样回来，全套照样全绿，直到用户再报一次。
    //
    // 量的位置就是真机上看到的那个：胶囊**上沿**那一列，背景是页面底色
    // （深色 47 / 浅色 239）。这台工装与真机的偏差 ≤3 级 —— 真机 166 / 45、
    // 这里 169 / 47；浅色真机 158 对 245、这里 154 对 239。
    tester.view.physicalSize = const Size(1200, 300);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = LiquidLensController(
      slots: 3,
      pad: 6,
      liftWidth: 10,
      vsync: tester,
    );
    addTearDown(controller.dispose);

    final ({int bg, int extreme}) dark =
        await _probeRimEdge(tester, dark: true, controller: controller);
    expect(dark.extreme, greaterThan(dark.bg),
        reason: '深色上端应当比底色**亮** —— 它是一层白光');
    expect(dark.extreme - dark.bg, closeTo(122, 4),
        reason: '深色上沿与底色差 ${dark.extreme - dark.bg} 级，目标 122。'
            '改回 0.92 那道白就是 202 级 —— 用户报「刺眼」的正是这个数');

    final ({int bg, int extreme}) light =
        await _probeRimEdge(tester, dark: false, controller: controller);
    expect(light.extreme, lessThan(light.bg),
        reason: '浅色上端必须是**暗**线：白线压在 239 的近白底上读不出来'
            '（改前只有 5~11 级，用户原话「浅色尤其上边看不清」）');
    expect(light.bg - light.extreme, closeTo(85, 4),
        reason: '浅色上沿只压暗了 ${light.bg - light.extreme} 级，目标 85');
  });
}

/// 把真 `LiquidTrack` 渲到离屏位图上，量**胶囊上沿**那一条的亮度。
///
/// 背景是**胶囊内填色的替身**，不是页面底色：真机量得底色 **47 / 239**（边光本来
/// 就压在这层内填色上，物理上取它才对），而页面底色 `AppTokens.bgDark` #0B0B10 = 11、
/// `AppTokens.bgLight` #F5F6FA = 245 —— 边光是半透明的，基准一换整条护栏的数就废了，
/// 别把这里的 47 / 239 当页面底色抄走。返回（底色, 上沿极值）：深色取最大（白光），
/// 浅色取最小（暗线）。
///
/// 只读红通道（`:882` 的 `at()`）：白光与 ink 边光在三个通道上相等，够用；将来若换成
/// 暖色边光，红通道就不再代表亮度，得改成按亮度加权。
Future<({int bg, int extreme})> _probeRimEdge(
  WidgetTester tester, {
  required bool dark,
  required LiquidLensController controller,
}) async {
  final GlobalKey key = GlobalKey();
  await tester.pumpWidget(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      brightness: dark ? Brightness.dark : Brightness.light,
      useMaterial3: true,
    ),
    home: Scaffold(
      backgroundColor: Colors.transparent,
      body: RepaintBoundary(
        key: key,
        child: Container(
          color: dark ? const Color(0xFF2F2F2F) : const Color(0xFFEFEFEF),
          alignment: Alignment.center,
          child: SizedBox(
            width: 300,
            height: _navCapsuleH,
            child: LiquidTrack(
              refract: true,
              slots: 3,
              capsuleH: _navCapsuleH,
              pad: 6,
              controller: controller,
              contentBuilder: (BuildContext context, double itemW) =>
                  const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();

  final RenderRepaintBoundary boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  late Uint8List px;
  late int w;
  late int h;
  await tester.runAsync(() async {
    final ui.Image img = await boundary.toImage(pixelRatio: 3.0);
    w = img.width;
    h = img.height;
    final ByteData? data =
        await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    px = data!.buffer.asUint8List();
    img.dispose();
  });

  int at(int x, int y) => px[(y * w + x) * 4];
  final int x0 = w ~/ 2;
  final int bg = at(x0, 4);
  // 从顶上往下走：第一条与底色差 >15 的行就是胶囊上沿。
  int y = 4;
  while (y < h && (at(x0, y) - bg).abs() <= 15) {
    y++;
  }
  int extreme = at(x0, y);
  for (int k = y; k < h && k < y + 14; k++) {
    final int v = at(x0, k);
    if (dark ? v > extreme : v < extreme) extreme = v;
  }
  return (bg: bg, extreme: extreme);
}
