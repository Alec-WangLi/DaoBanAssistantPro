// app/test/widget_today_card_guard_test.dart
//
// 今日卡那几行的**结构不变量**。Kotlin 在这个仓库里没有可跑的测试目标（真机是
// 唯一的眼睛），所以这一族护栏只能**扫源码**：它们证明不了「画出来好不好看」，
// 只证明「该在的东西都在、该走快照的没写死」。
//
// 与 `widget_cell_block_guard_test.dart` / `widget_fixed_cards_guard_test.dart`
// 同一套路、同一份家法。
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/core/design_tokens.dart';

String _read(String rel) {
  final f = File(rel);
  expect(f.existsSync(), true,
      reason: '$rel 不存在 —— 要么实现还没做，要么这条护栏自己跟源码对不上了');
  return f.readAsStringSync();
}

/// 某个 id 那个视图上写的 `android:textSize="…dp"`。找不到就返回 null
/// （由调用点给出「护栏自己跟源码对不上」的理由，而不是在解析里抛）。
double? _textSizeDp(String xml, String id) {
  final i = xml.indexOf('@+id/$id');
  if (i < 0) return null;
  final end = xml.indexOf('/>', i);
  final block = xml.substring(i, end < 0 ? xml.length : end);
  final m = RegExp(r'android:textSize="([0-9.]+)dp"').firstMatch(block);
  return m == null ? null : double.parse(m.group(1)!);
}

/// XML 注释**剥成等长空格** —— 本文件几条断言都是 `contains('layout_height="…"')`
/// 这类字面量，而布局头注里常常为了解释而把这些属性名写进注释；不剥就会「注释里提
/// 一句就算通过」。与 `widget_cell_block_guard_test.dart` 同一套做法。
String _stripXmlComments(String s) => s.replaceAllMapped(
      RegExp(r'<!--.*?-->', dotAll: true),
      (m) => m.group(0)!.replaceAll(RegExp(r'[^\n]'), ' '),
    );

