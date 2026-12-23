// app/test/widget_badge_width_test.dart
//
// 今日卡固定宽徽章（今天 / N 项待办 / 已调班）与日期文字在**系统字号上限 1.2**
// 下最坏文案是否放得下（批次 3 审查阻塞与 nit）。
//
// 徽章盒子宽写死在 widget_today_card.xml（52 / 84 / 96dp，RemoteViews 量不到
// 文字宽度）；文字 11dp × 缩放 s（受控跟随系统字号 ≤ 1.2）。用仓库内 Roboto
// 真实字体量「Today / 2 todos / Shift changed」在最坏字号 13.2dp 下的宽度，
// 要求 文字宽 + 8dp 边距 ≤ 盒子宽（居中渲染；超出就会被 ellipsize 裁掉）。
//
// 日期文字用仓库内 NotoSansSC-Regular.otf（中）与 Roboto（英）量「M月d日」/
// 「MMM d」全月日组合 22dp 最宽值，核对 `WidgetRenderer.TODAY_DATE_TEXT_W` 的预算
// 是否覆盖真实字宽（Android 上粗体为系统合成/系统字体，另留安全余量）。
import 'dart:io';

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

String _stripXmlComments(String s) => s.replaceAllMapped(
      RegExp(r'<!--.*?-->', dotAll: true),
      (m) => m.group(0)!.replaceAll(RegExp(r'[^\n]'), ' '),
    );

double _boxWidth(String xml, String id) {
  final i = xml.indexOf('@+id/$id"');
  expect(i, greaterThanOrEqualTo(0), reason: '布局里没有 $id');
  final block = xml.substring(i, xml.indexOf('>', i));
  final m = RegExp(r'android:layout_width="([0-9.]+)dp"').firstMatch(block);
  expect(m, isNotNull, reason: '$id 没有固定 dp 宽度');
  return double.parse(m!.group(1)!);
}

double _textWidth(String text, String family, double size) {
  final painter = TextPainter(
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
  return painter.width;
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final roboto =
        await File('test/fonts/roboto-regular.ttf').readAsBytes();
    final noto =
        await File('test/fonts/NotoSansSC-Regular.otf').readAsBytes();
    final loader = FontLoader('Roboto')
      ..addFont(Future.value(ByteData.sublistView(roboto)));
    await loader.load();
    final loaderZh = FontLoader('NotoSansSC')
      ..addFont(Future.value(ByteData.sublistView(noto)));
    await loaderZh.load();
  });

  testWidgets('英文徽章在 11dp×1.2 下放得进固定盒宽（含 8dp 边距余量）', (tester) async {
    final xml = _stripXmlComments(
        File('android/app/src/main/res/layout/widget_today_card.xml')
            .readAsStringSync());
    final cases = [
      ('wg_tc_today_wrap', 'Today'),
      ('wg_tc_todo_wrap', '2 todos'),
      ('wg_tc_adj_wrap', 'Shift changed'),
    ];
    for (final (id, text) in cases) {
      final box = _boxWidth(xml, id);
      final w = _textWidth(text, 'Roboto', 11 * 1.2);
      // 自证量到的是真字体而不是方块字：shift changed 明显比 11dp 单字宽。
      expect(w, greaterThan(20), reason: '字体没加载成功，量到的是占位字宽');
      expect(w + 8, lessThanOrEqualTo(box),
          reason: '「$text」在 13.2dp 下宽 ${w.toStringAsFixed(2)}dp + 8dp 边距 '
              '= ${(w + 8).toStringAsFixed(2)}dp > 徽章盒 ${box}dp —— 会被省略裁字');
      // 记录原始量测（与 docs/decisions/widget.md 的数一致）
      // ignore: avoid_print
      print('badge "$text" 13.2dp width=${w.toStringAsFixed(2)}dp box=${box}dp');
    }
    // 自证判据有鉴别力：若把文案换成 20 字则会超。
    final longW = _textWidth('Shift changed twice', 'Roboto', 11 * 1.2);
    expect(longW + 8, greaterThan(96),
        reason: '判据太松：更长文案都量不出超出，测不出裁字');
  });

  testWidgets('日期文字 22dp 最坏字宽 ≤ TODAY_DATE_TEXT_W（含合成粗体余量）', (tester) async {
    final src = File(
            'android/app/src/main/kotlin/com/daoban/shiftassistantpro/WidgetRenderer.kt')
        .readAsStringSync();
    final m = RegExp(r'TODAY_DATE_TEXT_W\s*=\s*([0-9.]+)f').firstMatch(src);
    expect(m, isNotNull, reason: 'WidgetRenderer.kt 里没有 TODAY_DATE_TEXT_W');
    final budget = double.parse(m!.group(1)!);

    // 中文「M月d日」全 12×31 组合（L10n.monthDay 的实际格式）。
    var maxZh = 0.0;
    var worstZh = '';
    for (var mo = 1; mo <= 12; mo++) {
      for (var d = 1; d <= 31; d++) {
        final text = '$mo月$d日';
        final w = _textWidth(text, 'NotoSansSC', 22);
        if (w > maxZh) {
          maxZh = w;
          worstZh = text;
        }
      }
    }
    // 英文「MMM d」（L10n.monthDay 的实际格式，intl en 缩写）。
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    var maxEn = 0.0;
    var worstEn = '';
    for (final mo in months) {
      for (var d = 1; d <= 31; d++) {
        final text = '$mo $d';
        final w = _textWidth(text, 'Roboto', 22);
        if (w > maxEn) {
          maxEn = w;
          worstEn = text;
        }
      }
    }
    // ignore: avoid_print
    print('date zh worst "$worstZh" 22dp regular=${maxZh.toStringAsFixed(2)}dp; '
        'en worst "$worstEn" regular=${maxEn.toStringAsFixed(2)}dp; '
        'budget=${budget}dp');
    // 自证量到真字体：中文日期明显宽于 22dp 单字（22dp 汉字约 22dp，4 数字+2 汉字 > 60dp）。
    expect(maxZh, greaterThan(60), reason: '中文字体没加载成功');
    expect(maxEn, greaterThan(40), reason: '英文字体没加载成功');
    // 预算必须覆盖常规字重最宽值 + 合成粗体余量（×1.06 约 +6%，再 +2dp）；料不到粗体就留保守比例。
    final need = [maxZh, maxEn].reduce((a, b) => a > b ? a : b) * 1.06 + 2;
    expect(budget, greaterThanOrEqualTo(need),
        reason: 'TODAY_DATE_TEXT_W=$budget 小于最坏字宽×1.06+2=$need —— 日期会溢出/被省略');
  });
}
