// app/test/widget_beauty_a11y_guard_test.dart
//
// 桌面小组件整改 · 批次 5：美观二梯队 + 无障碍的**静态 / 数学**护栏。
//
// Kotlin 侧没有可跑的单元测试目标，所以这一族扫源码 + 镜像同一套算式：
//   · 三卡间距 / 圆角基线常量与 XML、drawable 逐项对账；
//   · 月历标题行 44dp 命中区、紧凑「今天」按钮、6 行月安全余量 ≥4dp；
//   · tintInkFor（复刻 AppTokens.inkFor）在 16 颗班次色 + 主色 × 深浅卡底
//     （含半透明卡叠最坏壁纸的合成端点）× 淡染 / 无淡染上的 WCAG AA 矩阵；
//   · 空态 / 占位态的高度账与按 variant 隐藏 label；
//   · 无障碍 contentDescription 的来源（Dart 快照 `a11y`）、旧快照回退、API 可用性；
//   · 「本月班次」与工作块「本月工时」的命名区分。
//
// 真机观感（实际像素、TalkBack、OPPO / vivo / AOSP 冒烟）不在本文件证明范围内，
// 待复核清单写在 docs/decisions/widget.md 批次 5。
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/core/shift_palette.dart';
import 'package:shiftassistantpro/core/theme/app_colors.dart';

String _read(String rel) => File(rel).readAsStringSync();

String _kt() => _stripKotlinComments(_read(
    'android/app/src/main/kotlin/com/daoban/shiftassistantpro/WidgetRenderer.kt'));

String _store() => _stripKotlinComments(_read(
    'android/app/src/main/kotlin/com/daoban/shiftassistantpro/WidgetStore.kt'));

String _layout(String name) =>
    _stripXmlComments(_read('android/app/src/main/res/layout/widget_$name.xml'));

String _drawable(String name) =>
    _stripXmlComments(_read('android/app/src/main/res/drawable/$name.xml'));

/// 剥 XML 注释（换成空格、保留换行）。
String _stripXmlComments(String s) => s.replaceAllMapped(
      RegExp(r'<!--.*?-->', dotAll: true),
      (m) => m.group(0)!.replaceAll(RegExp(r'[^\n]'), ' '),
    );

/// 剥 Kotlin 注释（字符串字面量原样保留）。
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

/// 指定 id 的**开标签**（只看 `>` 之前，防匹配错元素）。
String _tagOf(String xml, String id) {
  final i = xml.indexOf('@+id/$id');
  expect(i, greaterThanOrEqualTo(0), reason: '布局里找不到 @+id/$id');
  final start = xml.lastIndexOf('<', i);
  final end = xml.indexOf('>', i);
  return xml.substring(start, end + 1);
}

double _numAttr(String xml, String id, String attr) {
  final tag = _tagOf(xml, id);
  final m = RegExp('$attr="([0-9.]+)dp"').firstMatch(tag);
  expect(m, isNotNull, reason: '$id 上找不到 $attr="…dp"（标签：$tag）');
  return double.parse(m!.group(1)!);
}

/// 从 Kotlin 源码取一个 `const val NAME = …` 的数值（`…f` 可省）。
double _ktConst(String kt, String name) {
  final m = RegExp('const val $name = ([0-9.]+)f?').firstMatch(kt);
  expect(m, isNotNull, reason: 'WidgetRenderer.kt 找不到常量 $name');
  return double.parse(m!.group(1)!);
}

// ── WCAG / inkFor 的 Dart 镜像（与 WidgetRenderer.kt 同一算式） ──

double _lin(int c) {
  final s = c / 255.0;
  return s <= 0.03928 ? s / 12.92 : math.pow((s + 0.055) / 1.055, 2.4).toDouble();
}

double _luminance(int argb) =>
    0.2126 * _lin((argb >> 16) & 0xFF) +
    0.7152 * _lin((argb >> 8) & 0xFF) +
    0.0722 * _lin(argb & 0xFF);

double _contrast(int fg, int bg) {
  final a = _luminance(fg);
  final b = _luminance(bg);
  return (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05);
}

int _compositeOver(int fg, int bg, int alpha) {
  int ch(int shift) {
    final f = (fg >> shift) & 0xFF;
    final b = (bg >> shift) & 0xFF;
    return (f * alpha + b * (255 - alpha)) ~/ 255;
  }

  return (0xFF << 24) | (ch(16) << 16) | (ch(8) << 8) | ch(0);
}

/// 与 Kotlin `lerpArgb` 同式：`floor(a + (b − a) × t + 0.5)`（两边都显式 floor，
/// 不赌 `round` 的 .5 舍入方向）。
int _lerpArgb(int a, int b, double t) {
  int ch(int shift) {
    final av = (a >> shift) & 0xFF;
    final bv = (b >> shift) & 0xFF;
    return (av + (bv - av) * t + 0.5).floor().clamp(0, 255);
  }

  return (ch(24) << 24) | (ch(16) << 16) | (ch(8) << 8) | ch(0);
}

/// 与 App `AppTokens.inkFor` / Kotlin `tintInkFor` 同一算式（4% 一档、最多 72%）。
int _inkFor(int color, int surface, int tintAlpha, {double target = 4.5}) {
  final bg = _compositeOver(color, surface, tintAlpha);
  if (_contrast(color, bg) >= target) return color;
  final toward = _luminance(bg) > 0.5 ? 0xFF000000 : 0xFFFFFFFF;
  var t = 0.08;
  while (t < 0.72 - 1e-9) {
    final cand = _lerpArgb(color, toward, t);
    if (_contrast(cand, bg) >= target) return cand;
    t += 0.04;
  }
  return _lerpArgb(color, toward, 0.72);
}

// ── 批次 3 月历缩放镜像（用于 6 行月安全余量复核；2026-12-31 起含紧凑档 hideLunar） ──
double _systemFontFactor(double raw) => raw.clamp(0.9, 1.2).toDouble();
(double, bool, double) _monthCellPlan(double raw, double cellW, double cellH) {
  final f = _systemFontFactor(raw);
  final w = (cellW / 33.0).clamp(0.01, 9.0).toDouble();
  final fullH = (cellH - 10.0) / 50.0;
  if (fullH >= 0.5) {
    final s = math.min(f, math.min(w, fullH)).clamp(0.01, 9.0).toDouble();
    return (s, false, 10.0 + 50.0 * s);
  }
  final compactH = (cellH - 5.0) / 37.5;
  final s = math.min(f, math.min(w, compactH)).clamp(0.01, 9.0).toDouble();
  return (s, true, 5.0 + 37.5 * s);
}

double _monthCellScale(double raw, double cellW, double cellH) =>
    _monthCellPlan(raw, cellW, cellH).$1;

/// 与 Kotlin `monthTitleTextDp` 同一算式：shrink-only（16 → 下限 11），
/// 按 `titleWidthAt16 × scale` 求比例（scale>1 时缩放后也不超可用宽）。
double _monthTitleTextDp(
    double cardW, double todayW, double titleWidthAt16, double scale) {
  final availW = cardW - 2 * 8.0 - 2 * 44.0 - todayW;
  if (availW <= 0 || titleWidthAt16 <= 0 || scale <= 0) return 11.0;
  return (16.0 * (availW / (titleWidthAt16 * scale))).clamp(11.0, 16.0).toDouble();
}

double _paintWidth(String text, String family, double size) {
  final p = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontFamily: family,
        fontSize: size,
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
      ),
    ),
    textDirection: TextDirection.ltr,
    maxLines: 1,
  )..layout();
  return p.width;
}