/// 把注释**剥成等长空格**（保留行号、不改变索引），字符串字面量原样留着。
///
/// 必须剥：注释里提到一句「其他班组」不是违规，而注释是解释规则的地方 ——
/// 不剥的话这条护栏会逼着后人不敢在注释里写中文。与 `haptics_guard_test.dart`
/// / `design_tokens_test.dart` 同一套做法。
String _stripComments(String s) {
  final out = StringBuffer();
  var i = 0;
  while (i < s.length) {
    // 字符串字面量（含 Kotlin 的 """）整段照抄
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
  test('今日卡布局有那三个新视图（其他班组标签 / 班次备注 / 本月统计）', () {
    final xml = _read('android/app/src/main/res/layout/widget_today_card.xml');
    for (final id in [
      'wg_tc_crew_label',
      'wg_tc_note',
      'wg_tc_tally',
      'wg_tc_user_note',
    ]) {
      expect(xml.contains('@+id/$id'), true, reason: '$id 不在布局里');
    }
  });

  test('渲染侧读的是快照字段，不是写死的文案', () {
    final kt = _read(
        'android/app/src/main/kotlin/com/daoban/shiftassistantpro/WidgetRenderer.kt');
    expect(kt.contains('d.resolvedShiftNote'), true,
        reason: '班次备注要走按日烘焙的 days[] 主班次字段（旧快照回退 shiftNote）——'
            '挂 todayCard 的话跨天之后它就消失了（原生跨天只重渲染旧快照，不跑 Dart）');
    expect(kt.contains('snap.otherCrews'), true);
    expect(kt.contains('?.tally'), true);
    // 两个方向都要设满：宿主 `reapply` 只重放新动作，漏设的一边会留着上一次的状态。
    for (final id in ['wg_tc_note', 'wg_tc_tally', 'wg_tc_user_note']) {
      expect(kt.contains('R.id.$id, android.view.View.GONE'), true,
          reason: '$id 少了「隐藏」那一支 —— 没有内容的那天会留一条空白');
    }
  });

  test('用户备注：布局 2 行封顶、渲染读按日烘焙的 d.note，空串 GONE、null 判 isNull', () {
    // v0.15.13：今日卡显示用户自己写的当天备注（调班备注 / 请假加班备注），
    // 与日历底栏信息卡同源同格式。挂在 days[] 上按日烘焙（与 shiftNote 同理），
    // 不挂 todayCard —— 跨天刷新原生只重渲染旧快照、不跑 Dart。
    final xml = _stripXmlComments(
        _read('android/app/src/main/res/layout/widget_today_card.xml'));
    final i = xml.indexOf('@+id/wg_tc_user_note');
    expect(i, greaterThanOrEqualTo(0), reason: '布局里没有 wg_tc_user_note');
    final block = xml.substring(xml.lastIndexOf('<TextView', i), xml.indexOf('/>', i));
    expect(block.contains('maxLines="2"'), true, reason: '备注最多两行（4×4 固定卡也放不下更多）');
    expect(block.contains('ellipsize="end"'), true, reason: '超出要省略号，不许硬裁');
    expect(block.contains('layout_width="match_parent"'), true,
        reason: '备注要独占一行（整宽），挤在班次行里会被截没');
    // 批次 3 统一字阶：用户备注归「备注」角色 13dp（与班次备注 / 时间同档），不再跟
    // App 的 microText(12) 同档 —— 字阶表在 docs/decisions/widget.md。
    expect(_textSizeDp(xml, 'wg_tc_user_note'), 13.0,
        reason: '用户备注字号应为统一字阶的「备注」13dp');

    final kt = _stripComments(_read(
        'android/app/src/main/kotlin/com/daoban/shiftassistantpro/WidgetRenderer.kt'));
    final today = kt.substring(
        kt.indexOf('private fun renderTodayCard('),
        kt.indexOf('private fun todayStandalone('));
    expect(today.length, greaterThan(500), reason: '没截出 renderTodayCard');
    expect(today.contains('d.note'), true,
        reason: '用户备注要走按日烘焙的 days[].note —— 挂 todayCard 的话跨天就消失');
    expect(today.contains('tc.note'), false, reason: 'todayCard 上没有 note，别读错来源');
    expect(today.contains('R.id.wg_tc_user_note, android.view.View.VISIBLE'), true,
        reason: '少了「显示」那一支 —— 备注写了也看不见');
    expect(
        RegExp(r'applyScale\(v, R\.id\.wg_tc_user_note, TODAY_USER_NOTE_TEXT_DP, s\)')
            .hasMatch(today),
        true,
        reason: '用户备注没跟今日卡其它字一样按统一缩放 s（基准 TODAY_USER_NOTE_TEXT_DP=13，与今日卡其它字同源）');
    // 批次 5（P1-3）：备注字色由直接写主色改为 `tintInkFor(snap.accent, cardSurface, 0)`
    // —— 压在卡片底（无淡染）上时按对比度把主色朝黑/白调到 AA 4.5:1。
    expect(today.contains('R.id.wg_tc_user_note, tintInkFor(snap.accent, cardSurface, 0)'),
        true,
        reason: '备注文字色应走 tintInkFor(主色, 卡片底, 0)：色相保留、对比度够 AA');

    // 解析侧：Dart 没备注时发的是 JSON null（或旧快照没这个键）。optString(k, "")
    // 遇 JSON null 会返回字面 "null"（AOSP issue 13830），必须先 isNull 判。
    final store = _stripComments(_read(
        'android/app/src/main/kotlin/com/daoban/shiftassistantpro/WidgetStore.kt'));
    expect(store.contains('isNull("note")'), true,
        reason: 'WidgetStore 解析 note 没先判 isNull —— 卡片会印出字面的 null');
    expect(store.contains('optString("note")'), true);
  });

  test('Kotlin 里没有用户可见的中文字面量（这一轮新增的那几行也不许有）', () {
    final kt = _stripComments(_read(
        'android/app/src/main/kotlin/com/daoban/shiftassistantpro/WidgetRenderer.kt'));
    // 自证：剥注释之后代码还在（正则/状态机写歪就成了一句永远为真的空话）
    expect(kt.contains('renderTodayCard'), true, reason: '剥注释剥过头了');
    for (final zh in ['其他班组', '本月', '休息日', '未开启', '前一天', '次日']) {
      expect(kt.contains(zh), false,
          reason: '「$zh」是用户可见文案，必须由 Dart 侧快照下发');
    }
  });

  test('「其他班组」那一行与 App 同一档字号（三处一起对账）', () {
    // 用户 2026-10-16 真机反馈：「『其他班组』那里的字体有点小……如果可以的话，
    // 可以整体再放大一些」。量下来**不是没位置**（卡内上下各还剩约 13dp 富余），
    // 是这一行**写小了一档**：11dp，而 App 同一行 12、这张卡自己的「本月统计」
    // 也是 12 —— App 里「其他班组 / 色块 / 本月统计」本来同一档，是搬到桌面时
    // 这行掉了一级。
    //
    // 这条把**三处**钉在一起：Kotlin 的基准字号、两份布局里的 dp 初值、Dart 令牌。
    // 任何一处单独被改（最典型的是有人调 `design_tokens` 而没回头看桌面），
    // 桌面就与 App 静默分岔 —— 而那种分岔在真机上只能靠肉眼看出来。
    final kt = _read(
        'android/app/src/main/kotlin/com/daoban/shiftassistantpro/WidgetRenderer.kt');
    final m = RegExp(r'applyScale\(v, R\.id\.wg_tc_crew_label, ([0-9.]+)f, s\)')
        .firstMatch(kt);
    expect(m, isNotNull,
        reason: '找不到 wg_tc_crew_label 的 applyScale —— 护栏自己跟源码对不上了');
    expect(double.parse(m!.group(1)!), AppTokens.microText.fontSize,
        reason: '标签的基准字号与 App 的 `microText` 分岔了');

    final card = _read('android/app/src/main/res/layout/widget_today_card.xml');
    expect(_textSizeDp(card, 'wg_tc_crew_label'), AppTokens.microText.fontSize,
        reason: 'widget_today_card.xml 里那个 dp 初值没跟上（它与上面那行要一起改）');

    final chip = _read('android/app/src/main/res/layout/widget_crew_chip.xml');
    expect(_textSizeDp(chip, 'wg_cc_text'), AppTokens.microLabel.fontSize,
        reason: '色块里的文字与 App 的 `microLabel` 分岔了');

    // 自证这条判据有鉴别力：两个令牌**都是 12**，所以「随手写死一个 11」会被抓住，
    // 而「两边都写成别的同一个数」抓不住 —— 那本来就是设计变更，不是分岔。
    expect(AppTokens.microText.fontSize, AppTokens.microLabel.fontSize,
        reason: '两个令牌不再同档了 —— 「其他班组」这一行是按它们同档才对齐的，'
            '重新定档要连带复核桌面这两处');
  });

  test('竖条通高：根是横向 LinearLayout，竖条 6dp 宽、match_parent 高', () {
    final xml = _stripXmlComments(
        _read('android/app/src/main/res/layout/widget_today_card.xml'));
    // 根是**横向** LinearLayout —— 竖条贴左、内容列占满剩余宽，竖条 match_parent 高才能
    // 被二次测量成内容列高（FrameLayout 只量一次、match_parent 会解析成位图自己的高，
    // 于是竖条固定 200dp、与内容脱钩，还把卡片撑高）。
    // 根是文件里第一个 <LinearLayout>（头注释之后）。
    final rootStart = xml.indexOf('<LinearLayout');
    final rootBlock = xml.substring(rootStart, xml.indexOf('>', rootStart));
    expect(rootBlock.contains('orientation="horizontal"'), true,
        reason: '根不是横向 LinearLayout —— 竖条 match_parent 高不会被量成内容高');
    // 竖条那一层：从 id 截到自闭合，免得匹配到别的视图。
    final bar = xml.indexOf('@+id/wg_tc_bar');
    expect(bar, greaterThanOrEqualTo(0), reason: '没有 wg_tc_bar');
    final barBlock = xml.substring(bar, xml.indexOf('/>', bar));
    expect(barBlock.contains('layout_width="6dp"'), true,
        reason: '竖条不是 6dp 宽（App 里是 6dp）');
    expect(barBlock.contains('layout_height="match_parent"'), true,
        reason: '竖条不是 match_parent 高 —— 那它就不会通到内容底（旧实现是 24dp）');
    final kt = _stripComments(_read(
        'android/app/src/main/kotlin/com/daoban/shiftassistantpro/WidgetRenderer.kt'));
    expect(kt.contains('dpToPx(context, 6)'), true,
        reason: '竖条位图不是 6dp 宽');
    expect(kt.contains('dpToPx(context, 200)'), true,
        reason: '竖条位图高度不是 200dp —— 改回 24dp 会被 fitXY 拉成长椭圆两端（半径 3dp → 25dp）');
  });

  test('其他班组：胶囊位图宽来自文字现量（不是写死的比例）', () {
    final kt = _read(
        'android/app/src/main/kotlin/com/daoban/shiftassistantpro/WidgetRenderer.kt');
    // ⚠️ **必须先剥注释再断言**：这几条都是 `contains`，而注释里正好写着
    // `crewChipWidthPx` / `tintedChip` 这些名字 —— 不剥的话「把调用换成写死的数」
    // 这类改动照样绿（反向验证时当场抓到：把 `crewChipWidthPx(context, …)` 换成
    // `dpToPx(context, 60)` 而注释还在，护栏没有变红）。
    final ktCode = _stripComments(kt);
    final today = ktCode.substring(
        ktCode.indexOf('private fun renderTodayCard('),
        ktCode.indexOf('private fun todayStandalone('));
    expect(today.length, greaterThan(500), reason: '没截出 renderTodayCard');
    expect(today.contains('crewChipWidthPx(context,'), true,
        reason: '胶囊宽度没按「组名+简称」现量 —— 写死的宽要么比文字窄被裁、要么空出一大块');
    // 批次 3：现量宽先存进 chipW（要拿它做横向预算、放不下的胶囊隐藏而不是被挤扁），
    // 再交给 tintedChip；字号是 12 × s（与 wg_cc_text 的 applyScale 同一个 s）。
    expect(
        RegExp(r'val chipW = crewChipWidthPx\(context, crewText, 12f \* s\)')
            .hasMatch(today),
        true,
        reason: '胶囊宽度应按「组名+简称」以 12×s 粗体现量');
    // 判据里带上 `crewChipWidthPx` —— 只写 `tintedChip(crew.color` 的话，**旧实现
    // 也是这么写的**（定值 14×14），改回去照样绿：它证明不了这一版做了什么。
    expect(
        RegExp(r'WidgetChip\.tintedChip\(\s*crew\.color,\s*chipW,')
            .hasMatch(today),
        true,
        reason: '胶囊没走 tintedChip + 现量宽（14% 淡染 + 45% 描边，与 App 同一配方）');
    expect(today.contains('applyScale(chip, R.id.wg_cc_text, 12f, s)'), true,
        reason: '班组胶囊嵌套文字也要接入同一个 s（批次 3 不裁字）');
    expect(today.contains('dpToPx(context, 22)'), true,
        reason: '胶囊高度不是 22dp（与「其他班组」那行同高）');
    // 现量必须是真量：函数体里有 measureText（只「调了 crewChipWidthPx」还不够，
    // 里面写死一个数也能过前一条）。
    final fn = ktCode.substring(ktCode.indexOf('fun crewChipWidthPx('));
    expect(fn.length, greaterThan(100), reason: '没截出 crewChipWidthPx');
    final fnBody = fn.substring(0, fn.indexOf('\n    }'));
    expect(fnBody.contains('measureText'), true,
        reason: 'crewChipWidthPx 函数体里没有 measureText —— 宽度不是真按文字量的');
    expect(fnBody.contains('Typeface.DEFAULT_BOLD'), true,
        reason: '胶囊文字是静态粗体，量宽 Paint 必须同为 DEFAULT_BOLD（否则位图窄于文字裁字）');
  });

  test('主班次接入：今日卡 / 周条 / 月历只读主班次字段，旧快照回退，空白表与休班分开判', () {
    // 批次 1 把 main* 字段发给桌面；批次 2 的渲染器必须改读它们（否则附加排班
    // 仍会以「白 / 休 / …」拼进标题、周条、月历格并溢出）。旧快照缺 main* 键时
    // 由 WidgetStore 的 resolved* 回退到旧的 shiftName/shiftAbbr/shiftNote/timeRange。
    final kt = _stripComments(_read(
        'android/app/src/main/kotlin/com/daoban/shiftassistantpro/WidgetRenderer.kt'));
    final today = kt.substring(
        kt.indexOf('private fun renderTodayCard('),
        kt.indexOf('private fun todayStandalone('));
    expect(today.length, greaterThan(500), reason: '没截出 renderTodayCard');
    for (final t in [
      'resolvedShiftName',
      'resolvedTimeRange',
      'resolvedShiftNote',
      'extraLaneCount',
      'extraLabel',
    ]) {
      expect(today.contains(t), true, reason: '今日卡没用主班次字段 $t');
    }
    for (final legacy in ['d.shiftName', 'd.timeRange', 'd.shiftNote']) {
      expect(today.contains(legacy), false,
          reason: '今日卡还在直接读旧字段 $legacy（多轨 join 会把附加班拼进今日卡）');
    }
    expect(today.contains('resolvedShiftName.isNotEmpty()'), true,
        reason: '空白表/无班（mainShiftName 为 ""）必须与休班（mainShiftName="休班"）分开判，'
            '空时走原有空态（weekday），不能靠 mainIsRest 判');
    expect(today.contains('" · "'), true,
        reason: '多轨时 extraLabel 要并进备注（有备注用分隔符，无备注直接显示 extraLabel）');

    final weekStrip = kt.substring(
        kt.indexOf('private fun weekStrip('),
        kt.indexOf('internal fun monthCovered('));
    expect(weekStrip.length, greaterThan(500), reason: '没截出 weekStrip');
    expect(weekStrip.contains('resolvedShiftAbbr'), true,
        reason: '周条胶囊文案/量宽必须用主班次简称');
    expect(weekStrip.contains('d.shiftAbbr'), false,
        reason: '周条还在读旧的多轨 join shiftAbbr（附加班会把胶囊撑爆）');
    expect(weekStrip.contains('extraLaneCount'), true,
        reason: '周条需要为多轨画轻量标记');

    final monthCard = kt.substring(
        kt.indexOf('private fun monthCard('),
        kt.indexOf('private fun stripCellPx('));
    expect(monthCard.length, greaterThan(500), reason: '没截出 monthCard');
    expect(monthCard.contains('resolvedShiftAbbr'), true,
        reason: '月历格胶囊文案/量宽必须用主班次简称');
    expect(monthCard.contains('d.shiftAbbr'), false,
        reason: '月历格还在读旧的多轨 join shiftAbbr');
    expect(monthCard.contains('extraLaneCount'), true,
        reason: '月历格需要为多轨画轻量标记');

    // 两个胶囊简称都补 ellipsize 防御（窄格/超长简称不许硬裁）。
    for (final entry in {
      'widget_strip_cell.xml': 'wg_sc_abbr',
      'widget_month_cell.xml': 'wg_mc_abbr',
    }.entries) {
      final xml = _stripXmlComments(
          _read('android/app/src/main/res/layout/${entry.key}'));
      final i = xml.indexOf('@+id/${entry.value}');
      expect(i, greaterThanOrEqualTo(0), reason: '${entry.key} 里没有 ${entry.value}');
      final block = xml.substring(xml.lastIndexOf('<TextView', i), xml.indexOf('/>', i));
      expect(block.contains('ellipsize="end"'), true,
          reason: '${entry.value} 缺 ellipsize="end"（长简称会硬裁或被挤出胶囊）');
    }
  });

  test('今日卡上下内边距与统一缩放 plan 的扣减常量同源（只缩不放）', () {
    final xml = _stripXmlComments(
        _read('android/app/src/main/res/layout/widget_today_card.xml'));
    final root = xml.substring(xml.indexOf('<LinearLayout'), xml.indexOf('>', xml.indexOf('<LinearLayout')));
    double padOf(String attr) {
      final m = RegExp('$attr="([0-9.]+)dp"').firstMatch(root);
      expect(m, isNotNull, reason: '根布局找不到 $attr —— 护栏自己跟源码对不上了');
      return double.parse(m!.group(1)!);
    }

    final padTop = padOf('android:paddingTop');
    final padBottom = padOf('android:paddingBottom');
    expect(padTop, inInclusiveRange(14, 16),
        reason: '今日卡上内边距应在 14–16dp（收紧旧 22dp 的上下留白）');
    expect(padBottom, padTop, reason: '上下内边距应当一致（居中外壳平分余量）');

    final kt = _stripComments(_read(
        'android/app/src/main/kotlin/com/daoban/shiftassistantpro/WidgetRenderer.kt'));
    // 批次 5 起 TODAY_CARD_PAD_V 引用 TODAY_PAD_V_DP（16f），仍与 XML 对账。
    final m = RegExp(r'TODAY_PAD_V_DP\s*=\s*([0-9.]+)f').firstMatch(kt);
    expect(m, isNotNull, reason: '找不到 TODAY_PAD_V_DP');
    expect(double.parse(m!.group(1)!), padTop,
        reason: 'Kotlin 的 TODAY_PAD_V_DP 与 XML 的 paddingTop/Bottom 分岔了');
    expect(RegExp(r'TODAY_CARD_PAD_V\s*=\s*TODAY_PAD_V_DP').hasMatch(kt), true,
        reason: 'TODAY_CARD_PAD_V 应引用 TODAY_PAD_V_DP');
    expect(
        RegExp(r'todayScalePlan\(\s*context\.resources\.configuration\.fontScale,\s*'
                r'cardW,\s*cardH,\s*todoVisible,\s*lunarLines,\s*noteLines,?\s*\)')
            .hasMatch(kt),
        true,
        reason: '今日卡必须走统一 todayScalePlan（宽高 + 受控系统字号 + todoVisible + 实测行数），不再单独 fitScale',
    );
    // 2026-12-23 溢出修复：农历/备注行数必须由 todayContentLines（StaticLayout 实测）算出并传入
    expect(
        RegExp(r'val \(lunarLines, noteLines\) = todayContentLines\(\s*'
                r'context, snap, todayIndex, context\.resources\.configuration\.fontScale, cardW,?\s*\)')
            .hasMatch(kt),
        true,
        reason: '农历/备注行数必须由 todayContentLines 按实际宽与系统字号量出，不能写死',
    );
    final today = kt.substring(
        kt.indexOf('private fun renderTodayCard('),
        kt.indexOf('private fun todayStandalone('));
    final linesAt = today.indexOf('todayContentLines(');
    final planAt = today.indexOf('todayScalePlan(');
    expect(linesAt >= 0 && linesAt < planAt, true,
        reason: '农历/备注行数必须在 todayScalePlan 之前量好');
    // 审查阻塞：宽度模型的 todoVisible 必须与 wg_tc_todo_wrap 的 GONE/VISIBLE 同源
    expect(today.contains('val todoText = if (stale) null else tc.todoBadge'), true,
        reason: '待办徽章文案/可见性必须由 todoText 一处算出');
    expect(today.contains('val todoVisible = todoText != null'), true,
        reason: 'todoVisible 必须由 todoText 同源派生');
    expect(
        today.indexOf('val todoVisible = todoText != null') <
            today.indexOf('todayScalePlan('),
        true,
        reason: 'todoVisible 必须在调用 todayScalePlan 之前算好',
    );
    expect(today.contains('if (!todoVisible) {'), true,
        reason: 'wg_tc_todo_wrap 的 GONE/VISIBLE 必须用同一个 todoVisible');
    // 日期 TextView 在布局里是 wrap_content：必须运行时设 setMaxWidth 才有界，
    // 否则超宽会把待办徽章顶出卡外（ellipsize 不生效）。
    expect(
        RegExp(r'v\.setInt\(R\.id\.wg_tc_date, "setMaxWidth", dateMaxPx\)')
            .hasMatch(today),
        true,
        reason: '缺 wg_tc_date 的 setMaxWidth —— 日期超宽会挤掉徽章',
    );
    // dateMaxPx 必须由 (availW − rowFixedW) × density 同源算出，且 rowFixedW 按 todoVisible
    // 在 150/60 两档间选（与 todayScalePlan 同一对常量），不能另写一份魔术数。
    expect(
        RegExp(r'val rowFixedW\s*=\s*if \(todoVisible\) TODAY_ROW_FIXED_W '
                r'else TODAY_ROW_FIXED_NO_TODO_W')
            .hasMatch(today),
        true,
        reason: 'dateMaxPx 的固定宽来源与 todoVisible 分岔了',
    );
    expect(
        RegExp(r'val dateMaxPx\s*=\s*\(\(availW - rowFixedW\) \* density\)'
                r'\.toInt\(\)\.coerceAtLeast\(1\)')
            .hasMatch(today),
        true,
        reason: 'dateMaxPx 必须 = (availW − rowFixedW) × density（与宽度模型同源）',
    );
    expect(kt.contains('cardH - 44f'), false,
        reason: '还留着旧的 cardH - 44f —— 改了 padding 没同步缩放可用高');
    expect(kt.contains('fitScale(cardH - 2f * TODAY_CARD_PAD_V'), false,
        reason: 'renderTodayCard 还在用旧的只按高度 fitScale');
    expect(RegExp(r'TODAY_PAD_V_DP\s*=\s*16f').hasMatch(kt), true,
        reason: 'TODAY_PAD_V_DP 应为 16（与 XML 同源）');
  });

  test('其他班组：槽位自然宽左排，不再四个等宽', () {
    final xml = _stripXmlComments(
        _read('android/app/src/main/res/layout/widget_today_card.xml'));
    for (final id in [
      'wg_tc_crew_slot1',
      'wg_tc_crew_slot2',
      'wg_tc_crew_slot3',
      'wg_tc_crew_slot4',
    ]) {
      final i = xml.indexOf('@+id/$id');
      expect(i, greaterThanOrEqualTo(0), reason: '没有 $id');
      final block = xml.substring(xml.lastIndexOf('<FrameLayout', i), xml.indexOf('/>', i));
      expect(block.contains('layout_width="wrap_content"'), true,
          reason: '$id 不是 wrap_content —— 还是等宽槽，胶囊会摊成方盒而不是紧挨左排');
      expect(block.contains('layout_weight="1"'), false,
          reason: '$id 还带着 weight=1 等宽');
    }
  });
}
