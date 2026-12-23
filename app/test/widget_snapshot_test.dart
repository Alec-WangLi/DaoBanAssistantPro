// 桌面小组件快照 —— 纯函数 `buildWidgetSnapshot`。
//
// 为什么这一层值得单独测：整个小组件的正确性都压在它身上。原生侧只是个排版器
// （Kotlin 里一个中文字符串都没有），所以「今天/明天对不对」「跨午夜班次的时间串
// 对不对」「按月窗口够不够」这些判断一旦错了，真机上表现为「卡片显示别的班的
// 时间」，而且不报错。
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/domain/day_extra.dart';
import 'package:shiftassistantpro/domain/day_summary.dart';
import 'package:shiftassistantpro/domain/lunar_info.dart';
import 'package:shiftassistantpro/domain/monthly_pattern.dart';
import 'package:shiftassistantpro/domain/schedule_chain.dart';
import 'package:shiftassistantpro/domain/salary_config.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';
import 'package:shiftassistantpro/domain/shift_stats.dart';
import 'package:shiftassistantpro/features/widget/widget_service.dart';
import 'package:shiftassistantpro/features/widget/widget_snapshot.dart';

/// 与 `shift_alarm_decision_test.dart` 同款：班次名写死，用例断言**结构**不论文案。
ShiftSchedule _schedule({Map<int, int> overrides = const {}}) => ShiftSchedule(
      name: '测试',
      anchorDate: DateTime.utc(2026, 9, 18),
      classes: const [
        ShiftClass(
            id: 11,
            name: '白班',
            abbr: '白',
            startMinute: 8 * 60 + 30,
            endMinute: 20 * 60 + 30,
            color: 0xFF4C8DFF),
        ShiftClass(
            id: 12,
            name: '夜班',
            abbr: '夜',
            startMinute: 20 * 60 + 30,
            endMinute: 8 * 60 + 30,
            color: 0xFF7A5CFF),
        ShiftClass(id: 13, name: '休班', abbr: '休', isRest: true, color: 0xFF5A5F73),
      ],
      cycle: const [0, 1, 2],
      dayOverrides: overrides,
    );

/// 本文件绝大多数用例验的都是**单套方案**下的排版（今天/明天、跨午夜时间串、
/// 按月窗口…），与「按天衔接」无关 —— 所以包一层薄壳把它们做成「只有兜底的链」，
/// 一处写完，21 个调用点不必各自改。真正的跨时段用例在文件末尾，自己建链。
ScheduleChain _chain(ShiftSchedule? s) => ScheduleChain(fallback: s);

/// 取快照里某一天的那一行。
///
/// v2 起窗口是「按月对齐的绝对窗口」，含**过去**的天 —— `days[0]` 不再是今天，
/// 所以凡是指名某一天的用例都得按日期找行，不能再拿下标当日期用。
Map _rowOf(Map snapshot, DateTime date) => (snapshot['days']! as List)
    .cast<Map>()
    .firstWhere((r) => r['day'] == dayNumber(date));

// ── 主班次化（桌面小组件整改 · 批次 1）用的辅助构造 ──
const ShiftClass _extraMid = ShiftClass(
    id: 31,
    name: '中班',
    abbr: '中',
    startMinute: 12 * 60,
    endMinute: 20 * 60,
    color: 0xFF00AA00);
const ShiftClass _extraLate = ShiftClass(
    id: 32,
    name: '晚班',
    abbr: '晚',
    startMinute: 16 * 60,
    endMinute: 22 * 60,
    color: 0xFF00BB44);
const ShiftClass _extraOt = ShiftClass(
    id: 33,
    name: '加班',
    abbr: '加',
    startMinute: 18 * 60,
    endMinute: 21 * 60,
    color: 0xFFCC8800);

/// 附加排班用的单日恒定方案：`cycle: [0]` 让每天都落第一类。
ShiftSchedule _auxSchedule(List<ShiftClass> classes,
        {Map<int, int> overrides = const {}}) =>
    ShiftSchedule(
      name: '附加',
      anchorDate: DateTime.utc(2026, 1, 1),
      classes: classes,
      cycle: const [0],
      dayOverrides: overrides,
    );

ScheduleOverlay _overlay(int id, ShiftSchedule schedule,
        {DateTime? from, DateTime? to}) =>
    ScheduleOverlay(
      id: id,
      scheduleId: 100 + id,
      schedule: schedule,
      label: '附加$id',
      // 与班次色故意不同，用来验证旧 `color` 取的是主轨的 displayColor。
      color: 0xFF112233,
      startDate: from ?? DateTime.utc(2026, 1, 1),
      endDate: to ?? DateTime.utc(2026, 12, 31),
    );

ShiftSchedule _blankSchedule() => ShiftSchedule(
      name: '跟随法定节假日',
      anchorDate: DateTime.utc(2026, 1, 1),
      classes: const [],
      cycle: const [],
    );

ScheduleChain _multiChain({
  ShiftSchedule? primary,
  bool primaryBlank = false,
  List<ScheduleOverlay> overlays = const [],
  Map<int, ManualShift> manualShifts = const {},
}) =>
    ScheduleChain(
      fallback: primaryBlank ? _blankSchedule() : (primary ?? _schedule()),
      fallbackId: 1,
      overlays: overlays,
      manualShifts: manualShifts,
    );

Map<String, Object?> _snap(ScheduleChain? chain, DateTime now) =>
    buildWidgetSnapshot(
      chain: chain,
      now: now,
      themeMode: 'system',
      accent: 0xFF4F5BE8,
      todayTodoCount: 0,
    );

