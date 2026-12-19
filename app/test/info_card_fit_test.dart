// app/test/info_card_fit_test.dart
//
// 日历页底栏那张信息卡，与整页的「一屏构图」。
//
// 收法见设计 §6.2，两条硬约束：
//   ① 那两行**装得下**（农历放到三行、班次行放到两行，卡片跟着长高）；
//   ② **卡片自己不许滚**，**网格也不许滚** —— 用户 2026-10-13 的原话：
//      「它的日期和今日信息卡片不要出现说内容太多、需要你自己滚的情况」。
//
// ── ② 的边界（2026-10-13 独立审查提出、实测后写准）──────────────────────
//
// 「一屏构图」保证的是**常见高度**：360×780 与 420×900 上**四档全部为 0**
// （实测 `maxScrollExtent` 见下面的用例）。**矮屏不在保证线内**：
// 320×640 与 360×640 上，网格从**最小档 0.9 就开始滚**（320×640：0.9 → 95、
// 1.0 → 110、1.1 → 125、1.2 → 139）—— 也就是说那**不是字号档位的问题，是高度不够**：
// 格子有可读下限（`_minCellH = 55`），六班组那种排满的日子信息卡本身就要
// ~340dp，640 高的屏装不下「顶栏 + 完整网格 + 完整卡片」。
//
// 那条兜底是**既有的、有意的**（`calendar_screen.dart` 的网格滚动容器上写着
// 「小屏 6 行放不下时滚动而非被裁切，避免底部行与信息卡重叠」），本轮不动它 ——
// 代价是矮屏用户要滚一下，收益是格子仍然是可读的大小。**这条边界写进了设计 §4.4。**
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shiftassistantpro/core/clock.dart';
import 'package:shiftassistantpro/core/design_tokens.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/features/calendar/calendar_screen.dart';
import 'package:shiftassistantpro/state/app_settings.dart';

import '../tool/visual/visual_harness.dart';
import 'support/fixed_clock.dart';

Future<void> _pump(WidgetTester tester,
    {Size size = const Size(320, 640),
    AppFontSize font = AppFontSize.extraLarge,
    String lang = 'zh'}) async {
  setUpVisualPrefs();
  final db = await makeVisualDatabase();
  addTearDown(db.close);
  await pumpScreen(
    tester,
    home: const CalendarScreen(),
    overrides: <Override>[databaseProvider.overrideWithValue(db)],
    size: size,
    fontSize: font,
    language: lang,
  );
}

/// 这一帧里所有**纵向**可滚动区域**还剩多少可滚的余量**。
///
/// `maxScrollExtent == 0` 才是「没有东西可滚」；只看 `pixels` 不行 —— 没人滚过
/// 它也是 0。
///
/// 只数纵向：信息卡里那条「其他班组」色块带（v0.14.7 起）是**横向**的，它超宽
/// 时本来就要滑（右缘有渐隐提示），不属于「内容太多、要你自己滚」。
double _scrollRoom(WidgetTester tester) {
  var total = 0.0;
  for (final e in find.byType(Scrollable).evaluate()) {
    final ScrollableState s = (e as StatefulElement).state as ScrollableState;
    if (s.position.axis != Axis.vertical) continue;
    // 亚像素的浮点尘埃不算「能滚」：自适应间距会把内容填到刚好等于卡内高，
    // 布局取整后 `maxScrollExtent` 可能是 2.8e-14 这种数。
    if (s.position.maxScrollExtent < 0.01) continue;
    total += s.position.maxScrollExtent;
  }
  return total;
}

/// 把「今天」钉到 [when]（用例结束时还原成夹具锚点 `kAnchor`）。
///
/// 「一屏装下」这条保证只管**5 行的月份**（见文件头）；外层锚点落在 6 行月时，
/// 让用例自己把要的那种月份点名要过来 —— 前提失败会明说「这个月不是 5 行」，
/// 而不是把多出来的那一行悄悄合法化。
void _pinNow(DateTime when) {
  appNow = () => when;
  addTearDown(() => appNow = () => kAnchor);
}

