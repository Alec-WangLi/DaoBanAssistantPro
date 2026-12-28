// app/test/hit_target_48_test.dart
//
// D15（批次 4b）：共享可点件命中区 ≥ `AppSizes.tapTargetMin`（48dp），且**不占布局**
// ——视觉尺寸 = 布局尺寸（`tester.getSize` 量），命中区靠 `HitTarget` 在控件边界外
// 补出来（`tester.tapAt` 点在边界外 1–7dp 的扩展区里，动作必须触发）。按 brief：
// 覆盖 glass_choice_chip / glass_step_button / glass_segment（两档）/ 可点 GlassPill /
// 底栏项（胶囊高 64/52 ≥ 48）。
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/core/app_icons.dart';
import 'package:shiftassistantpro/core/app_sizes.dart';
import 'package:shiftassistantpro/core/glass/glass.dart';
import 'package:shiftassistantpro/core/widgets/app_icon.dart';
import 'package:shiftassistantpro/core/widgets/glass_action_button.dart';
import 'package:shiftassistantpro/core/widgets/glass_choice_chip.dart';
import 'package:shiftassistantpro/core/widgets/glass_pill.dart';
import 'package:shiftassistantpro/core/widgets/glass_segment.dart';
import 'package:shiftassistantpro/core/widgets/glass_step_button.dart';
import 'package:shiftassistantpro/core/widgets/hit_target.dart';
import 'package:shiftassistantpro/features/home/glass_nav_bar.dart';