void main() {
  // `L10n.monthDay` 走 `DateFormat(..., 'zh'|'en')`，两种语言的 locale 数据都
  // 要先装好（英文那条用例会在 locale='en' 下生成快照）—— 与
  // `glass_pickers_layout_test.dart` / `shift_template_picker_test.dart` 同款。
  setUpAll(() async {
    await initializeDateFormatting('zh');
    await initializeDateFormatting('en');
  });

  setUp(() => L10n.locale = 'zh');

  test('窗口 = [−3月1日所在周的周一, +3月1日所在周的周一 + 41 天]，且恒包含今天', () {
    for (final now in [
      DateTime(2026, 9, 20, 10),
      DateTime(2026, 10, 1, 0, 5), // 跨月当天
      DateTime(2026, 12, 31, 23, 55), // 年末
      DateTime(2027, 2, 14, 12),
    ]) {
      final s = buildWidgetSnapshot(
        chain: null,
        now: now,
        themeMode: 'system',
        accent: 0xFF4F5BE8,
        todayTodoCount: 0,
      );
      final days = (s['days']! as List).cast<Map>();
      final first = days.first['day'] as int;
      final last = days.last['day'] as int;

      // v0.9.18 起窗口是**整周对齐的七个月（前后各 3 个）**（先是三个月，再往前
      // 是 [min(本月1日, 本周一), 下月末]）。终点不是「最后一个月的最后一天」：
      // 月历那张卡画**连续 42 天**，那个月自己的 42 格会越过「它最后一天所在的那个
      // 周日」（该月是 2 月时要排到 3/8，而那个周日是 3/1）—— 盖不住它那个月就翻
      // 不过去。见 `widgetWindow` 的注释。
      final prevFirst = DateTime(now.year, now.month - 3, 1);
      final nextFirst = DateTime(now.year, now.month + 3, 1);
      final from = DateTime(prevFirst.year, prevFirst.month,
          prevFirst.day - (prevFirst.weekday - 1));
      final nextGridStart = DateTime(nextFirst.year, nextFirst.month,
          nextFirst.day - (nextFirst.weekday - 1));
      final to = DateTime(nextGridStart.year, nextGridStart.month,
          nextGridStart.day + 41);
      expect(first, dayNumber(from),
          reason: '窗口起点应当是「本月 −3 个月」1 日所在周的周一（now=$now）');
      expect(last, dayNumber(to),
          reason: '窗口终点应当是「本月 +3 个月」1 日所在周的周一 + 41 天（now=$now）');

      // 恒包含今天，且 day 逐日递增
      final today = dayNumber(now);
      expect(days.any((d) => d['day'] == today), true,
          reason: '窗口必须包含今天（now=$now）');
      for (var i = 1; i < days.length; i++) {
        expect(days[i]['day'], (days[i - 1]['day'] as int) + 1);
      }
      expect(days.length, lessThanOrEqualTo(kWidgetSnapshotMaxDays));

      // 月份表必须一路滚到窗口终点的那个月 —— 年末那条（now = 2026-12-31）因此
      // 必须给出 2027-1，而不是停在 12 月。原生日历的月份标题是「查不到就隐藏
      // 整行」，rolling 一停整条标题就消失了，而不会有任何东西报错。
      final window = widgetWindow(now);
      final months = (s['months']! as List).cast<Map>();
      expect(months.first['y'], window.from.year, reason: '首个标题（now=$now）');
      expect(months.first['m'], window.from.month);
      expect(months.last['y'], window.to.year,
          reason: '末个标题的年份应当是 ${window.to.year}（now=$now）');
      expect(months.last['m'], window.to.month,
          reason: '末个标题的月份应当是 ${window.to.month}（now=$now）');

      // 农历完整描述要印在 4×3 今日卡上（`renderTodayCard` 的 wg_tc_lunar），
      // 空串会让那一行变成一条空白。
      expect(((s['todayCard']! as Map)['lunarFull'] as String), isNotEmpty,
          reason: '今日卡的完整农历不能是空串（now=$now）');
    }
  });

  test('窗口含过去的天：9/20 的窗口起点是 9/1（本月 1 日比本周一 9/14 更早）', () {
    final s = buildWidgetSnapshot(
      chain: null,
      now: DateTime(2026, 9, 20, 10),
      themeMode: 'system',
      accent: 0xFF4F5BE8,
      todayTodoCount: 0,
    );
    final days = (s['days']! as List).cast<Map>();
    final todayIndex =
        days.indexWhere((d) => d['day'] == dayNumber(DateTime(2026, 9, 20)));
    expect(todayIndex, greaterThan(0), reason: '今天不在第一项 —— 窗口里应当有更早的天');
  });

  test('days 每条都带农历；weekdays 七条、months 覆盖窗口的月', () {
    final s = buildWidgetSnapshot(
      chain: null,
      now: DateTime(2026, 10, 1, 10),
      themeMode: 'system',
      accent: 0xFF4F5BE8,
      todayTodoCount: 0,
    );
    final days = (s['days']! as List).cast<Map>();
    for (final d in days) {
      expect(d['lunarShort'], isA<String>());
      expect((d['lunarShort'] as String), isNotEmpty);
      expect(d['lunarIsHoliday'], isA<bool>());
      expect(d.containsKey('abbrInk'), false, reason: 'abbrInk 已删 —— 胶囊文字改走 wg_ink_*');
    }
    expect((s['weekdays']! as List).length, 7);
    // 2026-10-15 起这里是**单字**（`L10n.weekdays`，与 App 日历页同一份文案），
    // 不再是「周一」那套 —— 那套仍给 `days[].weekday` 用（周条与今日卡）。
    expect((s['weekdays']! as List).first, L10n.weekdays.first);

    // 2026-10-01 → 窗口从 6/29（−3 月的 1 日 7/1 是周三 → 所在周的周一）起、到
    // 2027-02-07（+3 月的 1 日 2027/1/1 是周五 → 周一 12/28 + 41 天）止，覆盖
    // **九**个月（整周对齐会蹭到两端各一个多月）。
    final months = (s['months']! as List).cast<Map>();
    expect(months.map((m) => '${m['y']}-${m['m']}').toList(), [
      '2026-6', '2026-7', '2026-8', '2026-9', '2026-10',
      '2026-11', '2026-12', '2027-1', '2027-2',
    ]);
    expect(months.first['title'], L10n.yearMonth(DateTime(2026, 6)));
  });

  test('月历格子的农历走 cellLabel：超长节日名截到 3 个字，与 App 日历一致', () {
    // 2026-09-19 是「全民国防教育日」（7 个字）。桌面月历格子与 App 的日历格子是
    // 同一种窄格子（约 40dp / 11sp），原生那边 `wg_mc_lunar` 是 maxLines=1 +
    // ellipsize=end —— 喂完整名字会被原生截成「全民…」，而 App 里同一天写着
    // 「全民国…」：同一天两个界面显示得不一样，而且这一版修的正是「农历显示不全」。
    final s = buildWidgetSnapshot(
      chain: null,
      now: DateTime(2026, 9, 19, 10),
      themeMode: 'system',
      accent: 0xFF4F5BE8,
      todayTodoCount: 0,
    );
    final days = (s['days']! as List).cast<Map>();
    Map dayOf(int day) =>
        days.firstWhere((e) => e['day'] == dayNumber(DateTime(2026, 9, day)));

    expect(dayOf(19)['lunarShort'], '全民国…',
        reason: '长节日名必须在 Dart 侧就截好 —— 原生只会再截一次，截出来还不一样');
    // 同一条窗口里 3 个字及以内的名字一个字都不动（截断只该发生在超长的那些天）。
    expect(dayOf(25)['lunarShort'], lunarOf(DateTime(2026, 9, 25)).shortLabel);
    expect(dayOf(25)['lunarShort'], '中秋节');
  });

  test('协议版本是 2', () {
    final s = buildWidgetSnapshot(
      chain: null,
      now: DateTime(2026, 9, 20, 10),
      themeMode: 'system',
      accent: 0xFF4F5BE8,
      todayTodoCount: 0,
    );
    expect(s['v'], 2);
  });

  test('空白表（schedule=null）仍按窗口天数产出空行，并带上空表提示', () {
    final now = DateTime(2026, 9, 18, 10);
    final s = buildWidgetSnapshot(
      chain: null,
      now: now,
      themeMode: 'light',
      accent: 0xFF4F5BE8,
      todayTodoCount: 0,
    );
    expect(s['hasSchedule'], false);
    expect(s['emptyHint'], L10n.widgetEmptyHint);
    final window = widgetWindow(now);
    final days = s['days']! as List;
    expect(days.length, dayNumber(window.to) - dayNumber(window.from) + 1);
    for (final d in days) {
      final m = d as Map;
      expect(m['hasShift'], false);
      expect(m['timeRange'], isNull);
      expect(m['color'], 0);
    }
  });

  // ── 窗口是「翻月」的地基 ──
  //
  // 能翻多远完全由窗口决定：某个月的 42 格只要有一格落在窗口外，那个月就翻不过去
  // （原生按同一条判据把箭头变灰、接收端直接吞掉点击）。所以这条性质不是「锦上添花
  // 的断言」—— 它是 v0.9.17 那个功能的**前提**，写成用例才不会在以后被悄悄改小。
  test('窗口覆盖「−3 ~ +3 个月」七个月的完整 42 格', () {
    // 取几个刁钻的日子：年初、年末、1 日在周日、1 日在周一、5 行月与 6 行月都有。
    final samples = [
      DateTime(2026, 1, 15),
      DateTime(2026, 12, 31),
      DateTime(2026, 3, 1),
      DateTime(2026, 8, 31),
      DateTime(2026, 11, 1),
      DateTime(2027, 2, 28),
    ];
    for (final now in samples) {
      final w = widgetWindow(now);
      final from = dayNumber(w.from);
      final to = dayNumber(w.to);
      for (final delta in const [-3, -2, -1, 0, 1, 2, 3]) {
        // 那个月的 42 格：从「1 日所在周的周一」起连续 42 天（与原生同一条算法）。
        final first = DateTime(now.year, now.month + delta, 1);
        final start = DateTime(
            first.year, first.month, first.day - (first.weekday - 1));
        for (var i = 0; i < 42; i++) {
          final d = DateTime(start.year, start.month, start.day + i);
          final n = dayNumber(d);
          expect(n >= from && n <= to, true,
              reason: '$now 的窗口没盖住 ${first.year}-${first.month} 的第 $i 格'
                  '（$d）—— 那个月就翻不过去了');
        }
      }
    }
  });

  test('窗口长度不超过 kWidgetSnapshotMaxDays', () {
    for (final now in [
      DateTime(2026, 1, 15),
      DateTime(2026, 7, 31),
      DateTime(2026, 12, 31),
    ]) {
      final w = widgetWindow(now);
      final n = dayNumber(w.to) - dayNumber(w.from) + 1;
      expect(n, lessThanOrEqualTo(kWidgetSnapshotMaxDays),
          reason: '窗口 $n 天，超过上限 $kWidgetSnapshotMaxDays —— '
              '改了窗口算法就要同步改上限（生成快照那边有同样的断言）');
      // 下界按「七个最短的月」算：单个月最少 28 天，七个 28 天是 196 —— 实际不可能
      // 连着七个 2 月，但下界只要挡住「被人改回三个月」（那最坏才 105）就够，所以取
      // 一个离两档都远的数：190。
      expect(n, greaterThanOrEqualTo(190), reason: '窗口只有 $n 天，装不下七个月');
    }
  });

  // 空白表（跟随法定节假日）**既不是「没有排班」，也不是「天天上班」**：
  //   · `hasSchedule` 为真 —— 桌面不再写「还没有排班，点一下去设置」（用户明明
  //     有一套在用的班表，卡片该照常画日历）；
  //   · 逐日的 `hasShift` 为假 —— 那套班表没有班次定义，格子里只画日期、农历与
  //     法定节假日标红，**不替用户断言今天上不上班**（2026-09-30 用户真机反馈）。
  // 这两条是同一次反馈的两半，缺一条都会退回到某个已经被报过的毛病上。
  test('空白表方案：hasSchedule 为真（不当空态），但逐日不画班次', () {
    final blank = ShiftSchedule(
      name: '跟随法定节假日',
      anchorDate: DateTime.utc(2026, 9, 18),
      classes: const [],
      cycle: const [],
    );
    final s = buildWidgetSnapshot(
      chain: _chain(blank),
      now: DateTime(2026, 9, 18, 10),
      themeMode: 'system',
      accent: 0xFF4F5BE8,
      todayTodoCount: 0,
    );
    expect(s['hasSchedule'], true, reason: '有在用的班表，不该是空态');

    // 一个普通工作日 + 一个法定节假日（2026 国庆 10/1）：两天的画法都该是「没有班次」。
    for (final day in [DateTime(2026, 9, 18), DateTime(2026, 10, 1)]) {
      final row = _rowOf(s, day);
      expect(row['hasShift'], false, reason: '$day 不该有班次');
      expect(row['shiftAbbr'], '');
      expect(row['color'], 0);
      expect(row['timeRange'], isNull);
    }
    // 农历照旧（格子第三行是它，与有没有班次无关）。
    expect(_rowOf(s, DateTime(2026, 10, 1))['lunarIsHoliday'], true);
  });

  test('跨午夜班次的时间串由 L10n.timeRange 产出，不拼前缀', () {
    final s = buildWidgetSnapshot(
      // 9/19 在 3 天周期里是第 1 天 → 夜班（20:30 → 次日 08:30）
      chain: _chain(_schedule()),
      now: DateTime(2026, 9, 19, 10),
      themeMode: 'system',
      accent: 0xFF4F5BE8,
      todayTodoCount: 0,
    );
    final d0 = _rowOf(s, DateTime(2026, 9, 19));
    expect(d0['shiftName'], '夜班');
    expect(d0['timeRange'], L10n.timeRange('20:30', '08:30', true));
  });

  test('英文界面下跨午夜不露出中文', () {
    L10n.locale = 'en';
    final s = buildWidgetSnapshot(
      chain: _chain(_schedule()),
      now: DateTime(2026, 9, 19, 10),
      themeMode: 'system',
      accent: 0xFF4F5BE8,
      todayTodoCount: 0,
    );
    final d0 = _rowOf(s, DateTime(2026, 9, 19));
    expect((d0['timeRange']! as String).contains('次日'), false);
    expect(d0['timeRange'], '20:30 – 08:30 (next day)');
  });

  test('24 小时班（08:00 → 24:00）的结束落在次日零点，不误加一天', () {
    final s = buildWidgetSnapshot(
      chain: _chain(ShiftSchedule(
        name: '测试',
        anchorDate: DateTime.utc(2026, 9, 18),
        classes: const [
          ShiftClass(
              id: 21,
              name: '全天班',
              abbr: '全',
              startMinute: 8 * 60,
              endMinute: 24 * 60,
              color: 0xFF4C8DFF),
        ],
        cycle: const [0],
      )),
      now: DateTime(2026, 9, 18, 10),
      themeMode: 'system',
      accent: 0xFF4F5BE8,
      todayTodoCount: 0,
    );
    final d0 = _rowOf(s, DateTime(2026, 9, 18));
    // `endMinute == 1440` 走的是 `widget_snapshot.dart` 里那条专门注释过的分支：
    // 「endMinute ≥ 1440 —— 本身就落在次日，加了反而过头」，所以不再 +1 天。
    // 格式上 1440 印成 24:00，且 `endsNextDay`（e ≥ 1440）为真 → 带「次日」。
    expect(d0['shiftName'], '全天班');
    expect(d0['timeRange'], L10n.timeRange('08:00', '24:00', true));

    // 结束「边界」＝次日零点。**窗口最后一天**那个 24 小时班结束在它的次日 00:00；
    // 若误按跨午夜那条 +1 天，会再往后跑一天，`b.last` 会露馅。
    //
    // 这里**不要去写死某个月份的最后一天**：窗口是 v0.9.17 起变宽的三个月，写死
    // 10/31 就变成「窗口中间某天」的断言了（那正是它上一版会红的原因）。按窗口现算。
    final b = (s['boundaries']! as List).cast<int>();
    expect(b.contains(DateTime(2026, 9, 19).millisecondsSinceEpoch), true);
    final lastDay = widgetWindow(DateTime(2026, 9, 18, 10)).to;
    expect(b.last,
        DateTime(lastDay.year, lastDay.month, lastDay.day + 1)
            .millisecondsSinceEpoch,
        reason: '窗口最后一天的 24 小时班结束在次日 00:00；误加一天会再往后一天');
  });

  test('按天改班反映到快照里（快照走 shiftOn，不是 teamShift）', () {
    // 「引擎留在 Dart」的核心理由：快照必须走 `shiftOn`（查按天覆盖），
    // 而不是 `teamShift`（纯轮转）——否则日历上按天改的班在桌面上看不到。
    // 这条把它钉住。
    final withOverride = ShiftSchedule(
      name: '测试',
      anchorDate: DateTime.utc(2026, 9, 18),
      classes: const [
        ShiftClass(
            id: 11,
            name: '白班',
            abbr: '白',
            startMinute: 8 * 60 + 30,
            endMinute: 20 * 60 + 30,
            color: 0xFF4C8DFF),
        ShiftClass(
            id: 12,
            name: '夜班',
            abbr: '夜',
            startMinute: 20 * 60 + 30,
            endMinute: 8 * 60 + 30,
            color: 0xFF7A5CFF),
        ShiftClass(id: 13, name: '休班', abbr: '休', isRest: true, color: 0xFF5A5F73),
      ],
      cycle: const [0, 1, 2],
      // 9/19 本按轮转是夜班，被按天改成休班（覆盖存的是 classes **下标**，2 = 休班）。
      dayOverrides: {dayNumber(DateTime(2026, 9, 19)): 2},
    );
    final s = buildWidgetSnapshot(
      chain: _chain(withOverride),
      now: DateTime(2026, 9, 18, 10),
      themeMode: 'system',
      accent: 0xFF4F5BE8,
      todayTodoCount: 0,
    );
    // 9/19：纯轮转视角是夜班，覆盖把它改成了休班。
    final overridden = _rowOf(s, DateTime(2026, 9, 19));
    expect(overridden['shiftName'], '休班');
    expect(overridden['isRest'], true);
    // 未覆盖的 9/18 不受影响（仍是白班）。
    expect(_rowOf(s, DateTime(2026, 9, 18))['shiftName'], '白班');

    // 反证：不带覆盖的同一方案里 9/19 是夜班 —— 差异确实来自覆盖。
    final plain = buildWidgetSnapshot(
      chain: _chain(_schedule()),
      now: DateTime(2026, 9, 18, 10),
      themeMode: 'system',
      accent: 0xFF4F5BE8,
      todayTodoCount: 0,
    );
    expect(_rowOf(plain, DateTime(2026, 9, 19))['shiftName'], '夜班');
  });

  test('休班行没有时间串', () {
    final restDay = DateTime(2026, 9, 20); // 周期第 2 天 → 休班
    final s = buildWidgetSnapshot(
      chain: _chain(_schedule()),
      now: restDay,
      themeMode: 'system',
      accent: 0xFF4F5BE8,
      todayTodoCount: 0,
    );
    final d0 = _rowOf(s, restDay);
    expect(d0['isRest'], true);
    expect(d0['timeRange'], isNull);
  });

  test('boundaries 升序、无重复、都是未来时刻', () {
    final now = DateTime(2026, 9, 18, 10);
    final s = buildWidgetSnapshot(
      chain: _chain(_schedule()),
      now: now,
      themeMode: 'system',
      accent: 0xFF4F5BE8,
      todayTodoCount: 0,
    );
    final b = (s['boundaries']! as List).cast<int>();
    expect(b, isNotEmpty);
    for (var i = 1; i < b.length; i++) {
      expect(b[i] > b[i - 1], true, reason: '必须严格递增（已去重）');
    }
    for (final t in b) {
      expect(t > now.millisecondsSinceEpoch, true);
    }
    // 窗口里每一天都贡献了**次日**的本地零点；过去那几天的零点已经来过、不进
    // boundaries，所以留下的这些全在未来（至少还有旧版 14 天窗口那么多条）。
    // 原稿这里的注释写反了，Task 1 实做时发现。
    expect(b.where((t) => t > now.millisecondsSinceEpoch).length >= 14, true);
  });

  test('主题模式原样透传，不在这里解析成 light/dark', () {
    for (final mode in ['system', 'light', 'dark']) {
      final s = buildWidgetSnapshot(
        chain: _chain(_schedule()),
        now: DateTime(2026, 9, 18, 10),
        themeMode: mode,
        accent: 0xFF4F5BE8,
        todayTodoCount: 0,
      );
      expect(s['themeMode'], mode);
    }
  });

  test('快照可以 JSON 往返（原生按 org.json 解析，类型错了会静默变默认值）', () {
    final s = buildWidgetSnapshot(
      chain: _chain(_schedule()),
      now: DateTime(2026, 9, 18, 10),
      themeMode: 'system',
      accent: 0xFF4F5BE8,
      todayTodoCount: 0,
    );
    final back = jsonDecode(jsonEncode(s)) as Map<String, dynamic>;
    expect(back['v'], kWidgetSnapshotVersion);
    expect(back['days'], hasLength((s['days']! as List).length));
    expect(back['boundaries'], isA<List>());
    final d0 = (back['days'] as List).first as Map<String, dynamic>;
    expect(d0['day'], isA<int>());
    expect(d0['hasShift'], isA<bool>());
    expect(d0['color'], isA<int>());
  });

  test('epochDay ↔ DateTime 换算：与 dayNumber 互为逆运算', () {
    for (final d in [
      DateTime(2026, 9, 18),
      DateTime(2026, 1, 1),
      DateTime(2026, 12, 31),
      DateTime(2027, 2, 28),
    ]) {
      expect(dayNumber(WidgetService.dateFromEpochDay(dayNumber(d))), dayNumber(d));
    }
  });

  test('labels 按偏移提供相对文案 —— 不变量 B 的契约', () {
    final s = buildWidgetSnapshot(
      chain: _chain(_schedule()),
      now: DateTime(2026, 9, 18, 10),
      themeMode: 'system',
      accent: 0xFF4F5BE8,
      todayTodoCount: 0,
    );
    final labels = s['labels']! as Map;
    expect(labels['today'], L10n.widgetToday);
    expect(labels['tomorrow'], L10n.widgetTomorrow);
    expect(labels['dayAfter'], L10n.widgetDayAfter);
    // 关键：这三个词**不在** days[] 里 —— 若有人把它们烘进 days[i]，
    // 跨天之后 days[i] 会自称「明天」。这条断言把「相对文案只在顶层」钉住。
    for (final word in [
      L10n.widgetToday,
      L10n.widgetTomorrow,
      L10n.widgetDayAfter,
    ]) {
      for (final d in s['days']! as List) {
        expect((d as Map).values, isNot(contains(word)));
      }
    }
  });

  test('todayCard 带出农历、其他班组、待办数，且不含我们班组', () {
    final s = buildWidgetSnapshot(
      chain: _chain(_schedule()),
      now: DateTime(2026, 9, 18, 10),
      themeMode: 'system',
      accent: 0xFF4F5BE8,
      todayTodoCount: 3,
    );
    final tc = s['todayCard']! as Map;
    expect(tc['day'], dayNumber(DateTime(2026, 9, 18)));
    expect(tc['todoCount'], 3);
    expect(tc['todoBadge'], L10n.todoCount(3)); // todayTodoCount: 3 时
    expect(tc['lunarShort'], isA<String>());
    expect(tc['lunarShort'], isNotEmpty);
    expect(tc['lunarIsHoliday'], isA<bool>());
    expect(tc['adjusted'], false);

    // 其他班组：`_schedule()` 没设 teamCount/teamOffsets，走默认的 4 个班组、
    // ourTeamIndex=0，所以「其他班组」应当是 3 个，且名字里不含我们那个。
    final crews = (tc['crews']! as List).cast<Map>();
    expect(crews.length, 3);
    for (final c in crews) {
      expect(c['name'], isA<String>());
      expect(c['name'], isNotEmpty);
      expect(c['abbr'], isA<String>());
      expect(c['color'], isA<int>());
      expect(c['name'], isNot(crews.isEmpty ? '' : '一班'));
    }
  });

  test('班组数为 1 时 crews 是空数组（今日卡片会整块隐藏）', () {
    final solo = ShiftSchedule(
      name: '单人',
      anchorDate: DateTime.utc(2026, 9, 18),
      classes: const [
        ShiftClass(id: 11, name: '白班', abbr: '白', startMinute: 480, endMinute: 1200),
      ],
      cycle: const [0],
      teamCount: 1,
      teamNames: const ['我自己'],
      ourTeamIndex: 0,
      teamOffsets: const [0],
    );
    final s = buildWidgetSnapshot(
      chain: _chain(solo),
      now: DateTime(2026, 9, 18, 10),
      themeMode: 'system',
      accent: 0xFF4F5BE8,
      todayTodoCount: 0,
    );
    expect((s['todayCard']! as Map)['crews'], isEmpty);
  });

  test('今天被按天改班覆盖时 adjusted 为 true', () {
    final s = buildWidgetSnapshot(
      // 9/18 在 3 天周期里是第 0 天 → 白班；覆盖成 classes[2]（休班）
      chain: _chain(_schedule(overrides: {dayNumber(DateTime(2026, 9, 18)): 2})),
      now: DateTime(2026, 9, 18, 10),
      themeMode: 'system',
      accent: 0xFF4F5BE8,
      todayTodoCount: 0,
    );
    expect((s['todayCard']! as Map)['adjusted'], true);
  });

  test('没有待办时 todoBadge 为 null（原生据此隐藏徽章）', () {
    final s = buildWidgetSnapshot(
      chain: _chain(_schedule()),
      now: DateTime(2026, 9, 18, 10),
      themeMode: 'system',
      accent: 0xFF4F5BE8,
      todayTodoCount: 0,
    );
    expect((s['todayCard']! as Map)['todoBadge'], isNull);
  });

  test('窗口跨时段边界：边界前是 A 的班、边界后是 B 的班，今日卡取今天那套', () {
    // 两套方案各有自己的班次名与班组名，于是「哪一段归谁」在快照上一眼可辨。
    ShiftSchedule named(String name) => ShiftSchedule(
          name: name,
          anchorDate: DateTime.utc(2026, 9, 18),
          classes: [
            ShiftClass(
                id: 1,
                name: '$name-白',
                abbr: '白',
                startMinute: 8 * 60 + 30,
                endMinute: 20 * 60 + 30,
                color: 0xFF4C8DFF),
            ShiftClass(id: 2, name: '$name-休', abbr: '休', isRest: true),
          ],
          cycle: const [0, 1],
          teamNames: List.generate(4, (i) => '$name${i + 1}'),
        );

    // now 落在 9 月 → 窗口覆盖「9/1（或本周一）～ 10/31」，边界取 9/14|9/15。
    final s = buildWidgetSnapshot(
      chain: ScheduleChain(spans: [
        ScheduleSpan(
            id: 1,
            schedule: named('A'),
            from: DateTime.utc(2026, 1, 1),
            to: DateTime.utc(2026, 9, 14)),
        ScheduleSpan(id: 2, schedule: named('B'), from: DateTime.utc(2026, 9, 15)),
      ]),
      now: DateTime(2026, 9, 10, 9),
      themeMode: 'system',
      accent: 0xFF4F5BE8,
      todayTodoCount: 0,
    );

    // 闭区间：9/14 仍归 A、9/15 起归 B。窗口是「按月对齐的绝对窗口」，
    // 这两天都在里面。
    expect(_rowOf(s, DateTime(2026, 9, 14))['shiftName'], startsWith('A-'));
    expect(_rowOf(s, DateTime(2026, 9, 15))['shiftName'], startsWith('B-'));
    expect(s['hasSchedule'], true);

    // 今日卡（今天 9/10 归 A）的「其他班组」取自**那天的方案** —— A 的组名。
    final crews = ((s['todayCard']! as Map)['crews']! as List).cast<Map>();
    expect(crews, isNotEmpty);
    expect(crews.first['name'], startsWith('A'));
  });

  // RF-2：按月方案**跨月**那两天各归各的。
  //
  // 这条是「快照不需要为按月模式做任何改动」的证据 —— 它逐天问 `shiftOn`，
  // 与日历 / 闹钟走同一条路。绿着进仓库，是为了以后谁动了这条路它立刻红。
  test('按月方案：窗口跨月，12/31 与次年 1/1 各归各的', () {
    final monthly = ShiftSchedule(
      name: '按月',
      anchorDate: DateTime.utc(2026, 1, 1),
      classes: const [
        ShiftClass(id: 21, name: '中班', abbr: '中', color: 0xFF00AA00),
        ShiftClass(id: 22, name: '白班', abbr: '白', color: 0xFF0055FF),
        ShiftClass(id: 23, name: '夜班', abbr: '夜', color: 0xFFFF8800),
      ],
      cycle: const [],
      monthly: true,
      monthlySegments: const [
        MonthlySegment(startDay: 1, classIndex: 0),
        MonthlySegment(startDay: 11, classIndex: 1),
        MonthlySegment(startDay: 21, classIndex: 2),
      ],
    );
    final s = buildWidgetSnapshot(
      chain: _chain(monthly),
      now: DateTime(2026, 12, 20, 9),
      themeMode: 'system',
      accent: 0xFF4F5BE8,
      todayTodoCount: 0,
    );

    expect(s['hasSchedule'], true, reason: '按月方案不是空白表');
    expect(_rowOf(s, DateTime(2026, 12, 31))['shiftAbbr'], '夜');
    // **跨过月界就归零** —— 这正是固定周期做不到的那件事
    expect(_rowOf(s, DateTime(2027, 1, 1))['shiftAbbr'], '中');
    expect(_rowOf(s, DateTime(2027, 1, 10))['shiftAbbr'], '中');
    expect(_rowOf(s, DateTime(2027, 1, 11))['shiftAbbr'], '白');
    expect(_rowOf(s, DateTime(2027, 1, 21))['shiftAbbr'], '夜');
  });

  test('周标题是**单字**（与 App 日历页同源），而 days[].weekday 仍是「周一」', () {
    // 用户 2026-10-15：月视图「跟 App 里的界面差别挺大」，第一条就是周标题 ——
    // App 的日历页是「一 二 三 四 五 六 日」，桌面写的是「周一 周二 …」，
    // 宽度差一倍，桌面那一行因此比 App 抢眼得多。
    //
    // ⚠️ 只有**月历卡**的标题行读 `weekdays`；周条那一列与今日卡读的是
    // `days[].weekday`（`WidgetRenderer.kt:425 / 888`），两条路互不相干 ——
    // 所以这条用例两头都要断言，免得哪天有人「顺手统一」把周条也改掉。
    final s = buildWidgetSnapshot(
      chain: _chain(_schedule()),
      now: DateTime(2026, 10, 15, 9),
      themeMode: 'system',
      accent: 0xFF4F5BE8,
      todayTodoCount: 0,
    );

    expect(s['weekdays'], ['一', '二', '三', '四', '五', '六', '日']);
    expect(_rowOf(s, DateTime(2026, 10, 15))['weekday'], '周四',
        reason: '周条那一列要的是「周几」这个词，不是单字');
    expect(s['otherCrews'], '其他班组',
        reason: '今日卡的「其他班组」标签 —— Kotlin 里不许有中文，只能由快照下发');
  });

  test('days[] 带 shiftNote；months[] 每条带 tally（同月只有一条）', () {
    final s = buildWidgetSnapshot(
      chain: _chain(_schedule()),
      now: DateTime(2026, 10, 15, 9),
      themeMode: 'system',
      accent: 0xFF4F5BE8,
      todayTodoCount: 0,
    );

    // 班次备注按日烘 —— 跨天刷新时原生只重渲染旧快照，挂 todayCard 的话
    // 每天过零点它就消失了。
    expect(_rowOf(s, DateTime(2026, 10, 15))['shiftNote'], isNotNull);
    expect(_rowOf(s, DateTime(2026, 10, 15))['shiftNote'], isA<String>());

    // 本月统计按月给一份。**同一个月的两天必须查到同一个串** —— 原生是拿当天的
    // `day` 反算年月再查 months[]，这条把「一个月只有一条」钉住。
    final months = (s['months']! as List).cast<Map>();
    final oct = months.where((m) => m['y'] == 2026 && m['m'] == 10).toList();
    expect(oct, hasLength(1));
    expect(oct.first['tally'], startsWith('${L10n.widgetMonthTally} '));
    // 窗口里的每一条都得有 tally 这个键（值可以是 null，但不能没有）
    for (final m in months) {
      expect(m.containsKey('tally'), true);
    }
  });

  test('降级：没有链时 shiftNote 与 tally 都是 null（卡上不画那两行）', () {
    final s = buildWidgetSnapshot(
      chain: null,
      now: DateTime(2026, 10, 15, 9),
      themeMode: 'system',
      accent: 0xFF4F5BE8,
      todayTodoCount: 0,
    );
    expect(_rowOf(s, DateTime(2026, 10, 15))['shiftNote'], isNull);
    for (final m in (s['months']! as List).cast<Map>()) {
      expect(m['tally'], isNull, reason: '没有排班就不该有本月统计');
    }
  });

  // ── v0.15.13：用户当天的备注（调班备注 / 请假加班备注）按日烘焙进 days[].note ──
  //
  // 与日历底栏信息卡的 `buildLaneDayView(...).noteLines` 同一口径：快照直接复用
  // 那个纯函数，不在这里另写一份格式。字段挂在每条 day 上（与 shiftNote 同理）：
  // 挂 todayCard 的话跨天刷新时原生只重渲染旧快照、不跑 Dart，每天过零点它就消失。
  group('days[].note：用户当天的备注', () {
    final day = DateTime(2026, 10, 15);

    ScheduleChain chainWithId(int id) =>
        ScheduleChain(fallback: _schedule(), fallbackId: id);

    Map<String, Object?> snap({
      ScheduleChain? chain,
      DayNotesByDay dayNotes = const <int, Map<int, String>>{},
      DayExtrasByDay dayExtras = const <int, Map<int, DayExtra>>{},
    }) =>
        buildWidgetSnapshot(
          chain: chain ?? chainWithId(7),
          now: day,
          themeMode: 'system',
          accent: 0xFF4F5BE8,
          todayTodoCount: 0,
          dayNotes: dayNotes,
          dayExtras: dayExtras,
        );

    test('调班备注：显示为信息卡同款的「备注：…」', () {
      final s = snap(dayNotes: {
        dayNumber(day): {7: '跟张三换班'},
      });
      expect(_rowOf(s, day)['note'], L10n.shiftNoteLine('跟张三换班'));
      expect(_rowOf(s, day)['note'], '备注：跟张三换班');
    });

    test('额外备注（请假 / 加班）：与信息卡同一格式', () {
      final s = snap(dayExtras: {
        dayNumber(day): {
          7: const DayExtra(
            leaveMinutes: 240,
            overtimeMinutes: 120,
            leaveNote: '看病',
            overtimeNote: '赶工',
          ),
        },
      });
      expect(_rowOf(s, day)['note'], L10n.dayExtraNoteLine('看病', '赶工'));
      expect(_rowOf(s, day)['note'], '请假备注：看病 · 加班备注：赶工');
    });

    test('两种都有：一行一条（换行分隔），顺序与信息卡一致（额外备注在前）', () {
      final s = snap(
        dayNotes: {
          dayNumber(day): {7: '换班'},
        },
        dayExtras: {
          dayNumber(day): {
            7: const DayExtra(leaveMinutes: 240, leaveNote: '看病'),
          },
        },
      );
      expect(
        _rowOf(s, day)['note'],
        '${L10n.dayExtraNoteLine('看病', null)}\n${L10n.shiftNoteLine('换班')}',
      );
    });

    test('没有备注：note 为 null；不传备注参数时与原来逐字节一致（只多一个 note 键）', () {
      final plain = snap();
      expect(_rowOf(plain, day)['note'], isNull);
      // 显式传空表与不传完全等价 —— 旧调用方一个字都不用改。
      final explicit = snap(
        dayNotes: const <int, Map<int, String>>{},
        dayExtras: const <int, Map<int, DayExtra>>{},
      );
      expect(jsonEncode(explicit), jsonEncode(plain));
      // 旧字段一个没动（挑几个最容易受影响的对一下）。
      final row = _rowOf(plain, day);
      expect(row['shiftName'], '白班');
      expect(row['shiftNote'], isNotNull);
      expect(row.containsKey('note'), true,
          reason: 'note 键要恒在（值为 null），原生按「键存在且非空」判');
    });

    test('按天烘焙：只在写了备注的那一天出现，窗口里别的天都是 null', () {
      final next = DateTime(2026, 10, 16);
      final s = snap(dayNotes: {
        dayNumber(day): {7: '只有这天有'},
      });
      expect(_rowOf(s, day)['note'], L10n.shiftNoteLine('只有这天有'));
      expect(_rowOf(s, next)['note'], isNull);
      final days = (s['days']! as List).cast<Map>();
      expect(days.where((r) => r['note'] != null).length, 1,
          reason: '备注明细只该落在写备注的那一天');
    });

    test('英文界面：备注行文案随语言走', () {
      L10n.locale = 'en';
      addTearDown(() => L10n.locale = 'zh');
      final s = snap(
        dayNotes: {
          dayNumber(day): {7: 'swap'},
        },
        dayExtras: {
          dayNumber(day): {
            7: const DayExtra(overtimeMinutes: 60, overtimeNote: 'rush'),
          },
        },
      );
      expect(
        _rowOf(s, day)['note'],
        '${L10n.dayExtraNoteLine(null, 'rush')}\n${L10n.shiftNoteLine('swap')}',
      );
      expect((_rowOf(s, day)['note']! as String).contains('备注'), false);
    });

    test('空白表（跟随法定节假日，没有班次）那天也能显示备注', () {
      final blank = ShiftSchedule(
        name: '跟随法定节假日',
        anchorDate: DateTime.utc(2026, 9, 18),
        classes: const [],
        cycle: const [],
      );
      final s = snap(
        chain: ScheduleChain(fallback: blank, fallbackId: 9),
        dayNotes: {
          dayNumber(day): {9: '今天休息'},
        },
      );
      expect(_rowOf(s, day)['hasShift'], false);
      expect(_rowOf(s, day)['note'], L10n.shiftNoteLine('今天休息'));
    });
  });

  // ── v0.15.14：第 4 张卡「工资 / 工时」的快照字段 ───────────────────────────
  //
  // 这张卡的数据全部按日烘焙进 days[]（workStartMs / workEndMs / workMinutes /
  // paydayInDays），跨天刷新时原生只重渲染旧快照、不跑 Dart，挂顶层的话过零点就
  // 错了。工资/发薪两块受支持者开关与隐私开关双重控制，金额绝不能在未开启时
  // 出现在快照里。
  group('v0.15.14 工资工时卡快照', () {
    // 2026-09-18 白班（08:30–20:30）、9-19 夜班（20:30–次日 08:30）、9-20 休班。
    final white = DateTime(2026, 9, 18);
    final night = DateTime(2026, 9, 19);
    final rest = DateTime(2026, 9, 20);

    Map<String, Object?> workSnap({
      DateTime? now,
      DayExtrasByDay dayExtras = const <int, Map<int, DayExtra>>{},
      SalaryConfig? salaryConfig,
      bool salaryFeatureActive = false,
      bool showSalaryOnWidget = false,
      int? salaryEstimateCents,
    }) =>
        buildWidgetSnapshot(
          chain: _chain(_schedule()),
          now: now ?? DateTime(2026, 9, 18, 10),
          themeMode: 'system',
          accent: 0xFF4F5BE8,
          todayTodoCount: 0,
          dayExtras: dayExtras,
          salaryConfig: salaryConfig,
          salaryFeatureActive: salaryFeatureActive,
          showSalaryOnWidget: showSalaryOnWidget,
          salaryEstimateCents: salaryEstimateCents,
        );

    Map workCardOf(Map s) => s['workCard']! as Map;

    test('workStartMs / workEndMs：白班当天、夜班跨零点到次日、休班为 null', () {
      final s = workSnap();
      expect(_rowOf(s, white)['workStartMs'],
          DateTime(2026, 9, 18, 8, 30).millisecondsSinceEpoch);
      expect(_rowOf(s, white)['workEndMs'],
          DateTime(2026, 9, 18, 20, 30).millisecondsSinceEpoch);
      // 夜班 20:30 → 次日 08:30：结束落在第二天。
      expect(_rowOf(s, night)['workStartMs'],
          DateTime(2026, 9, 19, 20, 30).millisecondsSinceEpoch);
      expect(_rowOf(s, night)['workEndMs'],
          DateTime(2026, 9, 20, 8, 30).millisecondsSinceEpoch);
      expect(_rowOf(s, rest)['workStartMs'], isNull);
      expect(_rowOf(s, rest)['workEndMs'], isNull);
    });

    test('workMinutes：与 shiftStatsFor 同口径（班次时长 − 请假 + 加班），整月求和一致', () {
      final plain = workSnap();
      expect(_rowOf(plain, white)['workMinutes'], 720);
      expect(_rowOf(plain, night)['workMinutes'], 720);
      expect(_rowOf(plain, rest)['workMinutes'], 0);

      // 请假扣工时、加班叠加；整天请假不计工时。
      final extras = <int, Map<int, DayExtra>>{
        dayNumber(white): {11: const DayExtra(leaveMinutes: 240)},
        dayNumber(rest): {13: const DayExtra(overtimeMinutes: 120)},
      };
      final withExtras = workSnap(dayExtras: extras);
      expect(_rowOf(withExtras, white)['workMinutes'], 480);
      expect(_rowOf(withExtras, rest)['workMinutes'], 120);

      // 整月求和 == shiftStatsFor 的 totalMinutes（正常 + 加班）。
      final stats = shiftStatsFor(
        chain: _chain(_schedule()),
        from: DateTime(2026, 9, 1),
        to: DateTime(2026, 9, 30),
        extras: extras,
      );
      final days = (withExtras['days']! as List).cast<Map>();
      final sum = days
          .where((r) {
            final d = DateTime.fromMillisecondsSinceEpoch(
                (r['day'] as int) * Duration.millisecondsPerDay,
                isUtc: true);
            return d.year == 2026 && d.month == 9;
          })
          .fold<int>(0, (a, r) => a + (r['workMinutes'] as int));
      expect(sum, stats.totalMinutes);
    });

    test('paydayDaysLeft：今天发薪 / 当月没有该日按月末 / 跨月跨年', () {
      // 31 号：2 月按最后一天（2027 平年 28 日、2028 闰年 29 日）。
      expect(paydayDaysLeft(DateTime(2027, 2, 27), 31), 1);
      expect(paydayDaysLeft(DateTime(2027, 2, 28), 31), 0);
      expect(paydayDaysLeft(DateTime(2027, 3, 1), 31), 30);
      expect(paydayDaysLeft(DateTime(2028, 2, 28), 31), 1);
      expect(paydayDaysLeft(DateTime(2028, 2, 29), 31), 0);
      // 31 号在 30 天的月份同样落到月末。
      expect(paydayDaysLeft(DateTime(2026, 11, 30), 31), 0);
      expect(paydayDaysLeft(DateTime(2026, 12, 1), 31), 30);
      // 跨年：12 月 20 日 → 次年 1 月 15 日。
      expect(paydayDaysLeft(DateTime(2026, 12, 20), 15), 26);
      // 普通 15 号。
      expect(paydayDaysLeft(DateTime(2026, 10, 15), 15), 0);
      expect(paydayDaysLeft(DateTime(2026, 10, 14), 15), 1);
      expect(paydayDaysLeft(DateTime(2026, 10, 16), 15), 30);
      // 非法值返回 null。
      expect(paydayDaysLeft(DateTime(2026, 10, 15), 0), isNull);
      expect(paydayDaysLeft(DateTime(2026, 10, 15), 32), isNull);
    });

    test('days[].paydayInDays 按日烘焙（支持者开启 + 工资已配置 + 设了发薪日）', () {
      const cfg = SalaryConfig(basicCents: 500000, payday: 15);
      final s = workSnap(
        now: DateTime(2026, 10, 14, 9),
        salaryConfig: cfg,
        salaryFeatureActive: true,
      );
      expect(_rowOf(s, DateTime(2026, 10, 14))['paydayInDays'], 1);
      expect(_rowOf(s, DateTime(2026, 10, 15))['paydayInDays'], 0);
      expect(_rowOf(s, DateTime(2026, 10, 16))['paydayInDays'], 30);
      expect(workCardOf(s)['payday'], 15);

      // 发薪日未设置 → 全部 null。
      final unset = workSnap(
        now: DateTime(2026, 10, 14, 9),
        salaryConfig: const SalaryConfig(basicCents: 500000),
        salaryFeatureActive: true,
      );
      expect(_rowOf(unset, DateTime(2026, 10, 14))['paydayInDays'], isNull);
      expect(workCardOf(unset)['payday'], isNull);
    });

    test('隐私与支持者闸门：未开启 / 未配置 / 开关关时金额绝不进快照', () {
      const cfg = SalaryConfig(basicCents: 500000, payday: 15);
      const amountCents = 1234567; // 虚构数字：¥12,345.67
      String encoded(Map s) => jsonEncode(s);

      // ① 支持者功能关着（即使调用方误传了金额）→ 发薪与金额全不出现。
      final off = workSnap(
        salaryConfig: cfg,
        salaryFeatureActive: false,
        showSalaryOnWidget: true,
        salaryEstimateCents: amountCents,
      );
      expect(workCardOf(off)['salaryText'], isNull);
      expect(workCardOf(off)['salaryMonth'], isNull);
      expect(workCardOf(off)['payday'], isNull);
      expect(_rowOf(off, white)['paydayInDays'], isNull);
      expect(encoded(off).contains('12,345'), false);
      expect(encoded(off).contains('$amountCents'), false);
      expect(workCardOf(off).containsKey('salaryCents'), false);

      // ② 工资未配置 → 整块隐藏。
      final unconfigured = workSnap(
        salaryConfig: const SalaryConfig(payday: 15),
        salaryFeatureActive: true,
        showSalaryOnWidget: true,
        salaryEstimateCents: amountCents,
      );
      expect(workCardOf(unconfigured)['salaryText'], isNull);
      expect(workCardOf(unconfigured)['payday'], isNull);

      // ③ 默认关着「显示预计工资」→ 只有发薪日天数，没有任何金额。
      final hidden = workSnap(
        salaryConfig: cfg,
        salaryFeatureActive: true,
        salaryEstimateCents: amountCents,
      );
      expect(workCardOf(hidden)['payday'], 15);
      expect(_rowOf(hidden, white)['paydayInDays'], isNotNull);
      expect(workCardOf(hidden)['salaryText'], isNull);
      expect(workCardOf(hidden)['salaryMonth'], isNull);
      expect(encoded(hidden).contains('12,345'), false);
      expect(encoded(hidden).contains('$amountCents'), false);

      // ④ 开关打开 → 金额出现，且带生成月份（跨月后原生据此隐藏旧估算）。
      final shown = workSnap(
        salaryConfig: cfg,
        salaryFeatureActive: true,
        showSalaryOnWidget: true,
        salaryEstimateCents: amountCents,
      );
      expect(workCardOf(shown)['salaryText'], L10n.widgetSalaryEstimate(amountCents));
      expect(workCardOf(shown)['salaryText'], contains('12,345.67'));
      expect(workCardOf(shown)['salaryMonth'], 202609);

      // ⑤ 开关打开但支持者功能关着 → 仍不出现。
      final gated = workSnap(
        salaryConfig: cfg,
        salaryFeatureActive: false,
        showSalaryOnWidget: true,
        salaryEstimateCents: amountCents,
      );
      expect(workCardOf(gated)['salaryText'], isNull);
      expect(encoded(gated).contains('12,345'), false);
    });

    test('文案全部由 Dart 侧下发（中英随 L10n），原生不写中文字面量', () {
      final zh = workCardOf(workSnap())['labels']! as Map;
      expect(zh['toStart'], L10n.widgetWorkToStart);
      expect(zh['toEnd'], L10n.widgetWorkToEnd);
      expect(zh['done'], L10n.widgetWorkDone);
      expect(zh['rest'], L10n.widgetWorkRest);
      expect(zh['noShift'], L10n.widgetWorkNoShift);
      expect(zh['hoursLabel'], L10n.widgetWorkHoursLabel);
      expect(zh['hourUnit'], L10n.widgetWorkHourUnit);
      expect(zh['minUnit'], L10n.widgetWorkMinuteUnit);
      expect(zh['unitSep'], L10n.widgetWorkUnitSep);
      expect(zh['paydayToday'], L10n.widgetWorkPaydayToday);
      expect(zh['paydayFormat'], L10n.widgetWorkPaydayFormat);

      L10n.locale = 'en';
      addTearDown(() => L10n.locale = 'zh');
      final en = workCardOf(workSnap())['labels']! as Map;
      expect(en['toEnd'], 'Until off');
      expect(en['hoursLabel'], isNot(zh['hoursLabel']));
      expect(en['paydayFormat'], contains('%d'));
    });
  });

  // ── 桌面小组件整改 · 批次 1：快照主班次化 + 桌面本月统计只计主班次 ──────
  //
  // 用户反馈：用附加排班后，周条出现「白 / 休 / …」、今日卡标题被截、本月统计
  // 「白26·休41·…」溢出。旧字段保留多轨 join 语义（旧渲染器 / 旧快照回退依赖
  // 它们），另加 main* 可选字段只描述主班次；桌面今日卡的月统计改为只计主班次。
  group('主班次化（桌面小组件整改 · 批次 1）', () {
    final now = DateTime(2026, 10, 15, 9);
    final d18 = DateTime(2026, 9, 18); // 白班
    final d20 = DateTime(2026, 9, 20); // 休班

    ManualShift manualOn(DateTime day) => ManualShift(
          day: dayNumber(day),
          name: '替班',
          abbr: '特',
          startMinute: 9 * 60,
          endMinute: 17 * 60,
          color: 0xFFAA3377,
        );

    test('① 单轨日：main* 与旧字段完全一致，extraLaneCount=0，tally 与 monthTallyFor 相同', () {
      final chain = _chain(_schedule());
      final s = _snap(chain, now);
      for (final r in (s['days']! as List).cast<Map>()) {
        expect(r['mainShiftName'], r['shiftName']);
        expect(r['mainShiftAbbr'], r['shiftAbbr']);
        expect(r['mainShiftNote'], r['shiftNote']);
        expect(r['mainTimeRange'], r['timeRange']);
        expect(r['mainIsRest'], r['isRest']);
        expect(r['extraLaneCount'], 0);
        expect(r['extraLabel'], isNull);
      }
      for (final m in (s['months']! as List).cast<Map>()) {
        // 批次 5：桌面口径标签改为「本月班次」（与工作块「本月工时」区分），
        // 计数正文仍与旧 monthTallyFor 逐字一致。
        final legacy = monthTallyFor(chain, DateTime(m['y'] as int, m['m'] as int))!;
        expect(
          m['tally'],
          legacy.replaceFirst(L10n.monthTally, L10n.widgetMonthTally),
          reason: '单轨排班的桌面本月统计正文必须与旧 monthTallyFor 逐字一致（仅标签区分）',
        );
      }

      // 无任何轨（空链）：main* 走默认值。
      final empty = _snap(null, now);
      for (final r in (empty['days']! as List).cast<Map>()) {
        expect(r['mainShiftName'], '');
        expect(r['mainShiftAbbr'], '');
        expect(r['mainShiftNote'], isNull);
        expect(r['mainTimeRange'], isNull);
        expect(r['mainIsRest'], true);
        expect(r['extraLaneCount'], 0);
        expect(r['extraLabel'], isNull);
      }
      for (final m in (empty['months']! as List).cast<Map>()) {
        expect(m['tally'], isNull);
      }
    });

    test('② 多条附加排班：main* 不含「 / 」、extraLaneCount 正确、旧 join 字段保留', () {
      final o1 = _overlay(1, _auxSchedule(const [_extraMid]));
      final o2 = _overlay(2, _auxSchedule(const [_extraLate]));
      final o3 = _overlay(3, _auxSchedule(const [_extraOt]));
      final single = _rowOf(_snap(_chain(_schedule()), d18), d18);

      final cases = <(List<ScheduleOverlay>, int, String, String)>[
        ([o1], 1, '白班 / 中班', '白 / 中'),
        ([o1, o2], 2, '白班 / 中班 / 晚班', '白 / 中 / 晚'),
        ([o1, o2, o3], 3, '白班 / 中班 / 晚班 / 加班', '白 / 中 / 晚 / 加'),
      ];
      for (final (overlays, extra, oldName, oldAbbr) in cases) {
        final s = _snap(_multiChain(overlays: overlays), d18);
        final row = _rowOf(s, d18);
        // 主班次字段只描述主排班那一条。
        expect(row['mainShiftName'], '白班');
        expect(row['mainShiftAbbr'], '白');
        expect(row['mainIsRest'], false);
        expect(row['mainTimeRange'], single['timeRange']);
        expect(row['mainShiftNote'], single['shiftNote']);
        expect(row['mainShiftNote'], alarmNote(_schedule().classes[0]));
        for (final k in ['mainShiftName', 'mainShiftAbbr', 'mainShiftNote', 'mainTimeRange']) {
          expect((row[k]! as String).contains(' / '), false, reason: '$k 不许含多轨拼接');
        }
        // 旧字段保持多轨 join 语义。
        expect(row['shiftName'], oldName);
        expect(row['shiftAbbr'], oldAbbr);
        expect((row['shiftNote']! as String).contains(' / '), true);
        expect(row['timeRange'], contains(' / '));
        // 主班次色：主排班恒在首位，旧 color 就是主班次色。
        expect(row['color'], 0xFF4C8DFF);
        // 另 N 班。
        expect(row['extraLaneCount'], extra);
        expect(row['extraLabel'], '另 $extra 班');
      }

      // 主班次是休班 + 附加有班：mainShiftNote 为 null（不许出现误导性的
      // 「休息日 · 不响闹钟」），mainIsRest 按主班次判 true（旧 isRest 是「全休」）。
      final restRow = _rowOf(
        _snap(_multiChain(overlays: [o1]), d20),
        d20,
      );
      expect(restRow['mainShiftName'], '休班');
      expect(restRow['mainShiftAbbr'], '休');
      expect(restRow['mainIsRest'], true);
      expect(restRow['isRest'], false, reason: '旧 isRest 仍是「全部轨都休」');
      expect(restRow['mainShiftNote'], isNull);
      expect(restRow['mainTimeRange'], isNull);
      expect(restRow['shiftNote'], contains(L10n.restNoAlarm));
      expect(restRow['shiftNote'], contains(' / '));
      expect(restRow['extraLaneCount'], 1);
    });

    test('③ 手动临时班次：有主班次时只进 extraLaneCount / extraLabel', () {
      final chain = _multiChain(manualShifts: {dayNumber(d18): manualOn(d18)});
      final row = _rowOf(_snap(chain, d18), d18);
      expect(row['shiftName'], '白班 / 替班');
      expect(row['shiftAbbr'], '白 / 特');
      expect(row['mainShiftName'], '白班');
      expect(row['mainShiftAbbr'], '白');
      expect(row['mainIsRest'], false);
      expect(row['mainTimeRange'], L10n.timeRange('08:30', '20:30', false));
      expect(row['mainShiftNote'], alarmNote(_schedule().classes[0]));
      expect(row['extraLaneCount'], 1);
      expect(row['extraLabel'], '另 1 班');
      expect(row['color'], 0xFF4C8DFF);

      // 主排班 + 1 条附加 + 手动临时 → 2 条「另」。
      final withOverlay = _multiChain(
        overlays: [_overlay(1, _auxSchedule(const [_extraMid]))],
        manualShifts: {dayNumber(d18): manualOn(d18)},
      );
      final row2 = _rowOf(_snap(withOverlay, d18), d18);
      expect(row2['mainShiftName'], '白班');
      expect(row2['extraLaneCount'], 2);
      expect(row2['extraLabel'], '另 2 班');
      expect(row2['shiftName'], '白班 / 中班 / 替班');
    });

    test('④ extraLabel 中英文案（zh「另 N 班」/ en「+N shift(s)」英文单复数）', () {
      final overlays = [
        _overlay(1, _auxSchedule(const [_extraMid])),
        _overlay(2, _auxSchedule(const [_extraLate])),
      ];
      final chain = _multiChain(overlays: overlays);
      expect(_rowOf(_snap(chain, d18), d18)['extraLabel'], '另 2 班');
      expect(L10n.widgetExtraShifts(1), '另 1 班');
      expect(L10n.widgetExtraShifts(3), '另 3 班');

      L10n.locale = 'en';
      addTearDown(() => L10n.locale = 'zh');
      expect(_rowOf(_snap(chain, d18), d18)['extraLabel'], '+2 shifts');
      expect(L10n.widgetExtraShifts(1), '+1 shift',
          reason: '英文单复数：1 必须是单数 shift（不是 +1 shifts）');
      expect(L10n.widgetExtraShifts(2), '+2 shifts');
      expect(L10n.widgetExtraShifts(3), '+3 shifts');
      // 单条附加轨的当天行也要拿到单数文案。
      final one = _multiChain(overlays: [_overlay(1, _auxSchedule(const [_extraMid]))]);
      expect(_rowOf(_snap(one, d18), d18)['extraLabel'], '+1 shift');
    });

    test('⑤ 主排班空白时回退到第一条附加轨', () {
      final chain = _multiChain(
        primaryBlank: true,
        overlays: [
          _overlay(1, _auxSchedule(const [_extraMid])),
          _overlay(2, _auxSchedule(const [_extraLate])),
        ],
      );
      final row = _rowOf(_snap(chain, d18), d18);
      expect(row['shiftName'], '中班 / 晚班');
      expect(row['mainShiftName'], '中班');
      expect(row['mainShiftAbbr'], '中');
      expect(row['mainIsRest'], false);
      expect(row['mainTimeRange'], L10n.timeRange('12:00', '20:00', false));
      expect(row['mainShiftNote'], alarmNote(_extraMid));
      expect(row['extraLaneCount'], 1);
      expect(row['extraLabel'], '另 1 班');
      // 旧 color 取第一条生效轨（叠加自己的 displayColor）。
      expect(row['color'], 0xFF112233);
    });

    test('⑥ 无主班次时手动临时班次顶成主班次；有附加轨时仍只算「另」', () {
      final blankManual = _multiChain(
        primaryBlank: true,
        manualShifts: {dayNumber(d18): manualOn(d18)},
      );
      final row = _rowOf(_snap(blankManual, d18), d18);
      final manualShift = manualOn(d18).toShiftClass();
      expect(row['hasShift'], true);
      expect(row['shiftName'], '替班');
      expect(row['mainShiftName'], '替班');
      expect(row['mainShiftAbbr'], '特');
      expect(row['mainIsRest'], false);
      expect(row['mainTimeRange'], L10n.timeRange('09:00', '17:00', false));
      expect(row['mainShiftNote'], alarmNote(manualShift));
      expect(row['extraLaneCount'], 0);
      expect(row['extraLabel'], isNull);
      expect(row['color'], 0xFFAA3377);

      // 空白主排班 + 附加轨 + 手动临时：主班次回退到附加轨，手动只算「另 1 班」。
      final withOverlay = _multiChain(
        primaryBlank: true,
        overlays: [_overlay(1, _auxSchedule(const [_extraMid]))],
        manualShifts: {dayNumber(d18): manualOn(d18)},
      );
      final row2 = _rowOf(_snap(withOverlay, d18), d18);
      expect(row2['mainShiftName'], '中班');
      expect(row2['extraLaneCount'], 1);
      expect(row2['extraLabel'], '另 1 班');
      expect(row2['shiftName'], '中班 / 替班');
    });

    test('⑦ 多轨月统计只计主班次，计数之和 = 当月天数；App 口径 monthTallyFor 不变', () {
      final sep = DateTime(2026, 9);
      final overlayAll = _overlay(
        1,
        _auxSchedule(const [_extraMid]),
        from: DateTime.utc(2026, 9, 1),
        to: DateTime.utc(2026, 9, 30),
      );
      final chain = _multiChain(overlays: [overlayAll]);
      final s = _snap(chain, now);
      final sepRow = (s['months']! as List)
          .cast<Map>()
          .firstWhere((m) => m['y'] == 2026 && m['m'] == 9);
      final tally = sepRow['tally']! as String;

      int sumOf(String t) => RegExp(r'\d+')
          .allMatches(t.substring(t.indexOf(' ')))
          .fold<int>(0, (a, m) => a + int.parse(m.group(0)!));

      // 只计主班次 → 与单轨主排班逐字一致，附加轨的「中」不出现。
      final appMainTally = monthTallyFor(_chain(_schedule()), sep)!;
      expect(tally, appMainTally.replaceFirst(L10n.monthTally, L10n.widgetMonthTally));
      expect(tally, startsWith('${L10n.widgetMonthTally} '));
      expect(tally.contains('中'), false);
      expect(sumOf(tally), 30, reason: '9 月主排班每天都有班，计数之和必须是 30');

      // 对照：App 用的共享 monthTallyFor 维持逐轨计数（不改它）。
      final appTally = monthTallyFor(chain, sep)!;
      expect(sumOf(appTally), 60);
      expect(appTally, contains('中30'));

      // 空白主排班 + 附加轨：回退的那条就是主班次，逐日计入。
      final blankWithOverlay = _multiChain(
        primaryBlank: true,
        overlays: [overlayAll],
      );
      final blankSep = (_snap(blankWithOverlay, now)['months']! as List)
          .cast<Map>()
          .firstWhere((m) => m['y'] == 2026 && m['m'] == 9);
      expect(blankSep['tally'], '${L10n.widgetMonthTally} 中30');
    });

    test('⑧ todayCard.adjusted 按主班次判定（叠加轨覆盖不再拉高它）', () {
      final d = DateTime(2026, 9, 18, 10);
      final overlayAdjusted = _overlay(
        1,
        _auxSchedule(
          const [
            _extraMid,
            ShiftClass(id: 41, name: '附加休', abbr: '附休', isRest: true),
          ],
          overrides: {dayNumber(d): 1},
        ),
      );

      // 主班次未被调班，只有叠加轨被调班 → 旧 any() 会判 true，新口径按主班次为 false。
      final onlyOverlay = _multiChain(overlays: [overlayAdjusted]);
      expect(onlyOverlay.shiftsOn(d).any((e) => e.adjusted), true);
      expect((_snap(onlyOverlay, d)['todayCard']! as Map)['adjusted'], false);

      // 主班次被调班（即使叠加轨也被调班）→ true。
      final both = _multiChain(
        primary: _schedule(overrides: {dayNumber(d): 2}),
        overlays: [overlayAdjusted],
      );
      expect((_snap(both, d)['todayCard']! as Map)['adjusted'], true);

      // 空白主排班：回退到的叠加轨被调班 → true。
      final fallback = _multiChain(
        primaryBlank: true,
        overlays: [overlayAdjusted],
      );
      expect((_snap(fallback, d)['todayCard']! as Map)['adjusted'], true);

      // 只有手动临时班次（不可调班）→ false。
      final manualOnly = _multiChain(
        primaryBlank: true,
        manualShifts: {dayNumber(d): manualOn(d)},
      );
      expect((_snap(manualOnly, d)['todayCard']! as Map)['adjusted'], false);
    });

    test('⑨ v 仍为 2、新字段只增不改（空链默认值 + JSON 往返）', () {
      const newKeys = [
        'mainShiftName',
        'mainShiftAbbr',
        'mainShiftNote',
        'mainTimeRange',
        'mainIsRest',
        'extraLaneCount',
        'extraLabel',
      ];
      const oldKeys = [
        'day', 'weekday', 'dateShort', 'hasShift', 'isRest', 'shiftName',
        'shiftAbbr', 'color', 'timeRange', 'lunarShort', 'lunarIsHoliday',
        'shiftNote', 'note', 'workStartMs', 'workEndMs', 'workMinutes',
        'paydayInDays',
      ];
      final empty = _snap(null, now);
      expect(empty['v'], 2);
      expect(kWidgetSnapshotVersion, 2);
      final emptyRow = (empty['days']! as List).cast<Map>().first;
      for (final k in [...oldKeys, ...newKeys]) {
        expect(emptyRow.containsKey(k), true, reason: 'days[] 缺键：$k');
      }

      final chain = _multiChain(
        overlays: [_overlay(1, _auxSchedule(const [_extraMid]))],
      );
      final s = _snap(chain, d18);
      final back = jsonDecode(jsonEncode(s)) as Map<String, dynamic>;
      expect(back['v'], 2);
      final rows = (back['days'] as List).cast<Map>();
      final row = rows.firstWhere((r) => r['day'] == dayNumber(d18));
      for (final k in [...oldKeys, ...newKeys]) {
        expect(row.containsKey(k), true, reason: 'JSON 往返后缺键：$k');
      }
      expect(row['mainShiftName'], '白班');
      expect(row['mainShiftAbbr'], '白');
      expect(row['mainShiftNote'], isA<String>());
      expect(row['mainTimeRange'], isA<String>());
      expect(row['mainIsRest'], false);
      expect(row['extraLaneCount'], 1);
      expect(row['extraLabel'], '另 1 班');
      // 旧字段原样保留。
      expect(row['shiftName'], '白班 / 中班');
      expect(row['shiftAbbr'], '白 / 中');
    });
  });

  group('桌面小组件整改 · 批次 5：空态标题 / 无障碍模板 / 本月班次命名', () {
    test('emptyTitle 与 a11y 十个模板随快照下发，中英各自本地化且往返不丢', () {
      final now = DateTime(2026, 9, 18, 10);
      final old = L10n.locale;
      try {
        for (final loc in ['zh', 'en']) {
          L10n.locale = loc;
          final s = _snap(_chain(_schedule()), now);
          expect(s['emptyTitle'], L10n.widgetEmptyTitle);
          expect((s['emptyTitle']! as String).trim().isNotEmpty, true);
          final a11y = (s['a11y']! as Map).cast<String, String>();
          final expected = <String, String>{
            'openApp': L10n.widgetA11yOpenApp,
            'weekRoot': L10n.widgetA11yWeekRoot,
            'weekCol': L10n.widgetA11yWeekCol,
            'todayCard': L10n.widgetA11yTodayCard,
            'monthRoot': L10n.widgetA11yMonthRoot,
            'monthCell': L10n.widgetA11yMonthCell,
            'monthPrev': L10n.widgetA11yMonthPrev,
            'monthNext': L10n.widgetA11yMonthNext,
            'monthToday': L10n.widgetA11yMonthToday,
            'monthTitle': L10n.widgetA11yMonthTitle,
          };
          expect(a11y.keys.toSet(), expected.keys.toSet());
          for (final e in expected.entries) {
            expect(a11y[e.key], e.value, reason: '$loc a11y.${e.key}');
            expect(e.value.trim().isNotEmpty, true);
          }
          final back = jsonDecode(jsonEncode(s)) as Map<String, dynamic>;
          expect(back['v'], 2);
          expect(back['emptyTitle'], L10n.widgetEmptyTitle);
          expect((back['a11y'] as Map)['monthCell'], L10n.widgetA11yMonthCell);
        }
        // 中英确实不同（模板不是一份写死的串）。
        L10n.locale = 'zh';
        final zh = _snap(_chain(_schedule()), now)['a11y'] as Map;
        L10n.locale = 'en';
        final en = _snap(_chain(_schedule()), now)['a11y'] as Map;
        expect(zh['monthPrev'], '上个月');
        expect(en['monthPrev'], 'Previous month');
        expect(zh['openApp'], isNot(en['openApp']));
      } finally {
        L10n.locale = old;
      }
    });

    test('桌面月统计前缀为「本月班次」/「Shifts this month」，与 App 口径 monthTallyFor 区分', () {
      final now = DateTime(2026, 9, 18, 10);
      final old = L10n.locale;
      try {
        for (final loc in ['zh', 'en']) {
          L10n.locale = loc;
          final s = _snap(_chain(_schedule()), now);
          final sep = (s['months']! as List)
              .cast<Map>()
              .firstWhere((m) => m['y'] == 2026 && m['m'] == 9);
          final tally = sep['tally']! as String;
          expect(tally, startsWith('${L10n.widgetMonthTally} '),
              reason: '$loc 桌面月统计前缀应为「本月班次」/「Shifts this month」');
          final shared = monthTallyFor(_chain(_schedule()), DateTime(2026, 9, 1))!;
          expect(shared, startsWith('${L10n.monthTally} '),
              reason: 'App 共享 monthTallyFor 文案不动');
          expect(tally, isNot(shared));
          expect(tally.substring(L10n.widgetMonthTally.length),
              shared.substring(L10n.monthTally.length),
              reason: '只换标签，计数正文与 App 口径逐字一致');
          // 工作块标签仍是「本月工时」，不是同一个词。
          expect(L10n.widgetWorkHoursLabel, isNot(L10n.widgetMonthTally));
        }
      } finally {
        L10n.locale = old;
      }
    });
  });
}