/// 这一帧网格**真实画了几行**：按格子顶边去重量，不按日历算式推。
int _weekRows(WidgetTester tester) {
  final int days = DateTime(appNow().year, appNow().month + 1, 0).day;
  final Set<int> rows = <int>{};
  for (int d = 1; d <= days; d++) {
    final Finder f = find.byKey(ValueKey('day-card-$d'));
    if (f.evaluate().isEmpty) continue;
    rows.add(tester.getRect(f).top.round());
  }
  return rows.length;
}

/// 网格自己（`calendar-grid` 里那支 `SingleChildScrollView`）还剩多少可滚余量。
double _gridRoom(WidgetTester tester) {
  final ScrollableState s = tester.state<ScrollableState>(find
      .descendant(
        of: find.byKey(const Key('calendar-grid')),
        matching: find.byType(Scrollable),
      )
      .first);
  return s.position.maxScrollExtent;
}

/// 信息卡自己还剩多少纵向可滚余量 —— 定高卡片的最后一道体检：
/// 内容顶出定高时它会在卡内静默滚动（最后一行被裁，不报错）。
double _cardRoom(WidgetTester tester) {
  double room = 0;
  for (final e
      in find.descendant(
        of: find.byKey(const Key('info-card-box')),
        matching: find.byType(Scrollable),
      ).evaluate()) {
    final ScrollableState s = (e as StatefulElement).state as ScrollableState;
    if (s.position.axis == Axis.vertical) room += s.position.maxScrollExtent;
  }
  return room;
}

