// app/tool/visual/render_screens_test.dart
//
// 把主要界面渲染成 PNG 到 `app/build/visual/`。
//
//   toolchain/flutter/bin/flutter test tool/visual/render_screens_test.dart
//
// 用途是**看**，不是比对：没有 golden 基线，不因像素差异失败。唯一的断言是
// 「渲染期间没有布局溢出」——把肉眼才能发现的问题固定成可回归的信号。
//
// 界面清单与变体在 visual_screens.dart，与对比度审计共用同一份。

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/state/app_settings.dart';
import 'package:shiftassistantpro/features/calendar/calendar_screen.dart';
import 'package:shiftassistantpro/core/design_tokens.dart';
import 'package:shiftassistantpro/core/widgets/glass_check.dart';
import 'package:shiftassistantpro/core/widgets/glass_segment.dart';
import 'package:shiftassistantpro/core/widgets/glass_switch.dart';
import 'package:shiftassistantpro/features/home/home_shell.dart';
import 'package:shiftassistantpro/features/calendar/shift_template_picker_screen.dart';
import 'package:shiftassistantpro/features/calendar/schedule_editor_screen.dart';
import 'package:shiftassistantpro/features/calendar/shift_color_picker.dart';
import 'package:shiftassistantpro/features/schedule/schedule_screen.dart';

import '../../test/support/fixed_clock.dart';
import 'visual_harness.dart';
import 'visual_screens.dart';
import 'package:shiftassistantpro/core/clock.dart';

/// 渲染用例统一带超时：工装里一旦有东西卡住（比如取像没切到真实异步区），
/// 要看到一条明确的失败，而不是一个永远不结束的进程。
void visualTest(String description, Future<void> Function(WidgetTester) body) {
  testWidgets(description, body, timeout: const Timeout(Duration(seconds: 45)));
}