void main() {
  tearDown(() => liquidGlassActive.value = false);

  /// 收集语义树里带 tap 动作的节点（D15：`androidTapTargetGuideline` 量的就是
  /// 这些节点的 `rect`）。跳过已并入父节点的（`isMergedIntoParent`，与 Flutter
  /// 官方 guideline 同口径）。
  List<SemanticsNode> tapNodes(WidgetTester tester) {
    final List<SemanticsNode> out = <SemanticsNode>[];
    void visit(SemanticsNode n) {
      if (!n.isMergedIntoParent &&
          n.getSemanticsData().hasAction(SemanticsAction.tap)) {
        out.add(n);
      }
      n.visitChildren((SemanticsNode c) {
        visit(c);
        return true;
      });
    }

    final SemanticsNode root =
        tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!;
    visit(root);
    return out;
  }

  testWidgets('语义几何：可点件 tap 节点的 rect ≥ 48（androidTapTargetGuideline 口径）',
      (tester) async {
    // ① GlassChoiceChip（视觉 32）
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: GlassChoiceChip(
            label: '白班',
            color: Colors.blue,
            selected: false,
            onTap: () {},
          ),
        ),
      ),
    ));
    final SemanticsHandle h1 = tester.ensureSemantics();
    await tester.pump();
    final List<SemanticsNode> chipNodes = tapNodes(tester);
    expect(chipNodes, isNotEmpty, reason: 'chip 的 tap 节点要在语义树里');
    for (final SemanticsNode n in chipNodes) {
      expect(n.rect.width, greaterThanOrEqualTo(48 - 0.01),
          reason: 'chip 语义矩形宽 ${n.rect} 应 ≥ 48（命中区 48）');
      expect(n.rect.height, greaterThanOrEqualTo(48 - 0.01),
          reason: 'chip 语义矩形高 ${n.rect} 应 ≥ 48（命中区 48）');
    }
    expect(chipNodes.any((n) => n.label.contains('白班')), isTrue,
        reason: '合并语义后标签保留');
    h1.dispose();

    // ② GlassStepButton（44）
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: GlassStepButton(icon: AppIcons.chevronPrevious, onTap: () {}),
        ),
      ),
    ));
    final SemanticsHandle h2 = tester.ensureSemantics();
    await tester.pump();
    for (final SemanticsNode n in tapNodes(tester)) {
      expect(n.rect.height, greaterThanOrEqualTo(48 - 0.01),
          reason: 'step button 语义矩形高 ${n.rect} 应 ≥ 48');
    }
    h2.dispose();

    // ③ 可点 GlassPill（视觉 36 / 40 / 44）
    for (final double h in <double>[
      AppSizes.sizePillCompact,
      AppSizes.sizePill,
      AppSizes.sizePillTall,
    ]) {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Center(
            child: GlassPill(
              onTap: () {},
              height: h,
              padding: EdgeInsets.zero,
              child: const SizedBox(width: 20, height: 20),
            ),
          ),
        ),
      ));
      final SemanticsHandle hp = tester.ensureSemantics();
      await tester.pump();
      final List<SemanticsNode> pillNodes = tapNodes(tester);
      expect(pillNodes, isNotEmpty);
      for (final SemanticsNode n in pillNodes) {
        expect(n.rect.height, greaterThanOrEqualTo(48 - 0.01),
            reason: 'pill h=$h 语义矩形高 ${n.rect} 应 ≥ 48');
        expect(n.rect.width, greaterThanOrEqualTo(48 - 0.01),
            reason: 'pill h=$h 语义矩形宽 ${n.rect} 应 ≥ 48');
      }
      hp.dispose();
    }

    // ④ GlassSegment（两档，视觉 44）：整颗分段器是一个 tap 节点（现有语义结构
    //    本来就是整行合并的一个节点，标签为各段文字），矩形高须 ≥ 48。
    for (final bool liquid in <bool>[false, true]) {
      liquidGlassActive.value = liquid;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 300,
              child: GlassSegment(
                count: 3,
                selectedIndex: 0,
                onSelected: (_) {},
                itemBuilder: (i, sel) => Text('段$i'),
              ),
            ),
          ),
        ),
      ));
      await tester.pump();
      final SemanticsHandle hs = tester.ensureSemantics();
      await tester.pump();
      final List<SemanticsNode> segNodes = tapNodes(tester);
      expect(segNodes, isNotEmpty, reason: 'liquid=$liquid：分段器 tap 节点存在');
      for (final SemanticsNode n in segNodes) {
        expect(n.rect.height, greaterThanOrEqualTo(48 - 0.01),
            reason: 'liquid=$liquid：分段器语义矩形高 ${n.rect} 应 ≥ 48');
      }
      hs.dispose();
    }
  });

  testWidgets('GlassChoiceChip：布局 32（不撑高），命中区 48（上下各 8 的扩展区可点）',
      (tester) async {
    int taps = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: GlassChoiceChip(
            label: '白班',
            color: Colors.blue,
            selected: false,
            onTap: () => taps++,
          ),
        ),
      ),
    ));
    final Finder chip = find.byType(GlassChoiceChip);
    final Size size = tester.getSize(chip);
    expect(size.height, GlassChoiceChip.visualHeight,
        reason: '命中区扩展不占布局：chip 仍占 32 高（原来外层 Padding 撑到 48）');
    final Rect r = tester.getRect(chip);
    // 边界外 7dp（在 48 命中矩形内，8−7=1 余量）→ 应触发。
    await tester.tapAt(Offset(r.center.dx, r.top - 7));
    await tester.tapAt(Offset(r.center.dx, r.bottom + 7));
    expect(taps, 2, reason: '视觉上 32 的 chip，上下各 8dp 扩展区必须可点（命中 48）');
    // 边界外 9dp（超出 48 命中矩形）→ 不该触发。
    await tester.tapAt(Offset(r.center.dx, r.top - 9));
    expect(taps, 2, reason: '命中区有界：48 以外不响应');
  });

  testWidgets('GlassStepButton：布局 44（视觉不变），命中区 ≥48', (tester) async {
    int taps = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: GlassStepButton(
            icon: AppIcons.chevronPrevious,
            onTap: () => taps++,
          ),
        ),
      ),
    ));
    final Finder step = find.byType(GlassStepButton);
    final Size size = tester.getSize(step);
    expect(size.height, AppSizes.sizePillTall,
        reason: '视觉 / 布局 44 不变（命中区靠 HitTarget 不占布局地补）');
    final Rect r = tester.getRect(step);
    await tester.tapAt(Offset(r.center.dx, r.top - 1));
    expect(taps, 1, reason: '顶部边界外 1dp（44→48 的扩展区）可点');
    await tester.tapAt(Offset(r.center.dx, r.bottom + 1));
    expect(taps, 2, reason: '底部边界外 1dp 可点');
  });

  testWidgets('GlassSegment 两档（标准 / 液态）：布局 44，命中区 ≥48（上下扩展区可点）',
      (tester) async {
    for (final bool liquid in <bool>[false, true]) {
      liquidGlassActive.value = liquid;
      final List<int> picked = <int>[];
      // Center 的盒子铺满整屏（有富余）：HitTarget 的扩展区要落在祖先盒内才收得到
      // 命中；紧贴 child 的父盒（Row/Wrap）由调用点套 `HitTargetPassthrough` 透传
      // （v0.15.21，见本文件末尾）。
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 300,
            child: Center(
              child: GlassSegment(
                count: 3,
                selectedIndex: 0,
                height: AppSizes.sizeSegment,
                onSelected: picked.add,
                itemBuilder: (i, sel) => Text('$i'),
              ),
            ),
          ),
        ),
      ));
      await tester.pump();
      final Finder seg = find.byType(GlassSegment);
      final Size size = tester.getSize(seg);
      expect(size.height, AppSizes.sizeSegment,
          reason: 'liquid=$liquid：布局高仍是 44（命中扩展不占布局）');
      final Rect r = tester.getRect(seg);
      // 点在第三格正上方、边界外 1dp：x 保留 → 选中第 2 格（dx 判格不能丢）。
      await tester.tapAt(Offset(r.left + r.width * 5 / 6, r.top - 1));
      await tester.pumpAndSettle();
      expect(picked, <int>[2],
          reason: 'liquid=$liquid：上方扩展区可点，且按 x 落到第 3 格');
    }
  });

  testWidgets('GlassPill(onTap)：布局 = 视觉高，命中区 ≥ 48×48', (tester) async {
    for (final double h in <double>[
      AppSizes.sizePillCompact,
      AppSizes.sizePill,
      AppSizes.sizePillTall,
    ]) {
      int taps = 0;
      // 给 Row 一个有富余的父级（高 100）：紧 Row 里由 `HitTargetPassthrough` 透传
      // （见本文件末尾）；这里验的是 `HitTarget` 自身的矩形判定。
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 200,
            height: 100,
            child: Row(
              children: [
                // 左侧留 20：让 r.left−1 落在 Row 盒内（有富余的父盒不裁命中）。
                const SizedBox(width: 20),
                GlassPill(
                  onTap: () => taps++,
                  height: h,
                  padding: EdgeInsets.zero,
                  child: const SizedBox(width: 20, height: 20),
                ),
                const Spacer(),
              ],
            ),
          ),
        ),
      ));
      final Finder pill = find.byType(GlassPill);
      final Size size = tester.getSize(pill);
      expect(size.height, h, reason: '可点 pill 布局高 = 视觉高 $h（不撑到 48）');
      final Rect r = tester.getRect(pill);
      final double dy = (AppSizes.tapTargetMin - h) / 2 - 1; // 扩展区里、边界外 1dp
      await tester.tapAt(Offset(r.center.dx, r.top - dy));
      await tester.tapAt(Offset(r.center.dx, r.bottom + dy));
      expect(taps, 2, reason: 'h=$h：上下扩展区（命中 48）可点');
      // 横向：内容窄于 48 时左右也要补到 48。
      await tester.tapAt(Offset(r.left - 1, r.center.dy));
      expect(taps, 3, reason: 'h=$h：左侧扩展区可点（命中宽 ≥48）');
    }
  });

  testWidgets('GlassActionButton：small 档（图标随字号 0.9× 后 44 高）命中区/语义仍 ≥48',
      (tester) async {
    // 场景：small(0.9×) 时内容高 = max(图标 18, 文字 16.8) + 2×12 = 44 < 48，
    // 若不套 HitTarget，androidTapTargetGuideline 量语义矩形 44 报红。
    await tester.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(
            size: const Size(800, 800), textScaler: const TextScaler.linear(0.9)),
        child: Scaffold(
          body: Center(
            child: GlassActionButton(
              variant: GlassActionVariant.secondary,
              icon: const AppIcon(AppIcons.add),
              label: '添加闹钟',
              onPressed: () {},
            ),
          ),
        ),
      ),
    ));
    final Finder btn = find.byType(GlassActionButton);
    final Size size = tester.getSize(btn);
    expect(size.height, greaterThanOrEqualTo(44),
        reason: '布局高仍是内容高（small 档 44，不被撑到 48）');
    expect(size.height, lessThanOrEqualTo(46),
        reason: 'small 档内容高 44（图标 18 + 上下 12）');
    final SemanticsHandle h = tester.ensureSemantics();
    await tester.pump();
    final List<SemanticsNode> nodes = tapNodes(tester);
    expect(nodes, isNotEmpty);
    for (final SemanticsNode n in nodes) {
      expect(n.rect.height, greaterThanOrEqualTo(48 - 0.01),
          reason: 'GlassActionButton 语义矩形高 ${n.rect} 应 ≥ 48');
    }
    h.dispose();
  });

  testWidgets('底栏项：胶囊高 ≥ 48（标准 / 液态 × 常规 / 短屏）', (tester) async {
    for (final bool liquid in <bool>[false, true]) {
      for (final Size vp in <Size>[const Size(420, 900), const Size(900, 420)]) {
        liquidGlassActive.value = liquid;
        tester.view.physicalSize = vp;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final PageController controller = PageController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(MaterialApp(
          home: Scaffold(
            bottomNavigationBar: GlassNavBar(
              controller: controller,
              items: const <(IconData, String)>[
                (AppIcons.calendar, '日历'),
                (AppIcons.alarm, '闹钟'),
                (AppIcons.todo, '待办'),
                (AppIcons.person, '我的'),
              ],
            ),
          ),
        ));
        await tester.pump(const Duration(milliseconds: 50));
        final Size cap = tester.getSize(find.byKey(const Key('nav-capsule')));
        expect(cap.height, greaterThanOrEqualTo(AppSizes.tapTargetMin),
            reason: 'liquid=$liquid vp=$vp：底栏胶囊高 ≥ 48');
      }
    }
  });

  // ── 紧父容器（v0.15.21 真机 C1 / C3 / C5）─────────────────────────────
  // 真机实测：`HitTarget` 套在视觉 36–44 的控件上、父 Row/Wrap 高度紧贴视觉时，
  // 视觉外 1–3dp、48 语义矩形内的点在父盒的 `size.contains` 闸门就被拦掉。
  // 修法：调用点在紧 Row/Wrap 外包一层语义中性的 `HitTargetPassthrough`。
  testWidgets('HitTargetPassthrough：紧 Row(40) 里 GlassPill 视觉顶外 2dp 可点，布局不变',
      (tester) async {
    int taps = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: Padding(
            // 模拟日历顶栏：上下留白在 Padding 里（12 / 8），Row 自身紧贴 40。
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: HitTargetPassthrough(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GlassPill(
                    onTap: () => taps++,
                    height: AppSizes.sizePill,
                    padding: EdgeInsets.zero,
                    child: const SizedBox(width: 80, height: 20),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ));
    final Finder pill = find.byType(GlassPill);
    expect(tester.getSize(pill).height, AppSizes.sizePill,
        reason: '透传层不占布局：pill 仍是 40 高');
    final Rect r = tester.getRect(pill);
    await tester.tapAt(Offset(r.center.dx, r.top - 2));
    expect(taps, 1, reason: '紧 Row 里视觉顶外 2dp（48 命中区内）也要点得中');
    await tester.tapAt(Offset(r.center.dx, r.bottom + 2));
    expect(taps, 2, reason: '视觉底外 2dp 可点');
    await tester.tapAt(Offset(r.center.dx, r.top - 5));
    expect(taps, 2, reason: '40→48 只扩 4dp，视觉外 5dp 在命中区外，不响应');
  });

  testWidgets('HitTargetPassthrough：紧 Row(44) 里 GlassStepButton 视觉顶外 1dp 可点',
      (tester) async {
    int taps = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: HitTargetPassthrough(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GlassStepButton(
                    icon: AppIcons.chevronPrevious,
                    onTap: () => taps++,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ));
    final Finder step = find.byType(GlassStepButton);
    expect(tester.getSize(step).height, AppSizes.sizePillTall,
        reason: '透传层不占布局：step 仍是 44 高');
    final Rect r = tester.getRect(step);
    await tester.tapAt(Offset(r.center.dx, r.top - 1));
    expect(taps, 1, reason: '紧 Row 里视觉顶外 1dp（44→48）可点');
    await tester.tapAt(Offset(r.center.dx, r.bottom + 1));
    expect(taps, 2, reason: '视觉底外 1dp 可点');
  });

  testWidgets('HitTargetPassthrough：紧 Wrap(32) 里 GlassChoiceChip 视觉顶外 3dp 可点',
      (tester) async {
    int taps = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: HitTargetPassthrough(
              child: Wrap(
                spacing: AppSizes.tapTargetMin,
                children: [
                  GlassChoiceChip(
                    label: '事假',
                    color: Colors.teal,
                    selected: false,
                    onTap: () => taps++,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ));
    final Finder chip = find.byType(GlassChoiceChip);
    expect(tester.getSize(chip).height, GlassChoiceChip.visualHeight,
        reason: '透传层不占布局：chip 仍是 32 高');
    final Rect r = tester.getRect(chip);
    await tester.tapAt(Offset(r.center.dx, r.top - 3));
    expect(taps, 1, reason: '紧 Wrap 里视觉顶外 3dp（48 命中区内）也要点得中');
    await tester.tapAt(Offset(r.center.dx, r.top - 9));
    expect(taps, 1, reason: '32→48 上下各扩 8dp，视觉外 9dp 在命中区外，不响应');
  });

  testWidgets('HitTargetPassthrough 语义中性：紧 Row 里两颗 GlassPill 仍是两个 tap 节点',
      (tester) async {
    Widget pill(String label) => GlassPill(
          onTap: () {},
          padding: EdgeInsets.zero,
          child: Text(label),
        );
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: HitTargetPassthrough(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [pill('甲'), const SizedBox(width: 16), pill('乙')],
              ),
            ),
          ),
        ),
      ),
    ));
    final SemanticsHandle h = tester.ensureSemantics();
    await tester.pump();
    final List<SemanticsNode> nodes = tapNodes(tester);
    expect(nodes.length, 2,
        reason: '透传层不设语义边界、不合并子语义：一排按钮不能并成一个节点');
    expect(nodes.where((n) => n.label.contains('甲')).length, 1);
    expect(nodes.where((n) => n.label.contains('乙')).length, 1);
    h.dispose();
  });

  testWidgets('E1① 核对：工作/休息 GlassSegment 布局高在 1.0× 与 1.5× 都是 44',
      (tester) async {
    for (final double scale in <double>[1.0, 1.5]) {
      await tester.pumpWidget(MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(
            size: const Size(400, 800),
            textScaler: TextScaler.linear(scale),
          ),
          child: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 300,
                child: GlassSegment(
                  count: 2,
                  selectedIndex: 0,
                  onSelected: (_) {},
                  itemBuilder: (i, selected) => Center(
                    child: Text(
                      i == 0 ? '工作' : '休息',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: selected ? Colors.white : Colors.black,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ));
      await tester.pump();
      expect(tester.getSize(find.byType(GlassSegment)).height,
          AppSizes.sizeSegment,
          reason: 'scale=$scale：GlassSegment 是固定 44 高（文本不撑高布局）');
    }
  });
}