void main() {
  useFixedNow();
  setUpAll(() async {
    await initializeDateFormatting('zh');
    await initializeDateFormatting('en');
    await ensureVisualFonts();
  });
  setUp(() => L10n.locale = 'zh');

  // ── 保证线：常见高度上，四档都要「装得下 + 谁都不用滚」 ──
  for (final size in const <Size>[Size(360, 780), Size(420, 900)]) {
    for (final font in AppFontSize.values) {
      testWidgets('一屏构图：${size.width.toInt()}dp · ${font.name}',
          (tester) async {
        // 2026-10：10 月 1 日是周四、31 天 → 5 行（`_weekRows` 会当场量一遍）。
        _pinNow(DateTime(2026, 10, 15));
        await _pump(tester, size: size, font: font);
        expect(_weekRows(tester), 5,
            reason: '这条保证线只管 5 行的月份；6 行月是已知代价，另有专门一条');
        expect(truncatedParagraphs(tester), isEmpty,
            reason: '整条农历与班次行都要装得下（放不下就折行/缩小，不许省略）');
        expect(_scrollRoom(tester), 0,
            reason: '§2 第 2、3 条：网格与信息卡都不许出现「内容太多、'
                '需要你自己滚」的情况');
        await teardownVisual(tester);
      });
    }
  }

  // ── 英文：同一块屏、最大档 —— 英文串更长，是最狠的那一格 ──
  testWidgets('一屏构图：360dp · 特大 · 英文', (tester) async {
    _pinNow(DateTime(2026, 10, 15));
    await _pump(tester, size: const Size(360, 780), lang: 'en');
    expect(_weekRows(tester), 5,
        reason: '同上：这里是英文串更长的 5 行月，6 行月另有专门一条');
    expect(truncatedParagraphs(tester), isEmpty);
    expect(_scrollRoom(tester), 0);
    await teardownVisual(tester);
  });


  // ── 普通日子：卡片的富余要均摊到段间距，下半截不许空一片 ──
  //
  // 卡高按当月**最满的一天**定死（点日期不抖），普通日子就会多出一截。从前那截
  // 由「本月统计」填着；那一行 v0.14.7 下架之后改成都摊到三段间距上（v0.14.8），
  // 内容的下沿要回到卡片底部附近。这里用视觉工装的字体量（测试字体下最满与普通
  // 日子几乎一样高，量不出差别 —— 2026-11-30 实测）。
  for (final font in const [AppFontSize.standard, AppFontSize.large]) {
  testWidgets('普通日子 · ${font.name}：卡片把当天富余均摊到段间距，下半截不空一片', (tester) async {
    _pinNow(DateTime(2026, 11, 30)); // 六行月，30 日不是最满的那天
    tester.view.padding = FakeViewPadding(
        top: 24 * kVisualDpr, bottom: 48 * kVisualDpr);
    addTearDown(tester.view.resetPadding);
    await _pump(tester, size: const Size(360, 780), font: font);

    final double cardH =
        tester.getSize(find.byKey(const Key('info-card-box'))).height;
    final double contentH =
        tester.getSize(find.byKey(const Key('info-card-content'))).height;
    final double inner = cardH - (AppTokens.spaceMd * 2 + 2);

    expect(inner - contentH, lessThanOrEqualTo(8),
        reason: '当天富余没有均摊出去（卡片内高 $inner、内容 $contentH）：'
            '下半截会空一大片，看着像少了内容。只允许几 dp 的保守余量 —— '
            '`dayContentHeights` 给待办徽章与「已调班」胶囊留的位可能没用上');
    await teardownVisual(tester);
  });
  }

  // ── 6 行月 + 特大字号：卡片让高度，网格必须完整；卡片只许一丝卡内滚动 ──
  //
  // 账：格子有可读下限 `_minCellH = 55`。特大字号下信息卡自然高度会顶过「顶栏 +
  // 六行网格 + 胶囊让位」能容下的量 —— v0.14.8 起卡片按预算截断（见
  // `calendar_screen.dart` 的 `cardBudget`）并收紧卡内节奏，把高度还给网格。
  // 卡片在最满的那一天仍可能差几 dp（卡内滚动兜底），但**不许差一整行**。
  testWidgets('六行月 + 特大字号：网格完整不滚，卡片最多一丝卡内滚动',
      (tester) async {
    // 2026-03：3 月 1 日是周日、31 天 → 6 行。
    _pinNow(DateTime(2026, 3, 15));
    // 系统栏按真机补上：状态栏 24dp、三键导航 48dp（视觉工装 dpr = 2）。
    // 不补的话 780 全是内容区，比真机多出 72dp，测不出「装不下」这件事。
    tester.view.padding = FakeViewPadding(
        top: 24 * kVisualDpr, bottom: 48 * kVisualDpr);
    addTearDown(tester.view.resetPadding);
    await _pump(tester, size: const Size(360, 780));
    expect(_weekRows(tester), 6, reason: '这条要的是 6 行的月份');

    expect(_gridRoom(tester), 0,
        reason: '卡片要被「网格优先」的预算压住，六行整月必须完整显示'
            '（从前这里会差 27dp、最后一行停在卡片下面）');
    expect(truncatedParagraphs(tester), isEmpty,
        reason: '让高度不等于让内容：农历与班次行仍然一个字都不许省略');

    // 一整月逐天点过去：卡片**任何一天都不许滚** —— 装不下那天「其他班组」
    // 整段收掉（看起来是少一段），而不是被卡底裁掉半行（看起来是画崩了）。
    final int days = DateTime(appNow().year, appNow().month + 1, 0).day;
    for (var d = 1; d <= days; d++) {
      await tester.tap(find.text('$d').first);
      await tester.pump();
      expect(_cardRoom(tester), 0,
          reason: '$d 日：卡片自己在滚 —— 那天该把「其他班组」整段收掉');
      expect(_gridRoom(tester), 0,
          reason: '$d 日：网格高度与选中哪天无关，必须始终完整');
    }
    await teardownVisual(tester);
  });

  // ── 矮屏：**只保证「字不被吃掉」**，不保证一屏构图（理由见文件头）──
  for (final lang in const <String>['zh', 'en']) {
    testWidgets('矮屏 320dp 特大只保证不省略 · $lang', (tester) async {
      await _pump(tester, lang: lang);
      expect(truncatedParagraphs(tester), isEmpty,
          reason: '矮屏上网格可以滚（既有兜底），但字一个都不许被吃掉');
      await teardownVisual(tester);
    });
  }
}