/// 粗体比 w400 略宽：量宽按 1.06 系数留余量（Roboto Bold / Noto 粗体）。
double _boldWidth(String text, String family, double size) =>
    _paintWidth(text, family, size) * 1.06;

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final roboto = await File('test/fonts/roboto-regular.ttf').readAsBytes();
    final noto = await File('test/fonts/NotoSansSC-Regular.otf').readAsBytes();
    await (FontLoader('Roboto')..addFont(Future.value(ByteData.sublistView(roboto))))
        .load();
    await (FontLoader('NotoSansSC')..addFont(Future.value(ByteData.sublistView(noto))))
        .load();
  });

  group('批次 5 · 间距 / 圆角基线', () {
    test('三卡圆角 22dp、内嵌块 12dp 与 drawable / 渲染常量同源', () {
      for (final d in ['widget_card_light', 'widget_card_dark', 'widget_page_light', 'widget_page_dark']) {
        expect(_drawable(d).contains('android:radius="22dp"'), true,
            reason: '$d 的外层圆角不再是 22dp（与 CARD_CORNER_DP 分岔）');
      }
      for (final d in ['widget_cell_light', 'widget_cell_dark']) {
        expect(_drawable(d).contains('android:radius="12dp"'), true,
            reason: '$d 的格子圆角不再是 12dp（与 BLOCK_CORNER_DP 分岔）');
      }
      final kt = _kt();
      expect(kt.contains('internal const val CARD_CORNER_DP = 22f'), true);
      expect(kt.contains('internal const val BLOCK_CORNER_DP = 12f'), true);
      // 两处 glassBlock（周条今天列 + 月历今天格）都用 BLOCK_CORNER_DP。
      expect(
        RegExp(r'WidgetChip\.glassBlock\([^)]*BLOCK_CORNER_DP', dotAll: true)
            .allMatches(kt)
            .length,
        2,
        reason: '两处今天玻璃块的圆角都要走 BLOCK_CORNER_DP（12dp）',
      );
      expect(RegExp(r'glassBlock\([^)]*dpToPx\(context, 12\)').hasMatch(kt), false,
          reason: 'glassBlock 还有裸写的 12dp 圆角');
    });

    test('周条 / 今日卡 / 月历 padding 与 Kotlin 常量逐项对账（含 TODAY_CARD_PAD_H=42）', () {
      final kt = _kt();
      expect(_ktConst(kt, 'WEEK_PAD_H_DP'), 8);
      expect(_ktConst(kt, 'WEEK_PAD_V_DP'), 3);
      expect(_ktConst(kt, 'MONTH_PAD_DP'), 8);
      expect(_ktConst(kt, 'TODAY_BAR_W_DP'), 6);
      expect(_ktConst(kt, 'TODAY_BAR_GAP_DP'), 14);
      expect(_ktConst(kt, 'TODAY_PAD_RIGHT_DP'), 22);
      expect(_ktConst(kt, 'TODAY_PAD_V_DP'), 16);
      expect(
        kt.contains('private const val TODAY_CARD_PAD_H = '
            'TODAY_BAR_W_DP + TODAY_BAR_GAP_DP + TODAY_PAD_RIGHT_DP'),
        true,
        reason: 'TODAY_CARD_PAD_H 必须由三段相加得出（批次 3 宽高模型依赖 42）',
      );
      expect(
        kt.contains('private const val TODAY_CARD_PAD_V = TODAY_PAD_V_DP'),
        true,
      );
      expect(
        kt.contains('private const val WEEK_STRIP_PAD_H = 2f * WEEK_PAD_H_DP'),
        true,
      );
      expect(
        kt.contains('private const val WEEK_STRIP_PAD_V = 2f * WEEK_PAD_V_DP'),
        true,
      );

      // 周条：根 padding 8 / 3，卡底 widget_card_light（圆角 22）。
      final week = _layout('week_strip');
      expect(_numAttr(week, 'wg_ws_root', 'paddingLeft'), 8);
      expect(_numAttr(week, 'wg_ws_root', 'paddingRight'), 8);
      expect(_numAttr(week, 'wg_ws_root', 'paddingTop'), 3);
      expect(_numAttr(week, 'wg_ws_root', 'paddingBottom'), 3);
      expect(_tagOf(week, 'wg_ws_root').contains('@drawable/widget_card_light'), true);

      // 月历：根 padding 8、卡底同一张；内格另有 12dp 圆角。
      final month = _layout('month_card');
      final monthRoot = _tagOf(month, 'wg_m_root');
      expect(monthRoot.contains('android:padding="8dp"'), true,
          reason: '月历根 padding 应为 8dp（MONTH_PAD_DP）');
      expect(monthRoot.contains('@drawable/widget_card_light'), true);

      // 今日卡：外壳画卡底；内容根横向 42（竖条 6 + gap 14 + 右 22）、纵向 16。
      final todayOuter = _layout('today_standalone');
      expect(_tagOf(todayOuter, 'wg_ts_root').contains('@drawable/widget_card_light'), true);
      final today = _layout('today_card');
      final tcRoot = _tagOf(today, 'wg_tc_root');
      expect(tcRoot.contains('android:paddingLeft="0dp"'), true);
      expect(tcRoot.contains('android:paddingRight="22dp"'), true);
      expect(tcRoot.contains('android:paddingTop="16dp"'), true);
      expect(tcRoot.contains('android:paddingBottom="16dp"'), true);
      expect(_numAttr(today, 'wg_tc_bar', 'layout_width'), 6);
      // 内容列（竖条之后那个无 id 的 0dp/weight=1 列）marginStart 14dp。
      final afterBar = today.substring(today.indexOf('@+id/wg_tc_bar'));
      final colStart = afterBar.indexOf('layout_marginStart="14dp"');
      expect(colStart, greaterThan(0), reason: '内容列 marginStart 应为 14dp');
      expect(colStart < afterBar.indexOf('@+id/wg_tc_date'), true,
          reason: '14dp 的 marginStart 应在内容列上而不是日期上');
      // 6 + 14 + 22 = 42：与 todayScalePlan 用的 TODAY_CARD_PAD_H 一致。
      expect(6 + 14 + 22, 42);
    });
  });

  group('批次 5 · 月历命中区 / 今天按钮 / 6 行月余量', () {
    test('标题行 44dp、‹ › 44dp 宽、今天按钮 ≥44dp 高命中且互不重叠', () {
      final month = _layout('month_card');
      final kt = _kt();
      expect(_ktConst(kt, 'MONTH_HEADER_DP'), 44);

      // 标题行：wg_m_root 之后、wg_m_prev 之前那个 LinearLayout 高 44dp。
      final prevIdx = month.indexOf('@+id/wg_m_prev');
      final headerStart = month.lastIndexOf('<LinearLayout', prevIdx);
      final headerTag = month.substring(headerStart, month.indexOf('>', headerStart) + 1);
      expect(headerTag.contains('android:layout_height="44dp"'), true,
          reason: '标题行高必须是 44dp（MONTH_HEADER_DP 同源）');

      for (final id in ['wg_m_prev', 'wg_m_next']) {
        expect(_numAttr(month, id, 'layout_width'), 44,
            reason: '$id 命中宽要 ≥44dp');
        expect(_tagOf(month, id).contains('android:layout_height="match_parent"'), true,
            reason: '$id 高应撑满 44dp 标题行');
        // 顺带确认它是标题行的直接子节点、与另外三块平级：不叠在标题 / 今天按钮上。
      }
      final todayTag = _tagOf(month, 'wg_m_today');
      expect(todayTag.contains('android:minWidth="44dp"'), true,
          reason: '今天按钮命中宽 ≥44dp');
      expect(todayTag.contains('android:layout_height="match_parent"'), true,
          reason: '今天按钮命中高 = 标题行 44dp');
      expect(month.contains('@+id/wg_m_today_bg'), true);
      expect(month.contains('@+id/wg_m_today_text'), true);
      // 平级顺序：prev → title → today → next，互不覆盖。
      final order = [
        'wg_m_prev',
        'wg_m_title',
        'wg_m_today',
        'wg_m_next',
      ].map((id) => month.indexOf('@+id/$id')).toList();
      for (var i = 1; i < order.length; i++) {
        expect(order[i], greaterThan(order[i - 1]), reason: '标题行控件顺序异常');
      }

      // 渲染侧：点「今天」= monthStepIntent(delta 0)；文案取快照 today（Kotlin 无中文）；
      // 字色走 tintInkFor；字号纳入统一缩放；旧快照无 today 时隐藏。
      final card = kt.substring(
          kt.indexOf('private fun monthCard('), kt.indexOf('private fun stripCellPx('));
      expect(
        card.contains('v.setOnClickPendingIntent(R.id.wg_m_today, '
            'monthStepIntent(context, widgetId, 0))'),
        true,
        reason: '今天按钮必须复用 monthStepIntent delta 0（回本月）',
      );
      expect(card.contains('val todayLabel = snap.today'), true,
          reason: '今天按钮文案应来自快照 labels.today（Dart 本地化）');
      expect(card.contains('applyScale(v, R.id.wg_m_today_text, 12f, monthScale)'), true,
          reason: '今天按钮文字纳入月历统一缩放（基准 12）');
      expect(card.contains('tintInkFor(snap.accent, pageSurface)'), true,
          reason: '今天按钮字色走 tintInkFor（月历按页面底 pageSurface 选）');
      expect(
        RegExp(r'if \(todayLabel\.isNotEmpty\(\)\)[\s\S]{0,400}?'
                r'setViewVisibility\(R\.id\.wg_m_today, android\.view\.View\.VISIBLE\)')
            .hasMatch(card),
        true,
      );
      expect(
        RegExp(r'else \{[\s\S]{0,300}?'
                r'setViewVisibility\(R\.id\.wg_m_today, android\.view\.View\.GONE\)')
            .hasMatch(card),
        true,
        reason: '旧快照没有 today 文案时必须隐藏今天按钮（两方向设满）',
      );
      final todayTextTag = _tagOf(month, 'wg_m_today_text');
      expect(todayTextTag.contains('android:textSize="12dp"'), true);
      expect(todayTextTag.contains('android:textStyle="bold"'), true);
    });

    testWidgets('英文 / 窄卡标题 shrink-only：250–260dp 完整显示且保底 11dp、中文标题不裁', (tester) async {
      final kt = _kt();
      final month = _layout('month_card');
      expect(_ktConst(kt, 'MONTH_TITLE_DP'), 16);
      expect(_ktConst(kt, 'MONTH_ARROW_DP'), 44);
      expect(_ktConst(kt, 'MONTH_TITLE_MIN_DP'), 11);
      expect(_tagOf(month, 'wg_m_title').contains('android:textSize="16dp"'), true,
          reason: '布局标题基准字号 16dp 要与 MONTH_TITLE_DP 同源');
      for (final id in ['wg_m_prev', 'wg_m_next']) {
        expect(_numAttr(month, id, 'layout_width'), _ktConst(kt, 'MONTH_ARROW_DP'));
      }
      final card = kt.substring(
          kt.indexOf('private fun monthCard('), kt.indexOf('private fun stripCellPx('));
      expect(card.contains('monthTitleTextDp('), true,
          reason: '月历标题要按可用宽走 monthTitleTextDp（shrink-only）');
      expect(card.contains('applyScale(v, R.id.wg_m_title, titleBaseDp, monthScale)'), true);
      expect(
        kt.contains('return (MONTH_TITLE_DP * (availW / (titleWidthAt16 * scale)))'),
        true,
        reason: 'Kotlin 纯函数算式与 Dart 镜像要同式（含 monthScale）',
      );
      expect(
        kt.contains('.coerceIn(MONTH_TITLE_MIN_DP, MONTH_TITLE_DP)'),
        true,
        reason: 'shrink-only：只缩不放，下限 MONTH_TITLE_MIN_DP',
      );
      // 镜像：足够宽不放（16）、极窄退回 11 下限。
      expect(_monthTitleTextDp(351, 44, 50, 1.0), 16);
      expect(_monthTitleTextDp(120, 44, 120, 1.0), 11);

      for (final cardW in [250.0, 260.0]) {
        final cellW = ((cardW - 16) / 7) - 4;
        final monthScale = math.min(1.2, cellW / 33.0);
        // 实际快照英文标题是 MMM yyyy（Dec 2026）：250/260 下 16dp 已放得下。
        final enTodayW = math.max(44.0, _boldWidth('Today', 'Roboto', 12 * monthScale) + 20);
        final enAvail = cardW - 16 - 88 - enTodayW;
        final enW = _boldWidth('Dec 2026', 'Roboto', 16);
        final enBase = _monthTitleTextDp(cardW, enTodayW, enW, monthScale);
        expect(enBase, inInclusiveRange(11.0, 16.0));
        expect(enW * (enBase * monthScale / 16), lessThanOrEqualTo(enAvail + 0.01),
            reason: 'en 标题在 ${cardW}dp 卡宽下仍溢出（avail=$enAvail, w=$enW, base=$enBase）');
        expect(enBase, 16, reason: 'Dec 2026 在 ${cardW}dp 下不该被缩小');

        // 压力：更长的月份全称（假设将来换格式 / 其他语言更长）在 250–260 下必须只缩不放、
        // 底线 ≥11 且仍完整放得下（不能截成省略号）。16dp 原宽 > 可用宽 → 有鉴别力。
        final longW = _boldWidth('December 2026', 'Roboto', 16);
        expect(longW, greaterThan(enAvail),
            reason: '压力串 December 2026 在 16dp 下应比可用宽更长，否则测不出 shrink');
        final longBase = _monthTitleTextDp(cardW, enTodayW, longW, monthScale);
        expect(longBase, inInclusiveRange(11.0, 16.0));
        expect(longBase, lessThan(16));
        expect(longW * (longBase * monthScale / 16), lessThanOrEqualTo(enAvail + 0.01),
            reason: '压力标题在 ${cardW}dp 下缩到下限仍放不下');

        // 中文标题「2026年12月」保持完整（允许必要时轻缩，时间下限同上）。
        final zhTodayW = math.max(44.0, _boldWidth('今天', 'NotoSansSC', 12 * monthScale) + 20);
        final zhAvail = cardW - 16 - 88 - zhTodayW;
        final zhW = _boldWidth('2026年12月', 'NotoSansSC', 16);
        final zhBase = _monthTitleTextDp(cardW, zhTodayW, zhW, monthScale);
        expect(zhBase, inInclusiveRange(11.0, 16.0));
        expect(zhW * (zhBase * monthScale / 16), lessThanOrEqualTo(zhAvail + 0.01),
            reason: '中文标题在 ${cardW}dp 下被裁（avail=$zhAvail, w=$zhW, base=$zhBase）');
      }
      // scale>1（大字档月历）：渲染宽 = w16 × (base × scale / 16) 必须 ≤ 可用宽。
      // 取 w16 = 0.95 × 可用宽：未缩放放得下、乘 1.2 后放不下 → 必须把 scale 计入才不溢出。
      const bigScale = 1.2;
      final bigTodayW = math.max(44.0, _boldWidth('今天', 'NotoSansSC', 12 * bigScale) + 20);
      final bigAvail = 260.0 - 16 - 88 - bigTodayW;
      final bigW16 = bigAvail * 0.95;
      expect(bigW16, lessThanOrEqualTo(bigAvail),
          reason: '前提：标题在 16dp 未缩放时放得下，放大后才溢出');
      expect(bigW16 * bigScale, greaterThan(bigAvail),
          reason: '前提：scale>1 时原 16dp 渲染宽应超过可用宽，否则测不出 scale 项');
      final bigBase = _monthTitleTextDp(260.0, bigTodayW, bigW16, bigScale);
      expect(bigBase, lessThan(16.0));
      expect(bigBase, greaterThanOrEqualTo(11.0));
      expect(bigW16 * (bigBase * bigScale / 16),
          lessThanOrEqualTo(bigAvail + 0.01),
          reason: 'scale>1 时标题渲染宽溢出（应把 monthScale 计入适配）');
      // 足够宽时仍不放大：宽卡 + scale 1.2 下短标题保持 16。
      expect(_monthTitleTextDp(400.0, 44.0, 40.0, 1.2), 16.0);
    });

    test('标题行加高后 6 行月格高与缩放重算，安全余量 ≥4dp（含窄卡 / 短卡）', () {
      final kt = _kt();
      expect(
        kt.contains('(((hDp - 2f * MONTH_PAD_DP - MONTH_HEADER_DP - 20) / rows.toFloat()) - 4f)'),
        true,
        reason: 'monthCellPx 的格高公式必须扣 MONTH_HEADER_DP（44）与 2×MONTH_PAD_DP',
      );
      // 6 行月：K90 实测 options 高 498dp → ((498 − 16 − 44 − 20)/6) − 4 = 65.667dp。
      final cellH6 = ((498 - 16 - 44 - 20) / 6) - 4;
      expect(cellH6, closeTo(65.667, 0.01));
      // 周几行 + 网格顶距 ≤20dp（XML 里去掉 4dp 顶距、网格顶距 2dp），
      // 否则公式扣的 20dp 不够、真机格高小于模型值。
      final month = _layout('month_card');
      final wdIdx = month.indexOf('@+id/wg_m_wd1');
      final wdStart = month.lastIndexOf('<LinearLayout', wdIdx);
      final wdTag = month.substring(wdStart, month.indexOf('>', wdStart) + 1);
      expect(wdTag.contains('layout_marginTop'), false,
          reason: '周几行不应再留顶距（标题行 44dp 已自留白，且 20dp 预算含周几行+网格顶距）');
      final gridTag = _tagOf(month, 'wg_m_grid');
      final gridMargin =
          double.parse(RegExp(r'layout_marginTop="([0-9.]+)dp"').firstMatch(gridTag)!.group(1)!);
      expect(gridMargin, lessThanOrEqualTo(2),
          reason: '网格顶距 ≤2dp，保证 12dp 周几行合计 ≤20dp');
      // 12dp 周几行盒按 1.4× 宽估 ≈16.8 + 2 = 18.8 ≤ 20。
      expect(12 * 1.4 + gridMargin, lessThanOrEqualTo(20.0));

      for (final cellH in [cellH6, 65.0]) {
        for (final raw in [0.85, 1.0, 1.15, 1.3, 2.0]) {
          final p = _monthCellPlan(raw, 131 / 3, cellH);
          expect(p.$2, false, reason: '6 行月 cellH=$cellH 应走三行档（不藏农历）');
          expect(p.$3, lessThanOrEqualTo(cellH + 0.01),
              reason: '6 行月 cellH=$cellH font=$raw 模型高溢出');
        }
        final sBig = _monthCellScale(2.0, 131 / 3, cellH);
        expect(sBig, lessThanOrEqualTo(1.2 + 1e-6));
        expect(sBig, greaterThan(1.0));
        // 安全余量 5dp 已计入 fixed(10)；物理内容 5 + 50×s 之外至少余 4dp。
        expect(cellH - (5 + 50 * sBig), greaterThanOrEqualTo(4.0),
            reason: '6 行月 cellH=$cellH 在 2.0 字号下余量不足 4dp（s=$sBig）');
      }
      // 260–275dp 窄卡：格宽 = (260−16)/7 − 4 = 30.857dp、格高同 6 行月；
      // 只缩不放，内容不溢出。
      for (final w in [260.0, 265.0, 270.0, 275.0]) {
        final cellW = ((w - 16) / 7) - 4;
        final p = _monthCellPlan(1.0, cellW, cellH6);
        expect(p.$1, lessThanOrEqualTo(1.0));
        expect(p.$3, lessThanOrEqualTo(cellH6 + 0.01));
      }
      // 250dp 短卡（Android <12 月历 minHeight 250）：5 行月 / 6 行月都算一遍，
      // 格高 30 / 24.33dp 使三行档 s<0.5 → 紧凑档藏农历；s 至少 0.01、仍满足不溢出。
      for (final rows in [5, 6]) {
        final cellH = ((250 - 16 - 44 - 20) / rows) - 4;
        expect(cellH, greaterThan(5));
        final p = _monthCellPlan(2.0, 42.5, cellH);
        expect(p.$2, true, reason: '250dp 短卡 $rows 行月（cellH=$cellH）应进紧凑档藏农历');
        expect(p.$1, greaterThan(0.01));
        expect(p.$3, lessThanOrEqualTo(cellH + 0.01));
      }
    });

    test('月历周几行固定 20dp（与 monthCellPx 扣的 20 同源）；今天块描边 1dp 与白卡同源', () {
      final month = _layout('month_card');
      // 周几行：固定的 20dp，不再 wrap_content —— 否则行高随 monthScale 变，
      // 真机上「实际格高 ≠ 烘焙今天块位图的格高」→ fitXY 拉伸，圆角被拉成椭圆。
      final wdIdx = month.indexOf('@+id/wg_m_wd1');
      final wdStart = month.lastIndexOf('<LinearLayout', wdIdx);
      final wdTag = month.substring(wdStart, month.indexOf('>', wdStart) + 1);
      expect(wdTag.contains('android:layout_height="20dp"'), true,
          reason: '周几行必须固定 20dp（monthCellPx 按 20dp 扣格高，涨落会让块被拉伸）');
      expect(wdTag.contains('layout_marginTop'), false,
          reason: '周几行不留顶距（20dp 预算 = 周几行 20 + 网格顶距 2，见上一条）');
      for (var i = 1; i <= 7; i++) {
        final tag = _tagOf(month, 'wg_m_wd$i');
        expect(tag.contains('android:layout_height="match_parent"'), true,
            reason: 'wg_m_wd$i 要撑满 20dp 行高才能垂直居中');
        expect(tag.contains('android:gravity="center"'), true,
            reason: 'wg_m_wd$i 文字要垂直居中');
        expect(tag.contains('android:layout_weight="1"'), true);
        expect(tag.contains('android:textSize="12dp"'), true);
        expect(tag.contains('android:maxLines="1"'), true);
      }
      // 同源：monthCellPx 扣的那一笔就是 20（与 XML 同一个数，不是另写一份）。
      final kt = _kt();
      final m = RegExp(
              r'MONTH_HEADER_DP - ([0-9.]+)\) / rows\.toFloat\(\)')
          .firstMatch(kt);
      expect(m, isNotNull, reason: 'monthCellPx 的格高公式不见了/改写了');
      expect(double.parse(m!.group(1)!), 20.0,
          reason: 'monthCellPx 扣的周几行 + 网格顶距必须与 XML 的 20dp 周几行同源');
      final wdH = double.parse(RegExp(r'android:layout_height="([0-9.]+)dp"')
          .firstMatch(wdTag)!
          .group(1)!);
      expect(wdH, 20.0);
      // 网格顶距保持 2dp 不变（brief：别顺手改它）。
      expect(
          _tagOf(month, 'wg_m_grid').contains('android:layout_marginTop="2dp"'), true);

      // 月历今天块：描边 1dp（与邻格白卡 widget_cell_* 的 1dp 描边同源），
      // 不再是 2dp（双层边显重）。周条那一处不在此断言。
      final card = kt.substring(
          kt.indexOf('private fun monthCard('), kt.indexOf('private fun stripCellPx('));
      expect(RegExp(r'WidgetChip\.glassBlock\([^;]*?dpToPx\(context, 1\)\.toFloat\(\)',
              dotAll: true)
          .hasMatch(card), true,
          reason: 'monthCard 的 glassBlock 描边必须走 dpToPx(context, 1)');
      expect(RegExp(r'WidgetChip\.glassBlock\([^;]*?dpToPx\(context, 2\)\.toFloat\(\)',
              dotAll: true)
          .hasMatch(card), false,
          reason: 'monthCard 的 glassBlock 仍是 2dp 描边');
      for (final d in ['widget_cell_light', 'widget_cell_dark']) {
        expect(_drawable(d).contains('android:width="1dp"'), true,
            reason: '$d 白卡描边应为 1dp（与今天块描边同源）');
      }
    });

    test('尺寸与选中态：标题 16 粗 / 周几 12 / 日 13 粗 / 班次 12 / 农历 11 不分叉；周末 muted、节假日红保留', () {
      final cell = _layout('month_cell');
      final dayTag = _tagOf(cell, 'wg_mc_day');
      expect(dayTag.contains('android:textSize="13dp"'), true);
      expect(dayTag.contains('android:textStyle="bold"'), true,
          reason: '日数字静态 bold（TextView 无 setTypeface(int)，靠布局）');
      expect(_tagOf(cell, 'wg_mc_abbr').contains('android:textSize="12dp"'), true);
      expect(_tagOf(cell, 'wg_mc_lunar').contains('android:textSize="11dp"'), true);

      final month = _layout('month_card');
      expect(_tagOf(month, 'wg_m_title').contains('android:textSize="16dp"'), true);
      expect(_tagOf(month, 'wg_m_title').contains('android:textStyle="bold"'), true);
      expect(_tagOf(month, 'wg_m_wd1').contains('android:textSize="12dp"'), true);

      final kt = _kt();
      final card = kt.substring(
          kt.indexOf('private fun monthCard('), kt.indexOf('private fun stripCellPx('));
      // 周末由 LocalDate.dayOfWeek 现算（不改协议），周一到周五=1..5。
      expect(card.contains('val isWeekend = date.dayOfWeek.value >= 6'), true,
          reason: '周末列按 LocalDate.dayOfWeek 判（周六/周日）');
      expect(card.contains('val useInk = (inMonth && !isWeekend) || isToday'), true,
          reason: '今天格保持中性 ink；周末与相邻月 muted；当月工作日 ink');
      // 日数字与简称同用 useInk。
      expect(
        RegExp(r'R\.id\.wg_mc_day, system, dark,\s*if \(useInk\) inkLight else mutedLight')
            .hasMatch(card),
        true,
      );
      expect(
        RegExp(r'R\.id\.wg_mc_abbr, system, dark,\s*if \(useInk\) inkLight else mutedLight')
            .hasMatch(card),
        true,
      );
      // 法定节假日红字全年保留（日数字/农历均走 holiday）。
      expect(
        RegExp(r'R\.id\.wg_mc_lunar, system, dark,\s*'
                r'if \(d\.lunarIsHoliday\) holiday else mutedLight')
            .hasMatch(card),
        true,
        reason: '农历节假日红字不能因周末 muted 被吃掉',
      );
      // 周末胶囊 alpha 只淡一小档；相邻月 0.45 不变。
      expect(card.contains('!inMonth -> ADJACENT_PILL_ALPHA'), true);
      expect(card.contains('isWeekend && !isToday -> 0.85f'), true);
      expect(card.contains('else -> 1f'), true);
      // 今天格仍是半透明玻璃块（glassBlock）而不是实心块或白卡。
      expect(card.contains('WidgetChip.glassBlock('), true);
      // 调休标记明确不做：渲染器里没有调休字段/标记。
      expect(card.contains('workdayOverrides'), false);
    });
  });

  group('批次 5 · tinted 文字对比度（P1-3）', () {
    // 主色直接取 AppColors（改主色后护栏自动跟着变，不会假绿）。
    final accents = <String, int>{
      'primary': AppColors.primary.toARGB32(),
      'sky': AppColors.sky.toARGB32(),
      'teal': AppColors.teal.toARGB32(),
      'orange': AppColors.orange.toARGB32(),
      'rose': AppColors.rose.toARGB32(),
    };
    // 卡片是半透明底：Kotlin tintInkFor 按最坏合成端点选字色 —— 浅卡叠纯黑壁纸
    // #F5F5F5、深卡叠纯白壁纸 #23232B；实际卡底落在 [最浅, 最深] 两端之间：
    //   浅卡实际在 [#F5F5F5, #FFFFFF]，深卡实际在 [#16161E, #23232B]。
    // 卡片底（本周条 / 今日卡）：浅卡叠纯黑壁纸 #F5F5F5、深卡叠纯白壁纸 #23232B；
    // 页面底（月历卡 widget_page_*，不透明）：浅 #F5F6FA→#F2F4F9 取最暗端 #F2F4F9、
    // 深 #0B0B10→#15151B 取最亮端 #15151B。
    const codeSurface = <String, int>{
      'card-light': 0xFFF5F5F5,
      'card-dark': 0xFF23232B,
      'page-light': 0xFFF2F4F9,
      'page-dark': 0xFF15151B,
    };
    const actualSurfaces = <String, List<int>>{
      'card-light': [0xFFF5F5F5, 0xFFFFFFFF],
      'card-dark': [0xFF16161E, 0xFF23232B],
      'page-light': [0xFFF2F4F9, 0xFFF5F6FA],
      'page-dark': [0xFF0B0B10, 0xFF15151B],
    };

    test('16 颗班次色 + 主色 × 半透明卡底最坏合成端点 × 淡染/无淡染：AA ≥4.5（正常文字阈值）', () {
      final colors = <String, int>{
        for (var i = 0; i < kShiftPalette.length; i++)
          'palette[$i] #${kShiftPalette[i].toRadixString(16)}': kShiftPalette[i],
        for (final e in accents.entries)
          'accent:${e.key} #${e.value.toRadixString(16)}': e.value,
      };
      expect(kShiftPalette.length, 16);
      expect(accents.length, AppColors.accentPalette.length,
          reason: '主色清单要与 AppColors.accentPalette 同步，改一处要回来补');
      for (final c in colors.entries) {
        for (final mode in codeSurface.keys) {
          for (final alpha in [36, 0]) {
            // tintInkFor 只拿到一个近似底（最坏端点）；真实卡底随壁纸在两端之间。
            final ink = _inkFor(c.value, codeSurface[mode]!, alpha);
            for (final surface in actualSurfaces[mode]!) {
              final bg = _compositeOver(c.value, surface, alpha);
              final cr = _contrast(ink, bg);
              expect(cr, greaterThanOrEqualTo(4.5 - 1e-9),
                  reason: '${c.key} on $mode #${surface.toRadixString(16)}'
                      '(alpha=$alpha) 对比度 ${cr.toStringAsFixed(3)} < 4.5');
            }
          }
        }
      }
      // 反例自证：原始色直接当字（未调）确实不够 AA，矩阵不是恒真；
      // 特别是深卡叠浅色壁纸（#23232B）上 36/255 淡染的品红 / 橙。
      expect(_contrast(0xFFFF9F0A, 0xFFFFFFFF), lessThan(4.5));
      expect(_contrast(0xFF9AA0B4, 0xFFFFFFFF), lessThan(4.5));
      expect(_contrast(0xFF00B3A6, 0xFFFFFFFF), lessThan(4.5));
      expect(
          _contrast(
              0xFFD81B60, _compositeOver(0xFFD81B60, 0xFF23232B, 36)),
          lessThan(4.5),
          reason: '原始品红压在浅壁纸的深色卡上必须低于 AA —— 否则矩阵没鉴别力');
      // 月历页底暗端 #F2F4F9：按卡片最坏底 #F5F5F5 选出的 ink 在页底上也会跌破 4.5
      // （复审阻塞反例），证明 page 端点必须单独进矩阵。
      final primary = AppColors.primary.toARGB32();
      final cardChosen = _inkFor(primary, 0xFFF5F5F5, 36);
      expect(
          _contrast(cardChosen, _compositeOver(primary, 0xFFF2F4F9, 36)),
          lessThan(4.5),
          reason: '卡片底选出的 ink 在页底暗端应跌破 AA，否则页底端点没进矩阵');
      // 原始橙压在浅页底淡染上也 <4.5。
      expect(
          _contrast(0xFFF08800, _compositeOver(0xFFF08800, 0xFFF2F4F9, 36)),
          lessThan(4.5));
      // 色相保留：调整后的橙仍偏暖（R > B），不是被换成纯黑/纯白。
      final orangeInk = _inkFor(0xFFF08800, codeSurface['card-light']!, 0);
      expect((orangeInk >> 16) & 0xFF, greaterThan(orangeInk & 0xFF));
    });

    test('Kotlin tintInkFor 与 AppTokens.inkFor 同式；今日卡三处 + 今天按钮接入，班组胶囊保持 muted', () {
      final kt = _kt();
      // 常量与算式。
      expect(kt.contains('internal const val TINT_INK_TARGET = 4.5'), true);
      expect(kt.contains('internal const val TINT_FILL_ALPHA = 36'), true);
      expect(kt.contains('internal const val CARD_SURFACE_LIGHT = 0xFFF5F5F5.toInt()'), true);
      expect(kt.contains('internal const val CARD_SURFACE_DARK = 0xFF23232B.toInt()'), true);
      expect(kt.contains('internal const val PAGE_SURFACE_LIGHT = 0xFFF2F4F9.toInt()'), true);
      expect(kt.contains('internal const val PAGE_SURFACE_DARK = 0xFF15151B.toInt()'), true);
      // 页底实际颜色与 widget_page_* 渐变端点对账（防止常量与资源分岔）。
      final pageLight = _read('android/app/src/main/res/drawable/widget_page_light.xml');
      expect(pageLight.contains('startColor="#FFF5F6FA"') &&
          pageLight.contains('endColor="#FFF2F4F9"'), true,
          reason: 'widget_page_light 渐变端点变了，PAGE_SURFACE_LIGHT 要跟着取最暗端');
      final pageDark = _read('android/app/src/main/res/drawable/widget_page_dark.xml');
      expect(pageDark.contains('startColor="#FF0B0B10"') &&
          pageDark.contains('endColor="#FF15151B"'), true,
          reason: 'widget_page_dark 渐变端点变了，PAGE_SURFACE_DARK 要跟着取最亮端');
      expect(kt.contains('return (f * alpha + b * (255 - alpha)) / 255'), true,
          reason: 'compositeOver 与 Dart 镜像 / App alphaBlend 同式');
      expect(kt.contains('var t = 0.08'), true);
      expect(kt.contains('t < 0.72 - 1e-9'), true);
      expect(kt.contains('t += 0.04'), true);
      expect(kt.contains('kotlin.math.floor(av + (bv - av) * t + 0.5).toInt()'), true,
          reason: 'lerpArgb 用显式 floor(+0.5)，与 Dart 镜像逐位一致');
      expect(kt.contains('contrastRatio(color, bg) >= TINT_INK_TARGET'), true);

      // 三处今日卡 accent/班次色文字 + 月历今天按钮。
      final today = kt.substring(
          kt.indexOf('private fun renderTodayCard('), kt.indexOf('private fun todayStandalone('));
      expect(today.contains('R.id.wg_tc_todo_text, tintInkFor(snap.accent, cardSurface)'), true);
      expect(today.contains('R.id.wg_tc_adj_text, tintInkFor(adjColor, cardSurface)'), true);
      expect(today.contains('R.id.wg_tc_user_note, tintInkFor(snap.accent, cardSurface, 0)'), true);
      final month = kt.substring(
          kt.indexOf('private fun monthCard('), kt.indexOf('private fun stripCellPx('));
      expect(month.contains('R.id.wg_m_today_text, tintInkFor(snap.accent, pageSurface)'), true,
          reason: '月历卡背景是页面底，今天胶囊字色必须按 PAGE_SURFACE 选 ink');
      expect(month.contains('cardSurface'), false,
          reason: '月历卡不得再用卡片底 cardSurface 选字色');
      expect(month.contains('val pageSurface = if (dark) PAGE_SURFACE_DARK else PAGE_SURFACE_LIGHT'),
          true);

      // 明确边界：今天徽章仍是实心主色 + onSolidInk；班组胶囊仍是 muted。
      expect(today.contains('R.id.wg_tc_today_text, onSolidInk(context, snap.accent)'), true,
          reason: '今天徽章保持实心主色 + onSolidInk，不换 tintInkFor');
      final crewBlock = today.substring(
          today.indexOf('R.id.wg_cc_text'), today.length);
      final crewTheme = crewBlock.substring(0, crewBlock.indexOf('v.addView'));
      expect(crewTheme.contains('themedColor(') && crewTheme.contains('mutedLight'),
          true,
          reason: '其他班组胶囊保持 muted（批次 5 只改今日卡三处 + 今天按钮）');
      expect(crewTheme.contains('tintInkFor'), false);
    });
  });

  group('批次 5 · 空态 / 占位态（P1-6）', () {
    test('空态两级层级：图标 18 + 标题 13 bold + 说明 11 两行，4×1 高 79 ≤ 87dp', () {
      final xml = _layout('empty');
      expect(_numAttr(xml, 'wg_e_icon', 'layout_width'), 18);
      expect(_numAttr(xml, 'wg_e_icon', 'layout_height'), 18);
      final title = _tagOf(xml, 'wg_e_title');
      expect(title.contains('layout_width="match_parent"'), true);
      expect(title.contains('android:textSize="13dp"'), true);
      expect(title.contains('android:textStyle="bold"'), true);
      expect(title.contains('android:maxLines="1"'), true);
      expect(title.contains('android:ellipsize="end"'), true);
      final hint = _tagOf(xml, 'wg_e_hint');
      expect(hint.contains('android:textSize="11dp"'), true);
      expect(hint.contains('android:maxLines="2"'), true);
      expect(hint.contains('android:ellipsize="end"'), true);
      final root = _tagOf(xml, 'wg_e_root');
      expect(root.contains('android:paddingTop="8dp"'), true);
      expect(root.contains('android:paddingBottom="8dp"'), true);
      expect(root.contains('android:paddingLeft="12dp"'), true);
      expect(root.contains('android:paddingRight="12dp"'), true);

      // 高度账（行盒按 1.2× 估，偏宽容）：16 + 18 + 2 + 13×1.2 + 1 + 2×(11×1.2) = 79.0。
      final h = 8 * 2 + 18 + 2 + 13 * 1.2 + 1 + 2 * (11 * 1.2);
      expect(h, closeTo(79.0, 0.01));
      expect(h, lessThanOrEqualTo(87.0), reason: '4×1 周条渲染高约 87dp，空态不能溢出');

      // 中英文案长度（按最窄 4 列卡可用宽 236dp：260−24 估）：
      const availW = 236.0;
      double estWidth(String s, double fontSize) {
        var w = 0.0;
        for (final r in s.runes) {
          w += r > 0x2E80 ? fontSize : fontSize * 0.58;
        }
        return w;
      }

      for (final isEn in [false, true]) {
        final old = L10n.locale;
        L10n.locale = isEn ? 'en' : 'zh';
        try {
          final t = L10n.widgetEmptyTitle;
          final hintText = L10n.widgetEmptyHint;
          expect(t.trim().isNotEmpty, true);
          expect(hintText.trim().isNotEmpty, true);
          expect(estWidth(t, 13), lessThanOrEqualTo(availW),
              reason: '空态标题在窄卡一行放不下：$t');
          expect(estWidth(hintText, 11), lessThanOrEqualTo(availW * 2),
              reason: '空态说明两行放不下：$hintText');
        } finally {
          L10n.locale = old;
        }
      }

      final kt = _kt();
      expect(kt.contains('val emptyTitle = snap.emptyTitle'), true);
      expect(kt.contains('if (emptyTitle.isEmpty())'), true);
      expect(kt.contains('R.id.wg_e_title, android.view.View.GONE'), true,
          reason: '旧快照没有 emptyTitle 时隐藏标题（退回只有提示）');
      expect(kt.contains('R.id.wg_e_title, android.view.View.VISIBLE'), true);
      expect(kt.contains('R.id.wg_e_hint, snap.emptyHint'), true);
      expect(kt.contains('setContentDescription(R.id.wg_e_root, emptyDesc)'), true);
    });

    test('占位态：4×1（compact）隐藏应用名，只留图标 + 提示；4×4/4×5 三行；均不溢出', () {
      final xml = _layout('placeholder');
      final root = _tagOf(xml, 'wg_ph_root');
      expect(root.contains('android:padding="5dp"'), true);
      expect(root.contains('@drawable/widget_card_light'), true);
      expect(_numAttr(xml, 'wg_ph_icon', 'layout_width'), 26);
      expect(_tagOf(xml, 'wg_ph_label').contains('android:maxLines="1"'), true);
      expect(_tagOf(xml, 'wg_ph_hint').contains('android:maxLines="1"'), true);
      expect(_tagOf(xml, 'wg_ph_hint').contains('@string/widget_placeholder_hint'), true);

      final kt = _kt();
      expect(kt.contains('val compact = variant == WidgetVariant.WEEK_STRIP'), true);
      expect(kt.contains('WidgetVariant.WORK'), false,
          reason: '4×2 WORK 枚举已随清理删除');
      expect(kt.contains('if (compact) {'), true);
      expect(kt.contains('R.id.wg_ph_label, android.view.View.GONE'), true,
          reason: '4×1 占位必须隐藏应用名，给提示留出高度');
      expect(kt.contains('R.id.wg_ph_label, android.view.View.VISIBLE'), true);
      expect(
        kt.contains('context.getString(R.string.widget_placeholder_hint)'),
        true,
        reason: '占位根节点 contentDescription 走本地化资源（Kotlin 不写文案）',
      );

      // 高度账：compact 隐藏 label 后 = 10 + 26 + 1 + 11×1.2 = 50.2 ≤ 78dp（4×1 典型高）。
      final compactH = 10 + 26 + 1 + 11 * 1.2;
      expect(compactH, lessThanOrEqualTo(78.0));
      // 非 compact 三行 = 10 + 26 + 3 + 11×1.2 + 1 + 11×1.2 = 66.4 ≤ 89dp
      // （今日卡 396 / 整月 498 都远高于此；拿 PPI 最小的 4×1 89dp 也放得下）。
      final fullH = 10 + 26 + 3 + 11 * 1.2 + 1 + 11 * 1.2;
      expect(fullH, lessThanOrEqualTo(89.0));

      // 中英文占位提示一行放得下（4×1 宽 351−10；窄 260−10=250dp 也够）。
      for (final isEn in [false, true]) {
        final old = L10n.locale;
        L10n.locale = isEn ? 'en' : 'zh';
        try {
          final w = isEn ? 'Open the app to sync' : '打开 App 同步排班';
          var est = 0.0;
          for (final r in w.runes) {
            est += r > 0x2E80 ? 11.0 : 11.0 * 0.58;
          }
          expect(est, lessThanOrEqualTo(250.0));
        } finally {
          L10n.locale = old;
        }
      }
    });
  });

  group('批次 5 · 无障碍 contentDescription（P2-1）', () {
    test('Dart 侧本地化模板齐全、含占位符，Kotlin 不写文案', () {
      final old = L10n.locale;
      try {
        for (final locale in ['zh', 'en']) {
          L10n.locale = locale;
          final templates = <String, String>{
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
          for (final e in templates.entries) {
            expect(e.value.trim().isNotEmpty, true,
                reason: 'a11y 模板 ${e.key} 在 $locale 下为空');
          }
          expect(templates['weekCol']!.contains('{weekday}'), true);
          expect(templates['weekCol']!.contains('{date}'), true);
          expect(templates['weekCol']!.contains('{shift}'), true);
          expect(templates['todayCard']!.contains('{date}'), true);
          expect(templates['todayCard']!.contains('{shift}'), true);
          expect(templates['monthCell']!.contains('{date}'), true);
          expect(templates['monthCell']!.contains('{shift}'), true);
          expect(templates['monthTitle']!.contains('{title}'), true);
          // 中英模板确实不同（本地化生效，不是一份占位文案）。
          if (locale == 'en') {
            expect(templates['monthPrev'], 'Previous month');
            expect(templates['monthNext'], 'Next month');
            expect(templates['monthToday'], 'Back to this month');
          } else {
            expect(templates['monthPrev'], '上个月');
            expect(templates['monthToday'], '回到本月');
          }
        }
      } finally {
        L10n.locale = old;
      }

      // 快照字段名与 WidgetStore 解析。
      final snap = _read('lib/features/widget/widget_snapshot.dart');
      for (final key in [
        'openApp',
        'weekRoot',
        'weekCol',
        'todayCard',
        'monthRoot',
        'monthCell',
        'monthPrev',
        'monthNext',
        'monthToday',
        'monthTitle',
      ]) {
        expect(snap.contains("'$key': L10n.widgetA11y"), true,
            reason: 'widget_snapshot.dart 的 a11y.$key 没接 L10n 模板');
      }
      expect(snap.contains("'emptyTitle': L10n.widgetEmptyTitle"), true);

      final store = _store();
      expect(store.contains('o.optJSONObject("a11y") ?: JSONObject()'), true,
          reason: 'a11y 是可选字段：旧快照缺省时必须回退空对象而不是崩');
      expect(store.contains('if (o.isNull("emptyTitle")) "" else o.optString("emptyTitle", "")'),
          true,
          reason: 'emptyTitle 需 isNull 兜底（防字面 "null"）');
      expect(
        RegExp(r'data class A11y\([\s\S]*?val monthTitle: String = ""')
            .hasMatch(store),
        true,
        reason: 'A11y 各字段默认空串（旧快照安全回退）',
      );
    });

    test('渲染侧：三卡根、周条七列、月历日格、翻月箭头与今天按钮都设 contentDescription；API 26 可用', () {
      final kt = _kt();
      // 根节点。
      expect(kt.contains('setContentDescription(R.id.wg_ws_root, weekRootDesc)'), true);
      expect(RegExp(r'setContentDescription\(\s*R\.id\.wg_ts_root,').hasMatch(kt), true);
      expect(kt.contains('setContentDescription(R.id.wg_m_root, monthRootDesc)'), true);
      expect(kt.contains('setContentDescription(R.id.wg_e_root, emptyDesc)'), true);
      expect(RegExp(r'setContentDescription\(\s*R\.id\.wg_ph_root,').hasMatch(kt), true);

      // 周条七列。
      final week = kt.substring(
          kt.indexOf('private fun weekStrip('), kt.indexOf('internal fun monthCovered('));
      expect(RegExp(r'a11yFill\(\s*snap\.a11y\.weekCol,').hasMatch(week), true);
      expect(week.contains('setContentDescription(columns[col], colDesc)'), true,
          reason: '周条每一列都要有语义（七个可点列）');
      expect(week.contains('"weekday" to weekdayText'), true);
      expect(week.contains('"date" to d.dateShort'), true);
      expect(week.contains('"shift" to colShiftTitle'), true);

      // 月历 42 格与标题行控件。
      final month = kt.substring(
          kt.indexOf('private fun monthCard('), kt.indexOf('private fun stripCellPx('));
      expect(
        RegExp(r'setContentDescription\(\s*slotIds\[slot\],\s*a11yFill\(\s*'
                r'snap\.a11y\.monthCell,')
            .hasMatch(month),
        true,
        reason: '月历每个可见格都要有语义（模板 + 日期/班次填充）',
      );
      expect(month.contains('R.id.wg_m_prev, snap.a11y.monthPrev'), true);
      expect(month.contains('R.id.wg_m_next, snap.a11y.monthNext'), true);
      expect(month.contains('R.id.wg_m_today, snap.a11y.monthToday'), true);
      expect(month.contains('a11yFill(snap.a11y.monthTitle, titleText'), true);

      // 今日卡。
      expect(
        RegExp(r'setContentDescription\(\s*R\.id\.wg_ts_root,\s*a11yFill\(\s*'
                r'snap\.a11y\.todayCard,\s*"\$\{d0\.dateShort\} \$shift0"')
            .hasMatch(kt),
        true,
      );

      // a11yFill：空模板回退、逐个替换 {key}；不是中文字面量。
      expect(kt.contains('var out = template.ifEmpty { fallback }'), true);
      expect(kt.contains(r'out = out.replace("{$k}", v)'), true);
      final fill = kt.substring(
          kt.indexOf('internal fun a11yFill('),
          kt.indexOf('internal fun a11yFill(') + 400);
      expect(RegExp(r'[\u4e00-\u9fff]').hasMatch(fill), false,
          reason: 'a11yFill 的 fallback 拼接不许出现中文');

      // setContentDescription 是 View 的 API 1 方法，RemoteViews 自 API 1 支持，
      // API 26 可用；不需要任何 @RequiresApi / SDK_INT 分支。
      expect(RegExp(r'@RequiresApi').hasMatch(kt), false);
      expect(
        RegExp(r'SDK_INT[\s\S]{0,200}setContentDescription').hasMatch(kt),
        false,
        reason: 'setContentDescription 无需按 SDK 分档',
      );
      // 来源全部是快照字段（snap.a11y.*），原生没有硬编码可见文案。
      expect(RegExp(r'setContentDescription\([^;\n]*"[^"\n]+"').hasMatch(kt), false,
          reason: 'setContentDescription 不应塞字面量文案，只走 snap.a11y / 资源 / 字段拼串');
    });
  });

  group('批次 5 · 命名与旧快照兼容', () {
    test('今日卡「本月班次」与工作块「本月工时」区分；App 侧 monthTally 不动', () {
      final old = L10n.locale;
      try {
        L10n.locale = 'zh';
        expect(L10n.widgetMonthTally, '本月班次');
        expect(L10n.widgetWorkHoursLabel, '本月工时');
        expect(L10n.widgetMonthTally == L10n.monthTally, false);
        L10n.locale = 'en';
        expect(L10n.widgetMonthTally, 'Shifts this month');
        expect(L10n.widgetWorkHoursLabel, 'Hours this month');
      } finally {
        L10n.locale = old;
      }
      final snap = _read('lib/features/widget/widget_snapshot.dart');
      // 桌面口径（_widgetMonthTallyFor）用 widgetMonthTally；App 口径 monthTallyFor 不变。
      final fnStart = snap.indexOf('String? _widgetMonthTallyFor(');
      expect(fnStart, greaterThanOrEqualTo(0));
      final fn = snap.substring(fnStart);
      expect(fn.contains('L10n.widgetMonthTally'), true);
      expect(fn.contains('L10n.monthTally'), false);
      // 共享的 App 口径（day_summary.dart 的 monthTallyFor）保持「本月」。
      final shared = _read('lib/domain/day_summary.dart');
      expect(shared.contains('L10n.monthTally'), true,
          reason: 'App 日历信息卡的月统计保持原口径');
      expect(shared.contains('L10n.widgetMonthTally'), false);
      // 工作块标签「本月工时」仍来自快照 workCard 字段，不被改名波及。
      expect(snap.contains('L10n.widgetWorkHoursLabel'), true);
    });

    test('旧快照兼容：a11y / emptyTitle 缺席时原生不崩、不显示字面 null、退回最简拼串', () {
      final store = _store();
      // 新字段都走可选解析 + 默认值。
      expect(store.contains('val emptyTitle: String'), true);
      expect(store.contains('val a11y: A11y'), true);
      expect(store.contains('val a11y = A11y('), true);
      expect(store.contains('o.optJSONObject("a11y") ?: JSONObject()'), true);
      expect(store.contains('if (o.isNull("emptyTitle")) "" else o.optString("emptyTitle", "")'),
          true);
      // 解析 a11y 子字段对 null 安全（optString 空串 + isNull 判）。
      final aBlock = store.substring(
          store.indexOf('val a11y = A11y('), store.indexOf('val a11y = A11y(') + 900);
      for (final k in [
        'openApp',
        'weekRoot',
        'weekCol',
        'todayCard',
        'monthRoot',
        'monthCell',
        'monthPrev',
        'monthNext',
        'monthToday',
        'monthTitle',
      ]) {
        expect(aBlock.contains('$k = optA11y("$k")'), true, reason: 'A11y 解析缺 $k');
      }
      expect(RegExp(r'isNull\("').hasMatch(aBlock), true,
          reason: 'a11y 子字段也要防 JSON null → 字面 "null"');

      final kt = _kt();
      // 模板为空时的回退：根节点退回 openApp；仍为空就跳过 setContentDescription。
      expect(kt.contains('snap.a11y.weekRoot.ifEmpty { snap.a11y.openApp }'), true);
      expect(kt.contains('snap.a11y.monthRoot.ifEmpty { snap.a11y.openApp }'), true);
      expect(kt.contains('if (weekRootDesc.isNotEmpty())'), true);
      expect(kt.contains('if (monthRootDesc.isNotEmpty())'), true);
      // 月历格 / 周条列 / 标题的 fallback 都是「日期 + 班次」拼串，不是中文。
      expect(kt.contains(r'"$weekdayText ${d.dateShort} $colShiftTitle"'), true);
      expect(RegExp(r'a11yFill\(\s*snap\.a11y\.monthCell,\s*"\$\{d\.dateShort\}').hasMatch(kt), true);
      // 契约版本仍 v2（Dart 侧）。
      final snap = _read('lib/features/widget/widget_snapshot.dart');
      expect(snap.contains('const int kWidgetSnapshotVersion = 2;'), true);
      expect(snap.contains('kWidgetSnapshotVersion = 3'), false);
    });
  });
}
