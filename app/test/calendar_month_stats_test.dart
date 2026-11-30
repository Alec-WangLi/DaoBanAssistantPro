// app/test/calendar_month_stats_test.dart
//
// 换月动画与光晕背景。
//
// 原来的「本月统计」与它那份按月缓存已经随 v0.14.7 下架（统计页接管），
// 相关用例一并删除。
//
// 由 app/test/calendar_screen_test.dart 按被测对象切分而来：断言与用例名一字未改，
// 夹具与 helper 在 support/calendar_test_support.dart。
import 'package:drift/drift.dart' as drift show driftRuntimeOptions;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/core/design_tokens.dart';
import 'package:shiftassistantpro/core/theme/animated_background.dart';
import 'support/fixed_clock.dart';
import 'support/calendar_test_support.dart';

void main() {
  useFixedNow();
  setUpAll(() async {
    await initializeDateFormatting('zh');
    drift.driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });


  // ── 换月动画 ──

  testWidgets('换月：进出两版同时在树上，落定后只剩一版', (tester) async {
    // 换月从前是瞬切。加了位移 + 淡入之后要盯两件事：动画真的起来了（两版同时在
    // 树上，而不是被同一个键判成「同一个孩子」直接换掉），以及落定之后不留残影
    // —— 留着的话按 `day-card-N` 找格子会找到两个。
    await pumpCalendar(tester, 'day_night_rest_rest');
    final cell = find.byKey(const ValueKey('day-card-1'));
    expect(cell, findsOneWidget);

    await tester.tap(nextMonth());
    await tester.pump(); // 起手一帧
    await tester.pump(AppTokens.durMed ~/ 2); // 动画正中间
    expect(cell, findsNWidgets(2),
        reason: '换月动画中途该有新旧两版；只找到一版说明位移/淡入没起来');

    await tester.pumpAndSettle();
    expect(cell, findsOneWidget, reason: '落定后旧的那版要收干净');

    await disposeCalendar(tester);
  });


  // ── 光晕背景 ──

  testWidgets('日历页挂着光晕背景，且它不是逐帧驱动的', (tester) async {
    // 这一条盯两件事。
    // ① 页面确实有那层流光（在此之前整页唯一的流光只出现在响铃界面，日历页是一块
    //    纯色 —— 满页磨砂没在磨东西）。
    // ② 它**不是逐帧驱动**的：`pumpAndSettle` 能停下来（下面这行断言为假）就说明
    //    帧队列空得下来。用 `AnimationController..repeat()` 的话这里永远有待处理帧
    //    —— 那意味着整页永久不空闲，压在背景上的每一层 `BackdropFilter` 每帧重算。
    //    日历是长时间停留的一页，所以驱动改成了低频定时器（见 `FlowingBackground`
    //    类头注：26 秒漂 46dp，逐帧更新每帧只动 0.03dp，纯粹是白烧）。
    await pumpCalendar(tester, 'day_night_rest_rest');
    expect(find.byType(FlowingBackground), findsOneWidget);
    expect(tester.binding.hasScheduledFrame, isFalse,
        reason: '背景在逐帧推帧 —— 整页不空闲，每层模糊每帧重算');

    await disposeCalendar(tester);
  });
}