void main() {
  // 固定时钟：2026-10-15（kAnchor，5 行月）—— 视觉截图 / 基线 / 金样不随墙钟漂移。
  useFixedNow();
  // 字体与 locale 数据都必须在这里装：只有 setUpAll 不在 fake_async 的伪造
  // 时钟区里，真 I/O 才会完成（详见 ensureVisualFonts 的注释）。
  setUpAll(() async {
    await initializeDateFormatting('zh');
    await initializeDateFormatting('en');
    await ensureVisualFonts();
  });

  setUp(setUpVisualPrefs);
  // 档位是模块级标志，会在用例之间残留 —— 每个用例收尾都拨回标准档，
  // 免得「液态档那几条」把后面所有屏都染上。
  tearDown(useStandardGlassTier);

  /// 每个用例一套干净的库，避免前一个用例的改动漏到后一个的图里。
  Future<AppDatabase> freshDb() async {
    final db = await makeVisualDatabase();
    addTearDown(db.close);
    return db;
  }

  for (final screen in visualScreens) {
    for (final variant in visualVariants) {
      visualTest('${screen.title} · ${variant.label}', (tester) async {
        failOnOverflow(tester);
        final db = await freshDb();
        final extraPrefs = <String, Object>{
          ...(screen.needsOnboardingPrefs ? onboardingPrefs : const {}),
          ...screenExtraPrefs(screen.slug),
        };
        // ⚠️ **屏单里「液态档」不能只靠 prefs。** 读档位的那些屏是 `appSettingsProvider`
        // 的 `_load()` 把 prefs 落实到模块级标志上的；而**不读那个 provider 的屏**
        // （响铃页就是）prefs 根本落不到标志上 —— 拍出来与标准档**逐字节相同**。
        // v0.10.1 踩过一次，这次是它的新变种：`47_ringing_liquid` 第一版两张图一模一样，
        // 是**出图时当场看出来的**（不是任何断言抓到的）。
        if (extraPrefs['liquidGlass'] == true) useLiquidGlassTier();
        await renderScreen(
          tester,
          name: '${screen.slug}_${variant.suffix}',
          home: await screen.build(db),
          overrides: <Override>[databaseProvider.overrideWithValue(db)],
          brightness: variant.brightness,
          language: variant.language,
          size: variant.size,
          extraPrefs: extraPrefs,
        );
      });
    }
  }

  // 「窄屏 × 大字号」这两档（v0.11.12 新增）。
  //
  // 字号自管（设计 §3）之后，「大字号下长什么样」**只由我们自己那一档决定**，
  // 而此前屏单里一屏都没有 —— 那一维在图上结构性地看不见，v0.9.9 那个农历截断
  // 与 v0.11.12 这一整轮都是这么漏出去的。
  //
  // **只铺常用的那几屏**：全部 39 屏 × 多档会把图数翻几倍，而
  // `text_fit_guard_test.dart` 已经在**每一档 × 两个保证宽度 × 中英**下盯着
  // 「有没有字被吃掉」了 —— 这里要的是「还读不读得出来」，只需要看那几屏。
  for (final cfg in const <({String suffix, Size size})>[
    (suffix: 'xl360', size: kPhone360Size),
    (suffix: 'xl320', size: kPhone320Size),
  ]) {
    for (final slug in const <String>[
      '00_home_shell',
      '01_calendar',
      '05_todos',
      '02_editor',
      '03_management',
      '07_profile',
      '88_supporter_christmas_on',
      // 外观页 Christmas 入口这一节紧跟在材质卡下面（v0.14.29）；窄屏 + 特大档
      // 下副标题折行后会不会把这一行撑破，只有这一档看得见。
      '98_appearance_christmas_entry',
      // 整圈圣诞挂件在窄屏 + 特大档下的墨迹环（v0.14.30）：弹窗 / 弹层的
      // 标题、按钮、把手都变宽变高，挂件还压不压得到它们只有这一档看得见。
      '96_dialog_frost',
      '97_sheet_frost',
      '100_dialog_frost_long',
      '101_sheet_frost_header',
      // v0.14.31：圣诞过场 + 三页挂件 + 三档贺卡的窄屏特大字号档。
      '102_christmas_celebration',
      '103_alarm_frost',
      '104_todos_frost',
      '106_profile_frost',
      '107_supporter_scene_frost',
      // 备注角标这一屏在 420×900 上放得下；补进窄屏 + 特大档，是为了让
      // 「信息卡被压住时备注还在不在」也有图可看（v0.14.17）。
      '86_calendar_note_mark',
    ]) {
      final screen = visualScreens.firstWhere((s) => s.slug == slug,
          orElse: () => throw StateError('屏单里没有 $slug —— 屏改名了？'));
      visualTest('${screen.title} · ${cfg.suffix}', (tester) async {
        failOnOverflow(tester);
        final db = await freshDb();
        final extraPrefs = <String, Object>{
          ...(screen.needsOnboardingPrefs ? onboardingPrefs : const {}),
          ...screenExtraPrefs(screen.slug),
        };
        if (extraPrefs['liquidGlass'] == true) useLiquidGlassTier();
        await renderScreen(
          tester,
          name: '${screen.slug}_${cfg.suffix}',
          home: await screen.build(db),
          overrides: <Override>[databaseProvider.overrideWithValue(db)],
          size: cfg.size,
          fontSize: AppFontSize.extraLarge,
          extraPrefs: extraPrefs,
        );
      });
    }
  }

  // 「宽横屏」（平板 / 车机）这两档（v0.11.14 新增）。
  //
  // 在此之前屏单里**从来没有过「宽且不矮」这一档**（只有 900×420 那个「宽且矮」的
  // 手机横屏），于是日历页的宽屏版式在图上**结构性地看不见**——用户 2026-10-13 从
  // 车机上拍回来的五条反馈，全都是这一档的事。这条循环就是那双眼睛。
  //
  // **不做成 `visualVariants` 的新变体**：那会给 39 屏各加两档（+78 张），
  // 而真正需要人眼的只有这六屏。
  for (final cfg in const <({String suffix, Size size})>[
    (suffix: 'wide', size: kWideSize),
    (suffix: 'car', size: kCarSize),
  ]) {
    for (final slug in const <String>[
      '00_home_shell',
      '01_calendar',
      '05_todos',
      '06_alarm',
      '07_profile',
      '02_editor',
    ]) {
      final screen = visualScreens.firstWhere((s) => s.slug == slug,
          orElse: () => throw StateError('屏单里没有 $slug —— 屏改名了？'));
      visualTest('${screen.title} · ${cfg.suffix}', (tester) async {
        failOnOverflow(tester);
        final db = await freshDb();
        final extraPrefs = <String, Object>{
          ...(screen.needsOnboardingPrefs ? onboardingPrefs : const {}),
          ...screenExtraPrefs(screen.slug),
        };
        if (extraPrefs['liquidGlass'] == true) useLiquidGlassTier();
        await renderScreen(
          tester,
          name: '${screen.slug}_${cfg.suffix}',
          home: await screen.build(db),
          overrides: <Override>[databaseProvider.overrideWithValue(db)],
          size: cfg.size,
          extraPrefs: extraPrefs,
        );
      });
    }
  }

  // 「工作机横屏」（780×360 + 系统栏 24/48，v0.14.10 新增）。
  //
  // 用户 2026-12-02 的第二、三条反馈都出在这一档：横屏闹钟两段列表上下各分到
  // 71dp、横屏日历的今日卡被裁掉上半截。此前工装里最矮的横屏是 900×420（而且
  // **不带系统栏**）—— 这一档结构性地看不见，与 v0.14.7 是同一个教训。
  //
  // `padding` 必须给：横屏手机上 24 + 48 正好把可用高从 360 压到 288，
  // 而那 72dp 就是「装得下 / 装不下」的分界。
  const Size workLandscape = kWorkLandscapeSize;
  final FakeViewPadding workLandscapePadding =
      fakePadding(deviceProfile('work_landscape').padding);
  for (final slug in const <String>[
    '00_home_shell',
    '01_calendar',
    '06_alarm',
  ]) {
    final screen = visualScreens.firstWhere((s) => s.slug == slug,
        orElse: () => throw StateError('屏单里没有 $slug —— 屏改名了？'));
    visualTest('${screen.title} · work_landscape', (tester) async {
      failOnOverflow(tester);
      final db = await freshDb();
      final extraPrefs = <String, Object>{
        ...(screen.needsOnboardingPrefs ? onboardingPrefs : const {}),
        ...screenExtraPrefs(screen.slug),
      };
      if (extraPrefs['liquidGlass'] == true) useLiquidGlassTier();
      await renderScreen(
        tester,
        name: '${screen.slug}_work_landscape',
        home: await screen.build(db),
        overrides: <Override>[databaseProvider.overrideWithValue(db)],
        size: workLandscape,
        padding: workLandscapePadding,
        extraPrefs: extraPrefs,
      );
    });
  }

  // 「折叠屏 / 平板竖持」（2026-11-30 新增）。
  //
  // 折叠展开态（701×841）是「宽且不矮」里最极端的一档 —— 比 420×900 宽 67%、
  // 比 1280×800 窄 45%，同时踩「两栏并排」与「内容被拉伸」两种版式风险；折叠外屏
  // （424×820）则是「窄而长」，比 320×640 更极端；平板竖持（800×1280）与既有的
  // wide（1280×800）是两条分支（内容区 800 vs 1280）。
  //
  // **不做成 `visualVariants` 的新变体**：那会给 67 屏各加四档（+268 张），而真正
  // 需要人眼的只有这六屏 —— 与 wide/car 同一个权衡。
  //
  // 折叠展开另出一份**特大字号**：这一档最容易暴露信息密度问题（v0.14.7 的六行月份
  // 正是「同一屏在两个维度同时到极限」才漏出去的）。
  //
  // 尺寸常量在 `visual_harness.dart`（`kFoldOpenSize` 等），与 `text_fit_guard_test`
  // 共用同一份 —— 换口径只改那一处。
  for (final cfg in const <({String suffix, Size size, AppFontSize font})>[
    (suffix: 'fold_open', size: kFoldOpenSize, font: AppFontSize.standard),
    (suffix: 'fold_open_xl', size: kFoldOpenSize, font: AppFontSize.extraLarge),
    (suffix: 'fold_cover', size: kFoldCoverSize, font: AppFontSize.standard),
    (suffix: 'tablet', size: kTabletSize, font: AppFontSize.standard),
  ]) {
    for (final slug in const <String>[
      '00_home_shell',
      '01_calendar',
      '05_todos',
      '02_editor',
      '06_alarm',
      '07_profile',
    ]) {
      final screen = visualScreens.firstWhere((s) => s.slug == slug,
          orElse: () => throw StateError('屏单里没有 $slug —— 屏改名了？'));
      visualTest('${screen.title} · ${cfg.suffix}', (tester) async {
        failOnOverflow(tester);
        final db = await freshDb();
        final extraPrefs = <String, Object>{
          ...(screen.needsOnboardingPrefs ? onboardingPrefs : const {}),
          ...screenExtraPrefs(screen.slug),
        };
        if (extraPrefs['liquidGlass'] == true) useLiquidGlassTier();
        await renderScreen(
          tester,
          name: '${screen.slug}_${cfg.suffix}',
          home: await screen.build(db),
          overrides: <Override>[databaseProvider.overrideWithValue(db)],
          size: cfg.size,
          fontSize: cfg.font,
          extraPrefs: extraPrefs,
        );
      });
    }
  }

  // 「主流宽度 393×873 / 411×891」（2026-12-23 设备矩阵补齐，device_matrix.dart）：
  // 只出 6 个核心屏 × 标准字号 × 浅色中文留人眼可看的图；全部 13 档 × 四档字号 ×
  // 中英的结构 / 文字 / 触控 / 对比度不变量由 `visual_invariant_test.dart` 覆盖。
  for (final deviceId in const <String>['phone_393', 'phone_411']) {
    final device = deviceProfile(deviceId);
    for (final slug in const <String>[
      '00_home_shell',
      '01_calendar',
      '02_editor',
      '05_todos',
      '06_alarm',
      '07_profile',
    ]) {
      final screen = visualScreens.firstWhere((s) => s.slug == slug,
          orElse: () => throw StateError('屏单里没有 $slug —— 屏改名了？'));
      visualTest('${screen.title} · ${device.id}', (tester) async {
        failOnOverflow(tester);
        final db = await freshDb();
        final extraPrefs = <String, Object>{
          ...(screen.needsOnboardingPrefs ? onboardingPrefs : const {}),
          ...screenExtraPrefs(screen.slug),
        };
        if (extraPrefs['liquidGlass'] == true) useLiquidGlassTier();
        await renderScreen(
          tester,
          name: '${screen.slug}_${device.id}',
          home: await screen.build(db),
          overrides: <Override>[databaseProvider.overrideWithValue(db)],
          device: device,
          extraPrefs: extraPrefs,
        );
      });
    }
  }

  // 「向下滚动后」：首屏之下的内容（权限卡、自定义闹钟列表……）也要拍得到，
  // 清单见 `visualScrollDown`。只出浅色 / 深色两档——滚动后要看的是**版式与
  // 文案**，跟语言、横竖屏无关，每档都出一份只是把图数翻倍。
  for (final entry in visualScrollDown.entries) {
    final screen = visualScreens.firstWhere(
      (s) => s.slug == entry.key,
      orElse: () => throw StateError(
          'visualScrollDown 里的 ${entry.key} 不在 visualScreens 里 —— 屏改名了？'),
    );
    for (final variant in visualVariants
        .where((v) => v.suffix == 'light' || v.suffix == 'dark')) {
      visualTest('${screen.title} · ${variant.label} · 向下滚动后', (tester) async {
        failOnOverflow(tester);
        final db = await freshDb();
        await renderScreen(
          tester,
          name: '${screen.slug}_${variant.suffix}_scrolled',
          home: await screen.build(db),
          overrides: <Override>[databaseProvider.overrideWithValue(db)],
          brightness: variant.brightness,
          language: variant.language,
          size: variant.size,
          extraPrefs: <String, Object>{
            ...(screen.needsOnboardingPrefs ? onboardingPrefs : const {}),
            ...screenExtraPrefs(screen.slug),
          },
          beforeCapture: (t) async {
            // 拖主滚动区：各屏的首个 Scrollable 就是页面本身（列表 / 滚动容器）。
            await t.drag(find.byType(Scrollable).first, Offset(0, -entry.value));
            await settleVisual(t);
          },
        );
      });
    }
  }

  // 液态档那枚选中块的两档「活的」状态（v0.10.15）——
  // **静止帧拍不到它们**，而这一轮的全部内容就在这两档上：按住时四面鼓出、
  // 拖动时沿运动方向形变且边缘挤过格子里的字。手势必须真按下去（形状由弹簧与
  // 速度驱动，喂参数是拍不出真东西的）。
  for (final (String slug, String title, double dragBy)
      in <(String, String, double)>[
    ('49_calendar_lens_press', '日历 · 液态档选中块 · 按住', 0),
    ('50_calendar_lens_drag', '日历 · 液态档选中块 · 拖动中', 46),
  ]) {
    visualTest(title, (tester) async {
      failOnOverflow(tester);
      final db = await freshDb();
      useLiquidGlassTier();
      await renderScreen(
        tester,
        name: slug,
        home: const CalendarScreen(),
        overrides: <Override>[databaseProvider.overrideWithValue(db)],
        extraPrefs: <String, Object>{'liquidGlass': true},
        // ⚠️ **「在动」的那一档不许 `settleVisual`**：它推 60 帧，而手指停住不动
        // → 速度衰减到 0 → 拍出来的其实是「按住但静止」，**形变与彩边一个都看不到**。
        // 这正是 v0.10.6 在底栏上踩过的那个坑（`40_nav_lens_dragging` 当年就是这么
        // 拍的）；「拖动中」这一屏要是也稳稳地拍，等于什么都没拍。
        //
        // ⚠️ **「按住」那一档也不能 settle**：`settleVisual` 推 60 帧（每帧 16ms），
        // 加上前面按住那 20 帧就过了 500ms —— **长按判定会在这里触发**，于是这一屏
        // 拍到的其实是「长按之后」：块不再鼓起、反倒竖起了那枚水带（第六轮加上带子
        // 之后它在图上当场现形；在那之前它一直是个「什么都看不出来」的错状态）。
        // 代价：少推 60 帧，页面底下那层极慢的光晕背景会停在另一个相位上，
        // 与基线逐张比时会多出一片弥散的小差异（已知、可解释）。
        settleAfterCapture: false,
        beforeCapture: (WidgetTester t) async {
          // 起点取今天那一格（选中块默认落在今天）；不能找 `calendar-selection-block`
          // 的**位置**去按 —— 那枚块在拖动中会跟着走，而起点得是格子。
          final TestGesture g = await t.startGesture(t.getCenter(
              find.byKey(ValueKey('day-card-${appNow().day}'))));
          for (int i = 0; i < 20; i++) {
            await t.pump(const Duration(milliseconds: 16)); // 过按住闸门
          }
          if (dragBy == 0) return;
          // 46px = 半格 28 + 被竞技场 slop 吃掉的 18 —— 落点正好在两格之间，
          // 右边那格的内容才会被透镜边缘挤到。
          const int steps = 8;
          for (int i = 0; i < steps; i++) {
            await g.moveBy(Offset(dragBy / steps, 0));
            await t.pump(const Duration(milliseconds: 16));
          }
        },
      );
    });
  }

  // 点「今天」那一跳的**中途**（v0.10.17）。用户 2026-10-01 报的就是这一下：
  // 「点完别的日期再点今天，返回的动画还是以前那种效果」—— 位置由
  // `AnimatedPositioned` 隐式走时，速度恒为 0、挤压场盯着终点，于是既没有彩边、
  // 也没有形变、块飞过的格子一点反应都没有。静止帧拍不到这一档，必须真点。
  visualTest('日历 · 液态档选中块 · 点「今天」飞回去', (tester) async {
    failOnOverflow(tester);
    final db = await freshDb();
    useLiquidGlassTier();
    final int today = appNow().day;
    final int other = today >= 15 ? today - 10 : today + 10; // 一定在 1..25 里
    await renderScreen(
      tester,
      name: '51_calendar_lens_flight',
      home: const CalendarScreen(),
      overrides: <Override>[databaseProvider.overrideWithValue(db)],
      extraPrefs: <String, Object>{'liquidGlass': true},
      settleAfterCapture: false,
      beforeCapture: (WidgetTester t) async {
        await t.tap(find.byKey(ValueKey('day-card-$other')));
        await settleVisual(t); // 先落到远处那一格
        await t.tap(find.byIcon(Icons.today_outlined));
        // 5 帧（80ms）≈ 飞了大半：块卡在格子之间，彩边亮着、底下几格正被挤。
        for (int i = 0; i < 5; i++) {
          await t.pump(const Duration(milliseconds: 16));
        }
      },
    );
  });

  // 长按拖选**到一半**那条水带（v0.10.18）。静止帧拍不到它 —— 必须真长按、真拖，
  // 而且**不许松手**（松手就弹选择层、带子也就没了）。
  visualTest('日历 · 液态档拖选那条水带', (tester) async {
    failOnOverflow(tester);
    final db = await freshDb();
    useLiquidGlassTier();
    await renderScreen(
      tester,
      name: '52_calendar_range_band',
      home: const CalendarScreen(),
      overrides: <Override>[databaseProvider.overrideWithValue(db)],
      extraPrefs: <String, Object>{'liquidGlass': true},
      settleAfterCapture: false,
      beforeCapture: (WidgetTester t) async {
        // 2 日（周五）→ 18 日（周日）：**跨三行**，两个真端头都看得见，
        // 中间那一整行是满的。
        final TestGesture g = await t
            .startGesture(t.getCenter(find.byKey(const ValueKey('day-card-2'))));
        for (int i = 0; i < 40; i++) {
          await t.pump(const Duration(milliseconds: 16)); // 过长按判定
        }
        final Offset from =
            t.getCenter(find.byKey(const ValueKey('day-card-2')));
        final Offset to = t.getCenter(find.byKey(const ValueKey('day-card-18')));
        const int steps = 16;
        for (int i = 0; i < steps; i++) {
          await g.moveBy((to - from) / steps.toDouble());
          await t.pump(const Duration(milliseconds: 16));
        }
        // 收尾再推两帧：末端还在淌 —— 那一帧才拍得到鼓出与彩边。
        await t.pump(const Duration(milliseconds: 16));
        addTearDown(g.up);
      },
    );
  });

  visualTest('日历 · 点开某天', (tester) async {
    failOnOverflow(tester);
    final db = await freshDb();
    await renderScreen(
      tester,
      name: '01_calendar_day_selected',
      home: const CalendarScreen(),
      overrides: <Override>[databaseProvider.overrideWithValue(db)],
      beforeCapture: (t) async {
        // 选一个「非今天」的日子，日详情卡才会展开出班次与时间。
        final day = appNow().add(const Duration(days: 2));
        await t.tap(find.text('${day.day}').first);
      },
    );
  });

  // 「两字简称」的日历：内置模板的简称都是单字，单字看不出胶囊放不放得下两个
  // 字。v0.7.1 真机上两个字的简称被省略成「上…」、系统字号放大后整串消失 ——
  // 这类问题只有看图能发现，所以单出一张。
  visualTest('日历 · 两字简称', (tester) async {
    failOnOverflow(tester);
    final db = await freshDb();
    await makeLongCycleCurrent(db);
    await renderScreen(
      tester,
      name: '09_calendar_long_abbr',
      home: const CalendarScreen(),
      overrides: <Override>[databaseProvider.overrideWithValue(db)],
    );
  });

  // 「大字号」的日历：**我们自己的最大档**（`AppFontSize.extraLarge`）。
  //
  // v0.11.12 起字号只由 App 决定（系统那一维被根部那层 `MediaQuery` 整个换掉了），
  // 于是「大字号下长什么样」这件事**只由我们这一档决定** —— 它必须有一张图看着。
  //
  // ⚠️ 它原来传的是 `textScale: 1.8`（平台字号）。那个参数在 v0.11.12 之后是
  // **空操作**：根部会把平台报上来的 scaler 整个换掉，继续传它只会拍出一张与标准档
  // 逐像素相同的图 —— 看着像在测，其实什么也没测。工装的字号入口现在是 `AppFontSize`。
  //
  // 与「搜索落空」那张同理，它没有进 `visualScreens`（记录类型加可选字段要改全部
  // 24 条），所以对比度审计不覆盖它 —— 这一屏用的也全是既有令牌与既有配色。
  visualTest('日历 · 大字号（最大档）', (tester) async {
    failOnOverflow(tester);
    final db = await freshDb();
    await renderScreen(
      tester,
      name: '20_calendar_large_font',
      home: const CalendarScreen(),
      overrides: <Override>[databaseProvider.overrideWithValue(db)],
      fontSize: AppFontSize.extraLarge,
    );
  });

  // 新建弹窗里选了「每周」的样子：星期胶囊那一排的间距、选中态、以及它与
  // 「重复」四档胶囊的上下关系，只有看图才知道对不对。它是**内部状态**
  //（`_EventFields` 不公开），只能靠首帧之后真点。同理它没进 `visualScreens`
  //（记录类型加可选字段要改全部 24 条），对比度审计因此不覆盖这一张 ——
  // 这屏用的全是既有令牌与既有配色。
  visualTest('待办 · 新建弹窗选了每周', (tester) async {
    failOnOverflow(tester);
    final db = await freshDb();
    await renderScreen(
      tester,
      name: '26_todo_dialog_weekly',
      home: const ScheduleScreen(),
      overrides: <Override>[databaseProvider.overrideWithValue(db)],
      beforeCapture: (t) async {
        await t.tap(find.byIcon(Icons.add_outlined));
        await settleVisual(t);
        await t.tap(find.text(L10n.repeatWeekly));
        await settleVisual(t);
      },
    );
  });

  // 「折叠区展开后」：归档那几行的长相只有展开才看得到，而展开是一次**点击** ——
  // 静止帧拍不到。跟 `26_todo_dialog_weekly` 同一条路：首帧之后真点一下。
  //
  // **库里要同时有「一次性」与「重复待办的历史行」两种已完成**（v0.11.4）：
  // 前者在归档里有勾选框（取消就回主列表）、后者没有（那个系列可能已经走到下一次，
  // 放回来会同时有两条没做完的，生成器随后又把旧的收回去）—— 两种形态同框才看得出来，
  // 而这是这一版最要紧的一处判据。基础种子里只有一次性的，所以这里再补一条重复的。
  visualTest('待办 · 归档折叠区展开', (tester) async {
    failOnOverflow(tester);
    final db = await freshDb();
    await seedRecurringTodo(db);
    await renderScreen(
      tester,
      name: '54_todos_archive_open',
      home: const ScheduleScreen(),
      overrides: <Override>[databaseProvider.overrideWithValue(db)],
      beforeCapture: (t) async {
        await t.tap(find.byIcon(Icons.keyboard_arrow_down));
        await settleVisual(t);
      },
    );
  });

  // 勾完那一条「已划掉 · 撤销」的提示条（v0.11.4）。提示条是命令式的（挂在
  // `ScaffoldMessenger` 的覆盖层上），静止帧拍不到 —— 首帧之后真点一下那个勾才会出现。
  // 「撤销」那颗动作的配色与触摸大小只有看图才知道对不对。
  visualTest('待办 · 勾完出现的「撤销」', (tester) async {
    failOnOverflow(tester);
    final db = await freshDb();
    await renderScreen(
      tester,
      name: '55_todos_undo_snack',
      home: const ScheduleScreen(),
      overrides: <Override>[databaseProvider.overrideWithValue(db)],
      beforeCapture: (t) async {
        await t.tap(find.byType(GlassCheck).first);
        await settleVisual(t);
      },
    );
  });

  // 取色层（v0.11.6）：16 颗预设 + 色相条 + 饱和度/明度方盘 + 两颗真的日历小样
  // 同框。它是**命令式弹层**，静止帧拍不到 —— 首帧之后真点一下班次行末那颗色点，
  // 走的正是用户那条路。深浅两档各出一张：方盘与游标在深色下的边界靠什么读出来，
  // 只有出图才知道。
  for (final (String suffix, Brightness b) in <(String, Brightness)>[
    ('', Brightness.light),
    ('_dark', Brightness.dark),
  ]) {
    visualTest('取色层${suffix.isEmpty ? " · 浅色" : " · 深色"}', (tester) async {
      failOnOverflow(tester);
      final db = await freshDb();
      await renderScreen(
        tester,
        name: '57_shift_color_picker$suffix',
        home: ScheduleEditorScreen(scheduleId: await currentScheduleId(db)),
        overrides: <Override>[databaseProvider.overrideWithValue(db)],
        brightness: b,
        beforeCapture: (t) async {
          await t.tap(find.byKey(const ValueKey('shift-color-dot-0')));
          await settleVisual(t);
        },
      );
    });
  }

  // 颜色值敲错时输入框的样子：警示色是界面层的配色，单测只能断言 `errorText` 在不在，
  // 「看着像不像一句提示」只有出图知道。
  visualTest('取色层 · 颜色值非法', (tester) async {
    failOnOverflow(tester);
    final db = await freshDb();
    await renderScreen(
      tester,
      name: '58_shift_color_bad_hex',
      home: ScheduleEditorScreen(scheduleId: await currentScheduleId(db)),
      overrides: <Override>[databaseProvider.overrideWithValue(db)],
      beforeCapture: (t) async {
        await t.tap(find.byKey(const ValueKey('shift-color-dot-0')));
        await settleVisual(t);
        // ⚠️ **必须限定在取色层里**：后面那一页编辑器自己也有输入框
        // （班次名称 / 简称），不加限定 `enterText` 会报 "Too many elements"。
        await t.enterText(
          find.descendant(
            of: find.byType(ShiftColorPickerBody),
            matching: find.byType(TextField),
          ),
          '#zzz',
        );
        await settleVisual(t);
      },
    );
  });

  // 搜不到倒班方式那张空态。**只能单独一个用例**：搜索词 `_query` 是选择页的
  // 内部状态、构造参数进不去，必须首帧之后真敲一次字（`beforeCapture`）。
  // 也正因为它没法进 `visualScreens`（记录类型加可选字段要改全部 24 条），
  // 对比度审计不覆盖这一张 —— 那条空态用的全是既有令牌（rowPrimary /
  // rowSecondary / inkMuted），没有新引入的配色。
  visualTest('倒班方式选择 · 搜索落空', (tester) async {
    failOnOverflow(tester);
    final db = await freshDb();
    await renderScreen(
      tester,
      name: '19_template_picker_no_match',
      home: const ShiftTemplatePickerScreen(),
      overrides: <Override>[databaseProvider.overrideWithValue(db)],
      beforeCapture: (t) async {
        // 用一个**真实存在、但不在内置模板里**的班表名 —— 这正是这条反馈的原形。
        await t.enterText(find.byType(TextField), '上12休24');
        await t.pumpAndSettle();
      },
    );
  });

  // 底栏 · 液态 · 按住拖到一半。
  //
  // **静止帧拍不到这一档的全部** —— 凸出胶囊、沿运动方向拉伸、光谱环与那条被折射的
  // 边，都只在**按住**的时候才发生（松手就没了）。所以要起手拖动、**拖到一半停住**
  // 再取像。
  //
  // 时序不能省：这个 `GestureDetector` 同时挂着 tap 与横向拖动两个识别器，
  // `onTapDown` 要等竞技场裁决（`kPressTimeout` = 100ms）才触发；升程的闸门
  // （`lensHoldDelay` = 110ms）再晚一点。先按 30ms 一帧推够这两段，再拖。
  // **五档变体全出**，不是只出手机那一张。
  //
  // 这条屏一开始只渲了 420×900 一张 —— 于是**小窗 200×400 那一档从头到尾没被
  // 「看过」**，而窄窗恰好是「透镜整个画不出来」那个 Critical 的现场（工装出图的
  // 意义就在这里；AGENTS.md 里「没有屏单 = 没有眼睛」已经记过两次，这是第三次）。
  for (final variant in visualVariants) {
    visualTest('底栏 · 液态 · 按住拖到一半 · ${variant.label}', (tester) async {
      failOnOverflow(tester);
      final db = await freshDb();
      await renderScreen(
        tester,
        name: '40_nav_lens_dragging_${variant.suffix}',
        home: const HomeShell(),
        overrides: <Override>[databaseProvider.overrideWithValue(db)],
        brightness: variant.brightness,
        language: variant.language,
        size: variant.size,
        // 液态档必须走 prefs —— 只拨模块标志会被 `_load()` 覆盖回去（v0.10.1 踩过）。
        extraPrefs: <String, Object>{...onboardingPrefs, 'liquidGlass': true},
        beforeCapture: (t) async {
          final Rect nav = t.getRect(find.byKey(const Key('glass-nav-bar')));
          final TestGesture g = await t.startGesture(
              Offset(nav.left + nav.width * 0.25, nav.center.dy));
          addTearDown(g.up); // 取像之后不松手会留下一个未完成的指针
          for (int i = 0; i < 12; i++) {
            await t.pump(const Duration(milliseconds: 30));
          }
          for (int i = 0; i < 8; i++) {
            await g.moveBy(const Offset(12, 0));
            await t.pump(const Duration(milliseconds: 16));
          }
        },
      );
    });
  }

  // 底栏 · 液态 · **正在动**（手指还在走的那一刻）。
  //
  // 与上面那条 `40_nav_lens_dragging` 是**故意的反例**，两条缺一不可：
  // 那一条在 `beforeCapture` 之后会被 `settleVisual`（60 帧）稳住，而手指停在原地
  // —— 于是透镜速度衰减到 0。**光谱环、折边、形变全都由速度驱动**，所以那一屏拍到的
  // 其实是「按住但静止」，恰好是这个档位唯一一切都正常的那个状态。
  // **用户 2026-10-01 说的「彩色边缘看不出来」因此从没在任何一张图上现形过。**
  //
  // 靠 `settleAfterCapture: false` 取「还在动」的那一帧。速度**故意取慢的**：
  // 每帧 16ms 走 5px = **312px/s**，比一格 90px 走 290ms —— 一次不紧不慢的正常拖动。
  //
  // 为什么不取快的（750px/s 那种）：旧代码的环亮度是 `× clamp(v / 700)`，**在快的那
  // 一端它本来就是满的** —— 拍快了这条屏单刚好盖住要看的那个变化。用户说的
  // 「看不出来」发生在 200~400px/s 这一段：旧代码在那里只有三成亮度，新的是一来就满。
  for (final variant in visualVariants) {
    visualTest('底栏 · 液态 · 正在动 · ${variant.label}', (tester) async {
      failOnOverflow(tester);
      final db = await freshDb();
      await renderScreen(
        tester,
        name: '41_nav_lens_moving_${variant.suffix}',
        home: const HomeShell(),
        overrides: <Override>[databaseProvider.overrideWithValue(db)],
        brightness: variant.brightness,
        language: variant.language,
        size: variant.size,
        extraPrefs: <String, Object>{...onboardingPrefs, 'liquidGlass': true},
        settleAfterCapture: false,
        beforeCapture: (t) async {
          final Rect nav = t.getRect(find.byKey(const Key('glass-nav-bar')));
          final TestGesture g = await t.startGesture(
              Offset(nav.left + nav.width * 0.2, nav.center.dy));
          addTearDown(g.up);
          for (int i = 0; i < 12; i++) {
            await t.pump(const Duration(milliseconds: 30)); // 过长按闸门
          }
          for (int i = 0; i < 12; i++) {
            await g.moveBy(const Offset(5, 0));
            await t.pump(const Duration(milliseconds: 16));
          }
        },
      );
    });
  }

  // 底栏 · 液态 · 圣诞档 · 拖动中（v0.14.30 建；v0.14.32 改为全宽雪檐在透镜之下）。
  //
  // 圣诞三簇挂件（全宽雪檐 + 两端帽簇）在液态档走 `LiquidTrack.underlay`：画在
  // 胶囊玻璃之上、透镜之下、不再随透镜挤压或色散。这一屏拍「手指正在走、透镜
  // 正压过雪檐」的那一帧，核雪檐仍铺满全宽、被透镜盖住而不是盖住滑块。
  // 时序同 41（`settleAfterCapture: false`，每步 8px）。
  for (final ({String suffix, String label, Brightness brightness}) v
      in const <({String suffix, String label, Brightness brightness})>[
    (suffix: 'dark', label: '深色', brightness: Brightness.dark),
    (suffix: 'light', label: '浅色', brightness: Brightness.light),
  ]) {
    visualTest('底栏 · 液态 · 圣诞 · 拖动中 · ${v.label}', (tester) async {
      failOnOverflow(tester);
      final db = await freshDb();
      final extraPrefs = <String, Object>{
        ...onboardingPrefs,
        'liquidGlass': true,
        'christmasTheme': true,
      };
      useLiquidGlassTier();
      await renderScreen(
        tester,
        name: '99_nav_lens_frost_dragging_${v.suffix}',
        home: const HomeShell(),
        overrides: <Override>[databaseProvider.overrideWithValue(db)],
        brightness: v.brightness,
        size: kVisualSize,
        extraPrefs: extraPrefs,
        settleAfterCapture: false,
        beforeCapture: (t) async {
          final Rect nav = t.getRect(find.byKey(const Key('glass-nav-bar')));
          final TestGesture g = await t.startGesture(
              Offset(nav.left + nav.width * 0.2, nav.center.dy));
          addTearDown(g.up);
          for (int i = 0; i < 12; i++) {
            await t.pump(const Duration(milliseconds: 30)); // 过长按闸门
          }
          for (int i = 0; i < 12; i++) {
            await g.moveBy(const Offset(8, 0));
            await t.pump(const Duration(milliseconds: 16));
          }
        },
      );
    });
  }

  // 分段器 · 液态 · **按住**那一刻。
  //
  // 「静止」那两态在 `37_profile_liquid_*` 里已经有了；**按住时那枚滴凸出容器**
  // 只在按住时发生，静止帧拍不到 —— 这一屏专门拍它。
  //
  // 时序不能省：这个 `GestureDetector` 同时挂着 tap 与横向拖动两个识别器，
  // `onTapDown` 要等 `kPressTimeout`（100ms）才触发，升程的闸门（`lensHoldDelay`
  // = 110ms）再晚一点。所以按住之后要推够这两段。
  for (final variant in visualVariants) {
    visualTest('分段器 · 液态 · 按住 · ${variant.label}', (tester) async {
      failOnOverflow(tester);
      // 这两个宿主是**独立控件**，不读 `appSettingsProvider` —— 档位标志
      // 不会因为 prefs 被点亮（前几屏能亮是因为它们读 provider）。
      // 所以这里必须显式拨一下。
      useLiquidGlassTier();
      final db = await freshDb();
      await renderScreen(
        tester,
        name: '42_segment_liquid_${variant.suffix}',
        home: const _SegmentHost(),
        overrides: <Override>[databaseProvider.overrideWithValue(db)],
        brightness: variant.brightness,
        language: variant.language,
        size: variant.size,
        // 液态档必须走 prefs —— 只拨模块标志会被 `_load()` 覆盖回去（v0.10.1 踩过）。
        extraPrefs: <String, Object>{...onboardingPrefs, 'liquidGlass': true},
        beforeCapture: (WidgetTester t) async {
          final Rect box = t.getRect(find.byType(GlassSegment));
          final TestGesture g = await t.startGesture(
              Offset(box.left + box.width * 0.18, box.center.dy));
          addTearDown(g.up);
          for (int i = 0; i < 20; i++) {
            await t.pump(const Duration(milliseconds: 30));
          }
        },
      );
    });
  }
  // 开关 · 液态 · **按住那一刻**（钮纵向拉长）。
  //
  // 「开」「关」两态在 `37_profile_liquid_*` 等屏里已经有了；**按住时钮被抽出来**
  // 只在按住时发生，静止帧拍不到 —— 这一屏专门拍它。
  for (final variant in visualVariants) {
    visualTest('开关 · 液态 · 按住 · ${variant.label}', (tester) async {
      failOnOverflow(tester);
      // 这两个宿主是**独立控件**，不读 `appSettingsProvider` —— 档位标志
      // 不会因为 prefs 被点亮（前几屏能亮是因为它们读 provider）。
      // 所以这里必须显式拨一下。
      useLiquidGlassTier();
      final db = await freshDb();
      await renderScreen(
        tester,
        name: '43_switch_liquid_${variant.suffix}',
        home: const _SwitchHost(),
        overrides: <Override>[databaseProvider.overrideWithValue(db)],
        brightness: variant.brightness,
        language: variant.language,
        size: variant.size,
        extraPrefs: <String, Object>{...onboardingPrefs, 'liquidGlass': true},
        beforeCapture: (WidgetTester t) async {
          // 按**最下面那一枚**（开着的那枚），上两枚作对照。
          final Rect box = t.getRect(find.byType(GlassSwitch).last);
          final TestGesture g = await t.startGesture(box.center);
          addTearDown(g.up);
          for (int i = 0; i < 20; i++) {
            await t.pump(const Duration(milliseconds: 30));
          }
        },
      );
    });
  }

  // 开关 · 液态 · **拖动中**（「头大尾轻」那一态）。
  //
  // 与上面「按住」那条是**故意的配对**：按住不动时形变恒为 0，钮只是一枚竖着的椭圆；
  // 形状只有在**动**的时候才变。少了这一屏，「拖动时到底有没有头大尾轻」结构性地
  // 拍不到 —— 而这一轮争的正是它。
  //
  // ⚠️ **拖动距离必须先走掉 `kTouchSlop`（18px）**：识别器赢下竞技场之前那 18px 是
  // 空走的，而这条轨道一共只有 56 宽、钮只能走 25px。本轮第一版每帧只走 3px、六帧
  // 才 18px，识别器压根没收下这次拖动，两张图逐字节相同。
  for (final variant in visualVariants) {
    visualTest('开关 · 液态 · 拖动中 · ${variant.label}', (tester) async {
      failOnOverflow(tester);
      useLiquidGlassTier();
      final db = await freshDb();
      await renderScreen(
        tester,
        name: '46_switch_drag_${variant.suffix}',
        home: const _SwitchHost(),
        overrides: <Override>[databaseProvider.overrideWithValue(db)],
        brightness: variant.brightness,
        language: variant.language,
        size: variant.size,
        extraPrefs: <String, Object>{...onboardingPrefs, 'liquidGlass': true},
        settleAfterCapture: false,
        beforeCapture: (WidgetTester t) async {
          final Rect box = t.getRect(find.byType(GlassSwitch).last);
          final TestGesture g =
              await t.startGesture(Offset(box.right - 8, box.center.dy));
          addTearDown(g.up);
          for (int i = 0; i < 20; i++) {
            await t.pump(const Duration(milliseconds: 30)); // 过长按闸门
          }
          await g.moveBy(const Offset(-18, 0)); // 走掉 kTouchSlop
          await t.pump(const Duration(milliseconds: 16));
          for (int i = 0; i < 6; i++) {
            await g.moveBy(const Offset(-3, 0)); // 187px/s，一次正常的拖动
            await t.pump(const Duration(milliseconds: 16));
          }
        },
      );
    });
  }

  // 待办 · **勾选态**（v0.10.10）。
  //
  // 待办原来用的是一枚开关，这一版换成了勾。屏单里已有的 `05_todos` 全是**没勾**的，
  // 所以「勾上之后长什么样」在图上结构性地看不见 —— 而它恰恰是这一版改的东西。
  // 点一下第一行那个勾，同一张图上就同时有「勾上」与「没勾」两态。
  //
  // 两档各出一张：一个 `GlassCheck` 只能读到一个档位（它读的是模块级标志），
  // 要同时拍到两档只能出两张。
  for (final bool liquid in <bool>[false, true]) {
    visualTest('待办 · 勾选态 · ${liquid ? '液态档' : '标准档'}', (tester) async {
      failOnOverflow(tester);
      useLiquidGlassTier();
      if (!liquid) useStandardGlassTier();
      final db = await freshDb();
      await renderScreen(
        tester,
        name: liquid ? '45_todo_check_liquid' : '44_todo_check',
        home: const ScheduleScreen(),
        overrides: <Override>[databaseProvider.overrideWithValue(db)],
        extraPrefs: liquid
            ? <String, Object>{...onboardingPrefs, 'liquidGlass': true}
            : onboardingPrefs,
        beforeCapture: (t) async {
          await t.tap(find.byType(GlassCheck).first);
          await settleVisual(t);
        },
      );
    });
  }

}

/// 一屏只放三段分段器，用来单独看清液态档按住时那枚滴。
class _SegmentHost extends StatelessWidget {
  const _SegmentHost();

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppTokens.space2xl),
            child: GlassSegment(
              count: 3,
              selectedIndex: 0,
              height: 40,
              onSelected: (int _) {},
              itemBuilder: (int i, bool sel) => Text(
                <String>['跟随系统', '浅色', '深色'][i],
                style: AppTokens.rowPrimary.copyWith(
                  fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      );
}


/// 三枚开关：开 / 关 / **按住那一枚会被拍下来**。
class _SwitchHost extends StatelessWidget {
  const _SwitchHost();

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              GlassSwitch(value: true, onChanged: _ignore),
              SizedBox(height: AppTokens.space2xl),
              GlassSwitch(value: false, onChanged: _ignore),
              SizedBox(height: AppTokens.space2xl),
              GlassSwitch(value: true, onChanged: _ignore),
            ],
          ),
        ),
      );

  static void _ignore(bool _) {}
}
