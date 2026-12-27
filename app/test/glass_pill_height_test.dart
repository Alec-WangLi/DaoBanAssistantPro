// app/test/glass_pill_height_test.dart
//
// 两处**唯一入口**的胶囊命中高度（v0.12.0 Task 5）。
//
// 背景：这两处原来各是一颗裸 `TextButton`，M3 默认 `minimumSize` 40 +
// `MaterialTapTargetSize.padded` ⇒ **48dp 命中区**。换成 `GlassPill` 之后命中区
// 就等于它自己那个 `Container(height:)`，**没有任何额外扩展**。第一版我写了 32
// —— 那是**整整 32** 的命中区，而这两处都是唯一入口（「管理模板」是模板管理的
// 唯一入口；「去开启」是那几项权限的唯一引导），不能缩。改回仓库既有的
// 「紧凑入口」那一档 **36**（与待办页的「重复待办」「已完成 N 条」同档）。
//
// 这个用例钉的是**实际渲染出来的尺寸**，不是源码里的常量 —— 改常量不核等于没改。
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/core/app_sizes.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/core/widgets/glass_pill.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/domain/schedule_template.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';
import 'package:shiftassistantpro/features/calendar/shift_template_picker_screen.dart';
import 'package:shiftassistantpro/features/profile/permission_screen.dart';

import 'support/plugin_channels.dart';

/// 紧凑入口那一档的**视觉**高度（D15 批次 4b 起命中区由 `HitTarget` 补到
/// `tapTargetMin` 48，视觉与布局高度仍是 36）。
const double _compactEntryHeight = 36;

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    L10n.locale = 'zh';
  });
  tearDown(() => L10n.locale = 'zh');

  /// 量一个 `GlassPill` 的**渲染布局尺寸**（= 视觉尺寸，命中区扩展不占布局）。
  Size pillSize(WidgetTester tester, Finder pill) {
    expect(pill, findsWidgets, reason: '没找到胶囊：$pill');
    return tester.getSize(pill.first);
  }

  /// 命中区 ≥ 48：点在胶囊**上边界外 1dp**（视觉之外、HitTarget 的扩展区里）必须能触发。
  Future<void> expectHitOutside(WidgetTester tester, Finder pill) async {
    final Rect r = tester.getRect(pill.first);
    expect(r.height, lessThan(AppSizes.tapTargetMin),
        reason: '视觉 / 布局高 36 < 48，命中区必须靠扩展补');
    await tester.tapAt(Offset(r.center.dx, r.top - 1));
    await tester.pump();
  }

  /// 视觉胶囊高仍是 36（命中区补到 48 只在外层，不改观感）。
  void expectVisualCompact(WidgetTester tester, Finder pill) {
    final visual = find.descendant(
      of: pill.first,
      matching: find.byWidgetPredicate(
          (w) => w is Container && w.constraints?.maxHeight == _compactEntryHeight),
    );
    expect(visual, findsOneWidget, reason: '视觉胶囊应保持 36 高');
  }

  testWidgets('倒班方式选择：分组标题旁的「管理」胶囊命中高 48（视觉 36）、且按内容定宽', (tester) async {
    // 窄屏：命中区与内容宽都要在最容易出问题的那一档成立。
    tester.view.physicalSize = const Size(200, 400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = AppRepository(db);
    // 「我的模板」那一组只在库里有模板时才出现 —— 那正是「管理」入口所在的分组。
    await repo.saveTemplate(ScheduleTemplate.fromSchedule(
      ShiftSchedule(
        name: '白夜休',
        anchorDate: DateTime.utc(2026, 1, 1),
        classes: const [
          ShiftClass(name: '白班', abbr: '白'),
          ShiftClass(name: '休班', abbr: '休'),
        ],
        cycle: const [0, 0, 1],
      ),
      name: '我的模板',
    ));

    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: const MaterialApp(home: ShiftTemplatePickerScreen()),
    ));
    await tester.pumpAndSettle();

    final pill = find.ancestor(
      of: find.text(L10n.manageTemplates),
      matching: find.byType(GlassPill),
    );
    final size = pillSize(tester, pill);
    expect(size.height, _compactEntryHeight,
        reason: '「管理」是模板管理的唯一入口，视觉 / 布局高保持 36（命中区由 HitTarget 补到 48）');
    expectVisualCompact(tester, pill);
    await expectHitOutside(tester, pill);
    expect(size.width, lessThan(120),
        reason: '要按内容定宽，别铺满整行（铺满会读成一条行）');
  });

  testWidgets('权限页：「去开启 / 去查看」胶囊命中高 48（视觉 36）、且按内容定宽', (tester) async {
    stubPluginChannels();
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await AppRepository(db).ensureSeeded();

    // 2026-12-03 起权限明细搬进了 `PermissionScreen`（「我的」页只剩摘要行），
    // 胶囊也跟着搬进来 —— 这里直接渲染子页，不再从「我的」页滚下去找。
    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: const MaterialApp(home: PermissionScreen()),
    ));
    // **不能 `pumpAndSettle`**：权限检测要走一串原生方法（同旧「我的」页那条注释）。
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }

    // 整页里的 `GlassPill` 就是权限入口（去开启 / 去查看），所以直接量全部，
    // 逐个数都必须是 36 高、按内容定宽、且命中区 ≥ 48。
    final pills = find.byType(GlassPill);
    final count = tester.widgetList(pills).length;
    expect(count, greaterThan(0), reason: '权限页本该渲染出「去开启 / 去查看」入口');
    for (var i = 0; i < count; i++) {
      final size = tester.getSize(pills.at(i));
      expect(size.height, _compactEntryHeight,
          reason: '第 $i 个权限入口视觉高掉到 ${size.height}（应保持 36）');
      expectVisualCompact(tester, pills.at(i));
      await expectHitOutside(tester, pills.at(i));
      // 铺满整行会读成一条行（`ListTile.trailing` 是有限宽，不套 `IntrinsicWidth`
      // 就会铺满 —— 见调用点的注释）。屏宽 360，给一个明显小于整行的上界。
      expect(size.width, lessThan(160),
          reason: '第 $i 个权限入口铺满了整行（${size.width}）');
    }
  });
}
