// app/test/widget_font_scale_guard_test.dart
//
// 桌面小组件的字号**不许跟系统字号走**。
//
// 用户 2026-10-15：「桌面小组件仍按系统 sp 排版 —— 系统字号调到 200% 时桌面那张
// 卡还会跟着变大」。真机实测（font_scale=2.0）：今日卡的「20:30 – 次日08:30」
// 下半截被切、「其他班组」整行不见、「1 项待办」徽章右半截出界；周条七列的
// 「周四 / 周五」挤成一团。根因是**卡片尺寸编译期定死（resizeMode="none"）而
// 字号写 `sp`** —— 尺寸不动、字在长，装不下就切。
//
// Kotlin 在这个仓库里没有可跑的测试目标，所以这一族只能扫源码。它证明不了
// 「画出来好不好看」，但 `sp` 这一条是**纯粹的字面量判据**，扫得住。
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 会渲染真数据的那 9 张（v0.15.14 曾加第 4 张卡 `work_card`；2026-12-23 桌面小组件
/// 整改批次 2 下线 4×2 并把工作/工资块并入今日卡，`work_card` 变成未注册死布局，
/// 随后用户授权清理时已删除文件，故移出清单）。`widget_preview_*`
/// 是静态缩略图（永远不渲染数据），按设计豁免 —— 但**这份清单本身就是自证的一部分**，
/// 见下面第一条。
const List<String> kWidgetLayouts = [
  'month_card',
  'month_cell',
  'today_card',
  'today_standalone',
  'strip_cell',
  'week_strip',
  'crew_chip',
  'empty',
  'placeholder',
];

String _read(String rel) =>
    File('android/app/src/main/res/layout/widget_$rel.xml').readAsStringSync();

/// XML 注释剥成空格（行号不变）—— 注释里写一句 `sp` 不该算违规。
String _stripXmlComments(String s) => s.replaceAllMapped(
      RegExp(r'<!--.*?-->', dotAll: true),
      (m) => m.group(0)!.replaceAll(RegExp(r'[^\n]'), ' '),
    );

/// Kotlin 注释剥成空格（字符串字面量原样留着）。与 `widget_today_card_guard_test.dart`
/// 同一套做法 —— 注释里提一句 `COMPLEX_UNIT_SP` 是**解释规则**，不是违规。
String _stripKotlinComments(String s) {
  final out = StringBuffer();
  var i = 0;
  while (i < s.length) {
    if (s[i] == '"') {
      out.write('"');
      i++;
      while (i < s.length && s[i] != '"') {
        if (s[i] == '\\' && i + 1 < s.length) {
          out.write(s[i]);
          i++;
        }
        out.write(s[i]);
        i++;
      }
      if (i < s.length) {
        out.write('"');
        i++;
      }
      continue;
    }
    if (i + 1 < s.length && s[i] == '/' && s[i + 1] == '/') {
      while (i < s.length && s[i] != '\n') {
        out.write(' ');
        i++;
      }
      continue;
    }
    if (i + 1 < s.length && s[i] == '/' && s[i + 1] == '*') {
      while (i < s.length && !(s[i] == '*' && i + 1 < s.length && s[i + 1] == '/')) {
        out.write(s[i] == '\n' ? '\n' : ' ');
        i++;
      }
      if (i < s.length) {
        out.write('  ');
        i += 2;
      }
      continue;
    }
    out.write(s[i]);
    i++;
  }
  return out.toString();
}

void main() {
  test('自证：清单里是 9 张、preview 那四张和已下线的 work_card 确实不在里面', () {
    expect(kWidgetLayouts, hasLength(9),
        reason: '清单被改短了 —— 那样后面的扫描就会「一个都没扫到」也报绿');
    for (final n in [
      'preview_month',
      'preview_strip',
      'preview_today'
    ]) {
      expect(kWidgetLayouts.contains(n), false,
          reason: '$n 是静态缩略图，按设计豁免');
    }
    expect(kWidgetLayouts.contains('work_card'), false,
        reason: 'work_card 已随 4×2 下线成为死布局 —— 不能再把它当作会被渲染的布局来守');
    // 旧 4×2 死布局已由用户授权清理删除。
    expect(
        File('android/app/src/main/res/layout/widget_work_card.xml').existsSync(),
        false,
        reason: 'widget_work_card.xml 已随 4×2 清理删除，不应再存在');
  });

  test('这 9 张布局里一个 sp 都没有（含注释之外的每一处 textSize）', () {
    final offenders = <String>[];
    for (final n in kWidgetLayouts) {
      final xml = _stripXmlComments(_read(n));
      final hits = RegExp(r'textSize="[0-9.]+sp"').allMatches(xml).length;
      if (hits > 0) offenders.add('$n ($hits 处)');
    }
    expect(offenders, isEmpty,
        reason: '这些布局还在用 sp：${offenders.join('、')} —— sp 会乘系统字号，'
            '而卡片尺寸是编译期定死的，装不下就切内容。改用 dp，并在渲染侧按格子'
            '尺寸 setTextViewTextSize(COMPLEX_UNIT_DIP, …)。');
  });

  test('渲染侧的缩放机制在位，且用的是 DIP 而不是 SP', () {
    final raw = File(
            'android/app/src/main/kotlin/com/daoban/shiftassistantpro/WidgetRenderer.kt')
        .readAsStringSync();
    final kt = _stripKotlinComments(raw);
    // 自证：剥注释之后代码还在
    expect(kt.contains('todayScalePlan'), true, reason: '剥注释剥过头了');
    expect(kt.contains('COMPLEX_UNIT_DIP'), true,
        reason: 'setTextViewTextSize 必须用 COMPLEX_UNIT_DIP —— 用 SP 就等于没脱开');
    expect(kt.contains('COMPLEX_UNIT_SP'), false);
    // 基准字号必须点名出处（写在注释里就够）—— 否则下次调 design_tokens 桌面会静默走样。
    for (final token in ['cellDateSm', 'cellShift', 'tinyLabel', '_cellDesignH']) {
      expect(raw.contains(token), true,
          reason: '基准字号没点名 $token 这个出处');
    }
  });

  // ══════════════════════════════════════════════════════════════════════
  // 批次 3（2026-12-23）：统一字阶 + 统一自适应缩放 + 受控跟随系统字号
  // ══════════════════════════════════════════════════════════════════════

  const ktPath =
      'android/app/src/main/kotlin/com/daoban/shiftassistantpro/WidgetRenderer.kt';

  /// 统一字阶表（唯一出处：docs/decisions/widget.md「小组件字阶表」）。
  /// id → (dp, bold)。所有现役卡布局与 applyScale 基准必须逐项一致。
  const table = <String, (double, bool)>{
    // 今日卡
    'wg_tc_date': (22, true),
    'wg_tc_today_text': (11, false),
    'wg_tc_todo_text': (11, false),
    'wg_tc_adj_text': (11, false),
    'wg_tc_lunar': (14, false),
    'wg_tc_shift': (18, true),
    'wg_tc_note': (13, false),
    'wg_tc_time': (13, false),
    'wg_tc_user_note': (13, false),
    'wg_tc_crew_label': (12, false),
    'wg_tc_tally': (12, false),
    'wg_tc_work_status': (13, false),
    'wg_tc_work_chrono': (18, true),
    'wg_tc_work_hours_label': (12, false),
    'wg_tc_work_hours': (16, true),
    'wg_tc_work_payday': (12, false),
    'wg_tc_work_salary': (13, false),
    // 班组胶囊
    'wg_cc_text': (12, true),
    // 周条
    'wg_sc_weekday': (12, false),
    'wg_sc_day': (13, true),
    'wg_sc_abbr': (12, true),
    // 月历格 + 月历表头
    'wg_mc_day': (13, true),
    'wg_mc_abbr': (12, true),
    'wg_mc_lunar': (11, false),
    'wg_m_title': (16, true),
    'wg_m_prev': (16, false),
    'wg_m_next': (16, false),
    'wg_m_today_text': (12, true),
    'wg_m_wd1': (12, false),
    'wg_m_wd2': (12, false),
    'wg_m_wd3': (12, false),
    'wg_m_wd4': (12, false),
    'wg_m_wd5': (12, false),
    'wg_m_wd6': (12, false),
    'wg_m_wd7': (12, false),
  };

  const layoutFiles = [
    'today_card',
    'crew_chip',
    'strip_cell',
    'month_cell',
    'month_card',
  ];

  test('统一字阶表：布局 dp / 静态 textStyle 与 applyScale 基准三处逐项一致', () {
    final kt = _stripKotlinComments(File(ktPath).readAsStringSync());
    final xmlOf = <String, String>{};
    for (final n in layoutFiles) {
      xmlOf[n] = _stripXmlComments(_read(n));
    }
    for (final e in table.entries) {
      final id = e.key;
      final (dp, bold) = e.value;
      // ① 布局里找到这个 id（带引号结尾，避免 wg_tc_work_hours 命中 _label）
      String? block;
      for (final n in layoutFiles) {
        final i = xmlOf[n]!.indexOf('@+id/$id"');
        if (i >= 0) {
          block = xmlOf[n]!.substring(i, xmlOf[n]!.indexOf('/>', i));
          break;
        }
      }
      expect(block, isNotNull, reason: '$id 不在任何现役布局里');
      final ts = RegExp(r'android:textSize="([0-9.]+)dp"').firstMatch(block!);
      expect(ts, isNotNull, reason: '$id 没有 dp 字号（sp 已被上一条守住）');
      expect(double.parse(ts!.group(1)!), dp,
          reason: '$id 的布局 textSize 与统一字阶表（$dp）不一致');
      final isBold = block.contains('android:textStyle="bold"');
      expect(isBold, bold,
          reason: '$id 的静态 textStyle 与字阶表（bold=$bold）不一致 —— '
              '字重只能写布局静态属性（禁反射 setTypeface）');
      // ② 渲染侧 applyScale 基准与布局同档（同一张表、同一个 s）
      // 2026-12-23 溢出修复：农历/用户备注的字阶基准抽成常量（todayContentLines 量折行
      // 行数与 applyScale 同源），常量必须等于统一字阶表的 dp。
      const roleConst = {
        'wg_tc_lunar': 'TODAY_LUNAR_TEXT_DP',
        'wg_tc_user_note': 'TODAY_USER_NOTE_TEXT_DP',
      };
      final lit = dp == dp.roundToDouble() ? '${dp.toInt()}f' : '${dp}f';
      final constName = roleConst[id];
      if (constName != null) {
        final cm = RegExp('const val $constName = ([0-9.]+)f').firstMatch(kt);
        expect(cm, isNotNull, reason: '缺字阶常量 $constName');
        expect(double.parse(cm!.group(1)!), dp,
            reason: '$constName 与统一字阶表（$dp）分岔了');
        expect(
            RegExp('applyScale\\([^,]+, R\\.id\\.$id, $constName, (?:s|monthScale)\\)')
                .hasMatch(kt),
            true,
            reason: '$id 的 applyScale 基准应引用 $constName（与 todayContentLines 同源）');
        continue;
      }
      final ok = id.startsWith('wg_m_wd')
          ? kt.contains('applyScale(v, wdIds[i], 12f, monthScale)')
          : id == 'wg_m_title'
              // 批次 5 收尾：标题基准 16dp 经 monthTitleTextDp shrink-only（上限 16、
              // 下限 11），由 widget_beauty_a11y_guard_test 守上限与算式；这里守接入。
              ? RegExp(r'applyScale\(v, R\.id\.wg_m_title, titleBaseDp, monthScale\)')
                  .hasMatch(kt)
              : RegExp('applyScale\\([^,]+, R\\.id\\.$id, $lit, (?:s|monthScale)\\)')
                  .hasMatch(kt);
      expect(ok, true,
          reason: '$id 的 applyScale 基准不是 $lit（或没接入统一缩放 s）');
    }
    // todayContentLines 量折行用的字号必须与 applyScale 同一对常量（不许再写 14f/13f 字面量）
    final tcl = kt.substring(kt.indexOf('internal fun todayContentLines('),
        kt.indexOf('private fun textLines('));
    expect(tcl.contains('TODAY_LUNAR_TEXT_DP * f'), true,
        reason: 'todayContentLines 农历量宽应引用 TODAY_LUNAR_TEXT_DP');
    expect(tcl.contains('TODAY_USER_NOTE_TEXT_DP * f'), true,
        reason: 'todayContentLines 备注量宽应引用 TODAY_USER_NOTE_TEXT_DP');
    expect(tcl.contains('14f * f') || tcl.contains('13f * f'), false,
        reason: 'todayContentLines 仍在写 14f/13f 字面量（与字阶表分岔风险）');
    // 自证：表被清空就什么都扫不到；代表性角色必须覆盖到。
    expect(table.length, greaterThanOrEqualTo(30));
    for (final id in ['wg_tc_work_chrono', 'wg_sc_abbr', 'wg_mc_abbr', 'wg_cc_text']) {
      expect(table.containsKey(id), true);
    }
  });

  test('字重纪律：静态 textStyle，Kotlin 不反射 setTypeface；量宽 Paint 同为粗体', () {
    final raw = File(ktPath).readAsStringSync();
    final kt = _stripKotlinComments(raw);
    // 自证：注释里出现 setTypeface 不算（剥注释真的生效）
    expect(_stripKotlinComments('// 不许 setTypeface\nval x = 1').contains('setTypeface'),
        false);
    expect(kt.contains('renderTodayCard'), true, reason: '剥注释剥过头了');
    expect(kt.contains('setTypeface'), false,
        reason: '不许反射 setTypeface —— 宿主进程会抛 ActionException；字重只写静态 textStyle');
    // 两个量宽函数的 Paint 必须是 DEFAULT_BOLD（与粗体胶囊文字同源）
    for (final fn in ['private fun chipWidthPx(', 'private fun crewChipWidthPx(']) {
      final i = kt.indexOf(fn);
      expect(i, greaterThanOrEqualTo(0), reason: '找不到 $fn');
      final body = kt.substring(i, kt.indexOf('\n    }', i));
      expect(body.contains('Typeface.DEFAULT_BOLD'), true,
          reason: '$fn 的量宽 Paint 不是粗体 —— 量出来比渲染窄会裁字');
      expect(body.contains('measureText'), true, reason: '$fn 没真量');
    }
    // chipWidthPx 的 8dp 与布局 paddingHorizontal=4dp×2 对齐
    final chip = _read('month_cell');
    expect(chip.contains('paddingHorizontal="4dp"'), true);
    expect(kt.contains('8f * density'), true);
  });

  test('月历上限 1.25 已删：三张卡都走同一受控缩放 plan，不设会把内容顶出卡的下限', () {
    final kt = _stripKotlinComments(File(ktPath).readAsStringSync());
    expect(kt.contains('MAX_CARD_SCALE'), false,
        reason: '旧的 1.25 上限随 cardScale 一并删除；放大只由受控 fontScale(≤1.2) 决定');
    expect(kt.contains('private fun cardScale('), false,
        reason: '月历独立 cardScale 已并入 monthCellScale');
    expect(kt.contains('MIN_CARD_SCALE'), false,
        reason: '旧的 0.85 下限钳位会顶出内容（250dp 短卡裁底），已删除');
    expect(kt.contains('todayScalePlan('), true);
    expect(kt.contains('weekScalePlan('), true);
    expect(kt.contains('monthCellScale('), true);
    expect(kt.contains('systemFontFactor('), true);
    // 周条与月历/今日卡都读系统 fontScale
    for (final tag in ['week', 'month', 'today']) {
      expect(
          RegExp('$tag\\w*Plan\\(|monthCellScale\\(', caseSensitive: false)
              .hasMatch(kt),
          true);
    }
    // 周条必须真的接入缩放（applyScale 三处）
    final ws = kt.substring(kt.indexOf('private fun weekStrip('),
        kt.indexOf('internal fun monthCovered('));
    for (final id in ['wg_sc_weekday', 'wg_sc_day', 'wg_sc_abbr']) {
      expect(ws.contains('applyScale(c, R.id.$id,'), true,
          reason: '周条 $id 没接入统一缩放 s');
    }
    // 徽章、表头、班组嵌套文字也接入
    final today = kt.substring(kt.indexOf('private fun renderTodayCard('),
        kt.indexOf('private fun todayStandalone('));
    for (final id in [
      'wg_tc_today_text',
      'wg_tc_todo_text',
      'wg_tc_adj_text',
      'wg_tc_work_status',
      'wg_tc_work_chrono',
      'wg_tc_work_hours',
      'wg_tc_work_salary',
    ]) {
      expect(today.contains('applyScale(v, R.id.$id,'), true,
          reason: '今日卡 $id 没接入统一缩放 s');
    }
    expect(today.contains('applyScale(chip, R.id.wg_cc_text, 12f, s)'), true);
    final month = kt.substring(kt.indexOf('private fun monthCard('),
        kt.indexOf('private fun stripCellPx('));
    for (final id in ['wg_m_title', 'wg_m_prev', 'wg_m_next', 'wg_m_today_text']) {
      expect(month.contains('applyScale(v, R.id.$id,'), true,
          reason: '月历 $id 没接入统一缩放 monthScale');
    }
    expect(month.contains('applyScale(v, wdIds[i], 12f, monthScale)'), true);
    expect(month.contains('applyScale(c, R.id.wg_mc_day,'), true);
    expect(month.contains('applyScale(c, R.id.wg_mc_abbr,'), true);
    expect(month.contains('applyScale(c, R.id.wg_mc_lunar,'), true);
  });

  test('纯函数不变量：由源码常量重算，任意尺寸/字号组合都不溢出、不裁字', () {
    final raw = File(ktPath).readAsStringSync();
    final kt = _stripKotlinComments(raw);
    // 批次 5 起部分常量改为引用式（TODAY_CARD_PAD_H = 三段相加、WEEK_STRIP_PAD_H = 2f * 单边），
    // 这里按「数字 / 标识符递归 / + 与 *」求值，仍从源码实算。
    double c(String name) {
      final m = RegExp('const val $name = ([^\n]+)').firstMatch(kt);
      expect(m, isNotNull, reason: 'WidgetRenderer.kt 里找不到常量 $name');
      double eval(String e) {
        final plus = e.split('+');
        if (plus.length > 1) return plus.fold(0.0, (a, b) => a + eval(b));
        final mul = e.split('*');
        if (mul.length > 1) return mul.fold(1.0, (a, b) => a * eval(b));
        final t = e.trim().replaceAll('f', '');
        return double.tryParse(t) ?? c(t);
      }

      return eval(m!.group(1)!);
    }

    final fMin = c('WIDGET_FONT_SCALE_MIN');
    final fMax = c('WIDGET_FONT_SCALE_MAX');
    final compactBelow = c('WIDGET_COMPACT_BELOW');
    final padV = c('TODAY_CARD_PAD_V');
    final padH = c('TODAY_CARD_PAD_H');
    final rowFixedW = c('TODAY_ROW_FIXED_W');
    final rowFixedNoTodoW = c('TODAY_ROW_FIXED_NO_TODO_W');
    final dateTextW = c('TODAY_DATE_TEXT_W');
    final nFix = c('TODAY_NORMAL_FIXED_H');
    final cFix = c('TODAY_COMPACT_FIXED_H');
    final mFix = c('TODAY_MINIMAL_FIXED_H');
    // 2026-12-23 溢出修复：可缩放段按真实行盒（≈1.5em）拆成逐角色常量 + 实测行数。
    final base = c('TODAY_SCALABLE_BASE_H');
    final lunarLineH = c('TODAY_LUNAR_LINE_H');
    final noteLineH = c('TODAY_NOTE_LINE_H');
    final tallyTextW = c('TODAY_TALLY_TEXT_W');
    // 自证：行盒常量不得回退到旧模型的乐观估值（AOSP/NotoSans 实测 CJK ≈1.5em）。
    expect(base, greaterThanOrEqualTo(164.0),
        reason: '可缩放基础段低估了真实行盒（日期 33.5 / 班次 27.2 / 时间 20.2 / '
            '统计 18.5 / 工作块 20.2+24.5+20.2）');
    expect(c('TODAY_DATE_LINE_H'), greaterThanOrEqualTo(33.0));
    expect(lunarLineH, greaterThanOrEqualTo(21.0), reason: '14dp CJK 行盒实测 21dp');
    expect(c('TODAY_SHIFT_LINE_H'), greaterThanOrEqualTo(27.0));
    expect(c('TODAY_TIME_LINE_H'), greaterThanOrEqualTo(19.5));
    expect(noteLineH, greaterThanOrEqualTo(19.5), reason: '13dp CJK 行盒实测 20dp');
    expect(c('TODAY_TALLY_LINE_H'), greaterThanOrEqualTo(18.0));
    expect(c('TODAY_WORK_STATUS_LINE_H'), greaterThanOrEqualTo(19.5));
    expect(c('TODAY_WORK_HOURS_LINE_H'), greaterThanOrEqualTo(24.0));
    expect(c('TODAY_WORK_PAY_LINE_H'), greaterThanOrEqualTo(19.5));
    expect(tallyTextW, greaterThanOrEqualTo(196.5),
        reason: '本月统计英文实测 196.5dp（中文 190dp），预算不得更窄');
    final mSca = c('TODAY_MINIMAL_SCALABLE_H');
    expect(mSca, closeTo(base, 1e-6), reason: 'MINIMAL 可缩放段应等于基础段');
    expect(c('TODAY_COMPACT_SCALABLE_H'), closeTo(base + lunarLineH, 1e-6));
    expect(c('TODAY_NORMAL_SCALABLE_H'), closeTo(base + lunarLineH + noteLineH, 1e-6));
    final wPadH = c('WEEK_STRIP_PAD_H'), wPadV = c('WEEK_STRIP_PAD_V');
    final wCol = c('WEEK_COL_DESIGN_W'), wFix = c('WEEK_STRIP_FIXED_H');
    final wTxt = c('WEEK_STRIP_TEXT_H'), wTight = c('WEEK_STRIP_TEXT_H_TIGHT');
    final wBelow = c('WEEK_STRIP_COMPACT_BELOW');
    final mcW = c('MONTH_CELL_DESIGN_W'), mcFix = c('MONTH_CELL_FIXED_H');
    final mcSca = c('MONTH_CELL_SCALABLE_H');

    // 与 Kotlin 逐字同一套算式
    double fontFactor(double raw) => raw.clamp(fMin, fMax);
    double heightFit(double availH, double fix, double sca) {
      final v = (availH - fix) / sca;
      return v < 0.01 ? 0.01 : v;
    }

    // 与 Kotlin todayScalePlan 逐字同一套算式：宽度 fit 取日期行与本月统计单行预算的较小者；
    // 竖向可缩放高 = base + 农历行数×21.5 + 备注行数×20.2（行数由运行时 StaticLayout 实测）。
    (double, int, double) todayPlan(double raw, double cw, double ch,
        {required bool todoVisible,
        required int lunarLines,
        required int noteLines}) {
      final f = fontFactor(raw);
      final availW = cw - padH, availH = ch - 2 * padV;
      final fixedW = todoVisible ? rowFixedW : rowFixedNoTodoW;
      double floor01(double v) => v < 0.01 ? 0.01 : v;
      final wFitDate = floor01((availW - fixedW) / dateTextW);
      final wFitTally = floor01(availW / tallyTextW);
      final wFit = wFitDate < wFitTally ? wFitDate : wFitTally;
      final lu = lunarLines.clamp(0, 2).toDouble();
      final no = noteLines.clamp(0, 2).toDouble();
      final nSca = base + lunarLineH * lu + noteLineH * no;
      final cSca = base + lunarLineH * lu;
      double pick(double fix, double sca) {
        final v = [f, heightFit(availH, fix, sca), wFit]
            .reduce((a, b) => a < b ? a : b);
        return floor01(v);
      }
      final nh = heightFit(availH, nFix, nSca);
      if (nh >= compactBelow) {
        final s = pick(nFix, nSca);
        return (s, 0, nFix + nSca * s);
      }
      final ch2 = heightFit(availH, cFix, cSca);
      if (ch2 >= compactBelow) {
        final s = pick(cFix, cSca);
        return (s, 1, cFix + cSca * s);
      }
      final s = pick(mFix, mSca);
      return (s, 2, mFix + mSca * s);
    }

    (double, bool, double) weekPlan(double raw, double cw, double ch) {
      final f = fontFactor(raw);
      final w = ((((cw - wPadH) / 7) - 4) / wCol).clamp(0.01, double.infinity);
      final availH = ch - wPadV;
      final nh = heightFit(availH, wFix, wTxt);
      if (nh >= wBelow) {
        final s = [f, nh, w].reduce((a, b) => a < b ? a : b);
        return (s, false, wFix + wTxt * s);
      }
      final th = heightFit(availH, wFix, wTight);
      final s = [f, th, w].reduce((a, b) => a < b ? a : b);
      return (s, true, wFix + wTight * s);
    }

    double monthScale(double raw, double cw, double ch) {
      final f = fontFactor(raw);
      final w = cw / mcW;
      final h = (ch - mcFix) / mcSca;
      final v = [f, w, h].reduce((a, b) => a < b ? a : b);
      return v < 0.01 ? 0.01 : v;
    }

    // 受控跟随：夹在 [0.9, 1.2]
    expect(fMin, 0.9);
    expect(fMax, 1.2);
    expect(fontFactor(0.85), 0.9);
    expect(fontFactor(1.0), 1.0);
    expect(fontFactor(1.15), 1.15);
    expect(fontFactor(1.3), 1.2);
    expect(fontFactor(2.0), 1.2);

    // 今日卡：K90 4×4 实卡（342×394）font 1.0，351dp 宽下农历与备注各 1 行 → NORMAL、s=1（只缩不放）
    final k90 = todayPlan(1.0, 342, 394, todoVisible: true, lunarLines: 1, noteLines: 1);
    expect(k90.$2, 0, reason: '4×4 默认字号不应降档');
    expect(k90.$1, 1.0, reason: '默认字号下空间 fit 不应放大（s 应恰为 1.0）');
    expect(k90.$1, closeTo(1.0, 1e-6), reason: '正常档（351×396 f=1.0）观感不变：s 必须仍是 1.0');
    expect(k90.$3, lessThanOrEqualTo(394 - 2 * padV + 0.01));
    // 351×396 f=1.15（1+1 行）仍 s=1.15 不被误缩：hFit=(362−124)/206=1.155 ≥ 1.15
    final k90Big = todayPlan(1.15, 342, 394, todoVisible: true, lunarLines: 1, noteLines: 1);
    expect(k90Big.$2, 0);
    expect(k90Big.$1, closeTo(1.15, 1e-6),
        reason: '宽卡 1.15 字号（1+1 行）应保持 s=1.15 不降');
    // 2.0 字号 → 收到 ≤1.2，且仍装得下（宽高任一先卡住都行）
    final big = todayPlan(2.0, 342, 394, todoVisible: true, lunarLines: 1, noteLines: 1);
    expect(big.$1, lessThanOrEqualTo(1.2));
    expect(big.$1, greaterThan(1.0), reason: '有空间时系统大字号应能放大到 >1.0');
    expect(big.$3, lessThanOrEqualTo(394 - 2 * padV + 0.01));
    // 0.85 字号 → 受控下限 0.9
    expect(
        todayPlan(0.85, 342, 394, todoVisible: true, lunarLines: 1, noteLines: 1).$1,
        closeTo(0.9, 1e-6));

    // 批次 2 审查遗留：Android <12 / 小格设备按 4×4 minHeight=250dp → 可用高 218
    for (final cw in [250.0, 342.0]) {
      for (final raw in [0.85, 1.0, 1.15, 1.3, 2.0]) {
        final p = todayPlan(raw, cw, 250,
            todoVisible: true, lunarLines: 1, noteLines: 1);
        final availH = 250 - 2 * padV;
        expect(p.$2, 2,
            reason: '卡高 250dp 必须进 MINIMAL（宽 $cw / font $raw）—— 否则内容裁底');
        expect(p.$3, lessThanOrEqualTo(availH + 0.01),
            reason: '250dp 卡高下渲染高 ${p.$3} > 可用 $availH（宽 $cw / font $raw）');
        expect(p.$1, greaterThanOrEqualTo(0.5),
            reason: '进了 MINIMAL 仍应维持可读字号（宽 $cw / font $raw 得 ${p.$1}）');
      }
    }
    // 旧 4×3 实例实高 291.3dp → COMPACT（隐藏班组行+用户备注；按真实行盒 fit 到 ≈0.976）
    final legacy = todayPlan(1.0, 342, 291.3,
        todoVisible: true, lunarLines: 1, noteLines: 1);
    expect(legacy.$2, 1);
    expect(legacy.$1, closeTo(heightFit(291.3 - 2 * padV, cFix, base + lunarLineH), 1e-6));
    expect(legacy.$3, lessThanOrEqualTo(291.3 - 2 * padV + 0.01));

    // 审查阻塞 1：窄 4 列卡（260–275dp）宽度按 fixedW + textW×s 建模；降档只看高度。
    // 日期行 = 固定宽徽章（待办显示 150 / 无待办 60）+ 日期文字预算 102×s ≤ availW；
    // 2026-12-23 起再加「本月统计单行」200×s ≤ availW（原 260dp 无待办 ELLIPSIZED 根因）。
    expect(rowFixedNoTodoW, 60, reason: '无待办固定宽 = 今天徽章 52 + marginStart 8');
    for (final cw in [260.0, 265.0, 270.0, 275.0]) {
      final availW = cw - padH;
      for (final raw in [0.85, 1.0, 1.15, 1.3, 2.0]) {
        // 最坏折算：窄卡上农历/备注按 2 行（实际行数由实测决定，≤2）
        for (final lu in [1, 2]) {
          for (final no in [1, 2]) {
            final p = todayPlan(raw, cw, 396,
                todoVisible: true, lunarLines: lu, noteLines: no);
            expect(p.$2, 0,
                reason: '卡宽 $cw（availW $availW）不得仅因宽度降档（font $raw）');
            expect(rowFixedW, 150, reason: '固定宽徽章（有待办）= 52 + 8 + 84 + 6');
            expect(rowFixedW + dateTextW * p.$1, lessThanOrEqualTo(availW + 0.01),
                reason: '日期行溢出：cardW=$cw font=$raw s=${p.$1} → '
                    '${rowFixedW + dateTextW * p.$1} > $availW（日期会被省略）');
            expect(tallyTextW * p.$1, lessThanOrEqualTo(availW + 0.01),
                reason: '本月统计溢出：cardW=$cw font=$raw s=${p.$1} → '
                    '${tallyTextW * p.$1} > $availW（tally 会被省略）');
            expect(p.$1, lessThanOrEqualTo(fontFactor(raw) + 1e-6));
            // 高度仍满足
            expect(nFix + (base + lunarLineH * lu + noteLineH * no) * p.$1,
                lessThanOrEqualTo(396 - 2 * padV + 0.01),
                reason: '高度溢出：cardW=$cw font=$raw lines=$lu/$no s=${p.$1}');
            // 无待办：固定宽只用 60，wFit 放宽且日期行同样不溢出
            final pNo = todayPlan(raw, cw, 396,
                todoVisible: false, lunarLines: lu, noteLines: no);
            expect(pNo.$2, 0);
            expect(rowFixedNoTodoW + dateTextW * pNo.$1,
                lessThanOrEqualTo(availW + 0.01),
                reason: '无待办日期行溢出：cardW=$cw font=$raw s=${pNo.$1}');
            expect(tallyTextW * pNo.$1, lessThanOrEqualTo(availW + 0.01),
                reason: '无待办本月统计溢出：cardW=$cw font=$raw s=${pNo.$1}');
            expect(pNo.$1, greaterThanOrEqualTo(p.$1 - 1e-6),
                reason: '无待办不应比有待办更小（固定宽更窄）');
          }
        }
      }
      // 短卡仍按高度降档（与宽度无关）
      expect(todayPlan(1.0, cw, 291.3, todoVisible: true, lunarLines: 2, noteLines: 1).$2, 1,
          reason: '卡宽 $cw × 4×3 高 291.3 应 COMPACT');
      expect(todayPlan(1.0, cw, 250, todoVisible: true, lunarLines: 1, noteLines: 0).$2, 2,
          reason: '卡宽 $cw × 250 高应 MINIMAL');
    }
    // 窄卡有待办时 s 由宽度 fit 约束：260dp 默认字号 s=(218−150)/102≈0.667
    expect(
        todayPlan(1.0, 260, 396, todoVisible: true, lunarLines: 2, noteLines: 1).$1,
        closeTo((218 - 150) / 102, 1e-6));
    expect(
        todayPlan(1.0, 275, 396, todoVisible: true, lunarLines: 2, noteLines: 1).$1,
        closeTo((233 - 150) / 102, 1e-6));
    // 无待办时不白占 90dp：260dp 无待办 wFit=(218−60)/102≈1.549、tally 218/200≈1.09 不约束；
    // 农历 2 行 + 备注 1 行时高度 fit=(364−124)/(164.3+21.5+20.2)=240/206 ≈1.165 ≥1.0 → s=1.0。
    final normalHeight21 = heightFit(396 - 2 * padV, nFix, base + lunarLineH + noteLineH);
    expect(normalHeight21, greaterThan(1.0));
    expect(
        todayPlan(1.0, 260, 396, todoVisible: false, lunarLines: 2, noteLines: 1).$1,
        closeTo(1.0, 1e-6));
    expect(
        todayPlan(1.0, 260, 396, todoVisible: false, lunarLines: 2, noteLines: 1).$1,
        greaterThan(
            todayPlan(1.0, 260, 396, todoVisible: true, lunarLines: 2, noteLines: 1).$1 + 0.3),
        reason: '无待办时宽度模型仍在扣 84+6 的待办徽章');
    // 260dp 无待办、2.0 字号：系统字号上限 1.2 下农历与备注都折 2 行 → 受高度 fit 约束
    final normalHeight22 =
        heightFit(396 - 2 * padV, nFix, base + 2 * lunarLineH + 2 * noteLineH);
    expect(
        todayPlan(2.0, 260, 396, todoVisible: false, lunarLines: 2, noteLines: 2).$1,
        closeTo(normalHeight22, 1e-6),
        reason: '无待办窄卡 2.0 字号应受高度 fit（2 行农历 + 2 行备注）约束');
    // 宽卡（351 实测）宽度不约束：日期 wFit=(309−150)/102=1.559、统计 309/200=1.545
    expect(
        todayPlan(1.0, 351, 396, todoVisible: true, lunarLines: 1, noteLines: 1).$1, 1.0);
    // 320dp × 1.15（农历折 2 行）：高度 fit (364−124)/(164.3+43+20.2)≈1.055 < 1.15 → 缩 s 而不溢出
    final w320 = todayPlan(1.15, 320, 396, todoVisible: true, lunarLines: 2, noteLines: 1);
    expect(w320.$1, lessThan(1.15));
    expect(w320.$3, lessThanOrEqualTo(364 + 0.01));

    // 周条：K90 4×1（342×87），font 1.0 → s=1 不隐藏；font 2.0 → ≤1.2 且装得下
    final w1 = weekPlan(1.0, 342, 87);
    expect(w1.$2, false);
    expect(w1.$1, 1.0);
    final wBig = weekPlan(2.0, 342, 87);
    expect(wBig.$1, lessThanOrEqualTo(1.2));
    expect(wBig.$1, greaterThan(1.0));
    expect(wBig.$3, lessThanOrEqualTo(87 - wPadV + 0.01));
    expect(weekPlan(0.85, 342, 87).$1, closeTo(0.9, 1e-6));
    // 周条 4×1 minHeight=40dp（Android <12 极端）→ 隐藏周几，且高不溢出
    final wTiny = weekPlan(1.0, 342, 40);
    expect(wTiny.$2, true, reason: '40dp 卡高应隐藏周几单字');
    expect(wTiny.$3, lessThanOrEqualTo(40 - wPadV + 0.01));

    // 月历格：K90 4×5 六行月（格 42.5×67），font 1.0 → 1.0；font 2.0 → ≤1.2 且装得下
    expect(monthScale(1.0, 42.5, 67), closeTo(1.0, 1e-6));
    final mBig = monthScale(2.0, 42.5, 67);
    expect(mBig, lessThanOrEqualTo(1.2));
    expect(mBig, greaterThan(1.0));
    expect(mcFix + mcSca * mBig, lessThanOrEqualTo(67 + 0.01));
    expect(monthScale(0.85, 42.5, 67), closeTo(0.9, 1e-6));
    // 批次 5：月历标题行 28→44dp（命中区 ≥44dp），654→6 行月 cellH 重算为
    // `((498 − 16 − 44 − 20) / 6) − 4 = 65.67dp`；物理下界按周几行 20dp 略保守取 65.0dp。
    // 在系统字号上限 1.2 下必须留出 ≥4dp 安全余量，不够就降 s（安全余量 5dp 已计入 fixed）。
    for (final cellH in [65.67, 65.0]) {
      final sBig = monthScale(2.0, 131 / 3, cellH);
      expect(sBig, lessThanOrEqualTo(1.2 + 1e-6));
      expect(sBig, greaterThan(1.0));
      // 模型渲染高 = fixed 10（边距 5 + 安全余量 5）+ 50×s ≤ cellH（模型不变量）；
      // 安全余量 5dp 已计入 fixed，故物理内容（边距 5 + 50×s）之外至少余 4dp。
      expect(mcFix + mcSca * sBig, lessThanOrEqualTo(cellH + 0.01),
          reason: '6 行月 $cellH dp 模型高 ${mcFix + mcSca * sBig} > 格高');
      expect(cellH - (5 + 50 * sBig), greaterThanOrEqualTo(4),
          reason: '6 行月 $cellH dp 在 2.0 字号下余量不足 4dp（s=$sBig）');
    }

    // 全区间不变量：渲染高 ≤ 可用高（不过裁）、日期与统计行宽 ≤ 可用宽
    for (final raw in [0.85, 1.0, 1.15, 1.3, 2.0]) {
      for (var ch = 250.0; ch <= 520.0; ch += 10) {
        for (final lu in [0, 1, 2]) {
          for (final no in [0, 2]) {
            final p = todayPlan(raw, 342, ch,
                todoVisible: true, lunarLines: lu, noteLines: no);
            final availH = ch - 2 * padV;
            expect(p.$3, lessThanOrEqualTo(availH + 0.01),
                reason: 'today 不变量破了：ch=$ch font=$raw lines=$lu/$no → ${p.$3} > $availH');
            expect(p.$1, lessThanOrEqualTo(fontFactor(raw) + 1e-6));
            final availW = 342 - padH;
            expect(rowFixedW + dateTextW * p.$1, lessThanOrEqualTo(availW + 0.01),
                reason: 'today 日期行宽不变量破了：ch=$ch font=$raw s=${p.$1}');
            expect(tallyTextW * p.$1, lessThanOrEqualTo(availW + 0.01),
                reason: 'today 统计行宽不变量破了：ch=$ch font=$raw s=${p.$1}');
          }
        }
        final w = weekPlan(raw, 342, ch);
        expect(w.$3, lessThanOrEqualTo(ch - wPadV + 0.01),
            reason: 'week 不变量破了：ch=$ch font=$raw');
        final cellH = ((ch - 16 - 44 - 20) / 6) - 4;
        if (cellH > mcFix + 2) {
          final ms = monthScale(raw, 42.5, cellH);
          expect(mcFix + mcSca * ms, lessThanOrEqualTo(cellH + 0.01),
              reason: 'month 不变量破了：cellH=$cellH font=$raw');
        }
      }
    }
  });

  test('紧凑降级：COMPACT/MINIMAL 只藏次要行，本月统计 + 工作块（含预计工资）不裁', () {
    final raw = File(ktPath).readAsStringSync();
    final kt = _stripKotlinComments(raw);
    final today = kt.substring(kt.indexOf('private fun renderTodayCard('),
        kt.indexOf('private fun todayStandalone('));
    // 用户备注：仅 NORMAL 显示（空串 / 降档都 GONE，两个方向设满）
    expect(today.contains('d.note.isNullOrEmpty() || todayPlan.mode != TODAY_MODE_NORMAL'),
        true);
    // 其他班组：仅 NORMAL 显示
    expect(today.contains('crews.isEmpty() || todayPlan.mode != TODAY_MODE_NORMAL'), true);
    // 农历：MINIMAL 隐藏
    expect(today.contains('stale || todayPlan.mode == TODAY_MODE_MINIMAL'), true);
    // 本月统计与工作块没有任何被 mode 隐藏的分支（始终按数据显隐）
    expect(today.contains('todayPlan.mode') && RegExp(r'tally[^\n]*todayPlan\.mode').hasMatch(today), false,
        reason: '本月统计不许被紧凑降级隐藏（关键信息）');
    expect(RegExp(r'wg_tc_work_block[^\n]*todayPlan\.mode').hasMatch(today), false,
        reason: '工作块（含发薪/预计工资）不许被紧凑降级隐藏');
    // 保底：固定段 + 可缩放段的设计保证 MINIMAL 仍保留工作块三行（由源码固定常量注释约束：
    // 若有人改常量把 MINIMAL 设计高调到比 COMPACT 还大就红）
    final raw2 = raw;
    double c(String name) {
      final m = RegExp('const val $name = ([^\n]+)').firstMatch(raw2);
      expect(m, isNotNull, reason: '缺常量 $name');
      double eval(String e) {
        final plus = e.split('+');
        if (plus.length > 1) return plus.fold(0.0, (a, b) => a + eval(b));
        final mul = e.split('*');
        if (mul.length > 1) return mul.fold(1.0, (a, b) => a * eval(b));
        final t = e.trim().replaceAll('f', '');
        return double.tryParse(t) ?? c(t);
      }
      return eval(m!.group(1)!);
    }
    expect(c('TODAY_MINIMAL_FIXED_H') + c('TODAY_MINIMAL_SCALABLE_H'),
        lessThan(c('TODAY_COMPACT_FIXED_H') + c('TODAY_COMPACT_SCALABLE_H')));
    expect(c('TODAY_COMPACT_FIXED_H') + c('TODAY_COMPACT_SCALABLE_H'),
        lessThan(c('TODAY_NORMAL_FIXED_H') + c('TODAY_NORMAL_SCALABLE_H')));
    // 预计工资行：宽度不够时藏发薪日、保金额（不许先裁金额）
    expect(today.contains('dropPayday') || today.contains('salaryFits'), true,
        reason: '发薪+工资同行溢出时要有明确降级（隐藏发薪日保金额）');
    expect(today.contains('textWidthPx(context, paydayText'), true);
  });

  test('真机 options 校准：缺省卡尺寸按 Redmi K90 Pro Max 实测（351 / 89 / 396 / 498）', () {
    final raw = File(ktPath).readAsStringSync();
    int c(String name) {
      final m = RegExp('const val $name = (\\d+)').firstMatch(raw);
      expect(m, isNotNull, reason: '只许写死这个浮点数');
      return int.parse(m!.group(1)!);
    }
    // 2026-12-23 真机 OPTION_APPWIDGET_MIN_WIDTH=351（三张 4 列卡），MIN_HEIGHT：
    // 周条 89 / 今日卡 396 / 月历 498 —— 与物理卡实测（宽 341.7 / 高 87 / 393.5）同量级。
    expect(c('DEFAULT_CARD_W_DP'), 351);
    expect(c('DEFAULT_WEEK_H_DP'), 89);
    expect(c('DEFAULT_TODAY_H_DP'), 396);
    expect(c('DEFAULT_MONTH_H_DP'), 498);
    expect(raw.contains('OPTION_APPWIDGET_MIN_WIDTH'), true);
    // 三个渲染入口都用 cardSizeDp（同一套 options 读取）
    final kt = _stripKotlinComments(raw);
    expect(RegExp(r'cardSizeDp\(context, widgetId,').allMatches(kt).length,
        greaterThanOrEqualTo(3));
  });

  test('横向预算：班次备注 maxWidth 给徽章让位；放不下的班组胶囊隐藏而不是被挤扁', () {
    final kt = _stripKotlinComments(File(ktPath).readAsStringSync());
    final today = kt.substring(kt.indexOf('private fun renderTodayCard('),
        kt.indexOf('private fun todayStandalone('));
    // 备注：setMaxWidth 由实测宽算出（扣圆点/班次名实宽/徽章 96+6）
    expect(today.contains('v.setInt(R.id.wg_tc_note, "setMaxWidth", noteMaxPx)'), true,
        reason: '班次备注没设 maxWidth —— 长备注会把 96dp 的已调班徽章顶出卡外');
    expect(today.contains('textWidthPx(context, shiftTitle, 18f * s, true)'), true,
        reason: '预算必须按班次名粗体实宽算');
    expect(today.contains('dpToPx(context, 96)'), true);
    // 班组：用 availPx 做预算，超出的槽位 GONE
    expect(today.contains('usedPx + needPx > availPx'), true,
        reason: '班组胶囊没有横向预算 —— 超出的会被 LinearLayout 挤扁/裁字');
    expect(today.contains('val availPx = availW * density'), true);
    expect(today.contains('v.setViewVisibility(crewSlots[slot], android.view.View.GONE)'), true);
    // 预计工资行：溢出时藏发薪日保金额
    expect(today.contains('dropPayday'), true);
  });

  test('横向固定宽 TODAY_ROW_FIXED_W 与 widget_today_card.xml 的两个徽章宽/边距对账', () {
    final xml = _stripXmlComments(
        _read('today_card'));
    double attr(String id, String pattern) {
      final i = xml.indexOf('@+id/$id"');
      expect(i, greaterThanOrEqualTo(0), reason: '布局里没有 $id');
      final block = xml.substring(i, xml.indexOf('>', i));
      final m = RegExp(pattern).firstMatch(block);
      expect(m, isNotNull, reason: '$id 上找不到 $pattern');
      return double.parse(m!.group(1)!);
    }
    final todayW = attr('wg_tc_today_wrap', r'layout_width="([0-9.]+)dp"');
    final todayM = attr('wg_tc_today_wrap', r'layout_marginStart="([0-9.]+)dp"');
    final todoW = attr('wg_tc_todo_wrap', r'layout_width="([0-9.]+)dp"');
    final todoM = attr('wg_tc_todo_wrap', r'layout_marginStart="([0-9.]+)dp"');
    final kt = _stripKotlinComments(File(ktPath).readAsStringSync());
    final m = RegExp(r'TODAY_ROW_FIXED_W = ([0-9.]+)f').firstMatch(kt);
    expect(m, isNotNull, reason: '缺 TODAY_ROW_FIXED_W');
    expect(double.parse(m!.group(1)!), todayW + todayM + todoW + todoM,
        reason: '固定宽徽章预算与布局的徽章宽/边距分岔');
    final nm = RegExp(r'TODAY_ROW_FIXED_NO_TODO_W = ([0-9.]+)f').firstMatch(kt);
    expect(nm, isNotNull, reason: '缺 TODAY_ROW_FIXED_NO_TODO_W');
    expect(double.parse(nm!.group(1)!), todayW + todayM,
        reason: '无待办固定宽应 = 今天徽章宽 + marginStart（不扣待办徽章）');
    final dm = RegExp(r'TODAY_DATE_TEXT_W = ([0-9.]+)f').firstMatch(kt);
    expect(dm, isNotNull);
    // 仓库内 NotoSansSC Regular 22dp 实测最坏「10月10日」= 92.84dp；×1.06 粗体余量 +2dp = 100.41dp。
    expect(double.parse(dm!.group(1)!), greaterThanOrEqualTo(100.41),
        reason: '日期预算须覆盖实测最坏中文日期 × 粗体余量 + 2dp');
  });
}
