// app/test/widget_badge_width_test.dart
//
// 今日卡三个固定宽徽章（今天 / N 项待办 / 已调班）在**系统字号上限 1.2**下
// 最坏英文文案是否放得下（批次 3 审查 nit）。
//
// 徽章盒子宽写死在 widget_today_card.xml（52 / 84 / 96dp，RemoteViews 量不到
// 文字宽度）；文字 11dp × 缩放 s（受控跟随系统字号 ≤ 1.2）。用仓库内 Roboto
// 真实字体量「Today / 2 to-dos / Shift changed」在最坏字号 13.2dp 下的宽度，
// 要求 文字宽 + 8dp 边距 ≤ 盒子宽（居中渲染；超出就会被 ellipsize 裁掉）。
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

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final bytes = await File('test/fonts/roboto-regular.ttf').readAsBytes();
    final loader = FontLoader('Roboto')
      ..addFont(Future.value(ByteData.sublistView(bytes)));
    await loader.load();
  });

  testWidgets('英文徽章在 11dp×1.2 下放得进固定盒宽（含 8dp 边距余量）', (tester) async {
    final xml = _stripXmlComments(
        File('android/app/src/main/res/layout/widget_today_card.xml')
            .readAsStringSync());
    final cases = [
      ('wg_tc_today_wrap', 'Today'),
      ('wg_tc_todo_wrap', '2 to-dos'),
      ('wg_tc_adj_wrap', 'Shift changed'),
    ];
    for (final (id, text) in cases) {
      final box = _boxWidth(xml, id);
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: const TextStyle(
            fontFamily: 'Roboto',
            fontSize: 11 * 1.2,
            fontWeight: FontWeight.w400,
            letterSpacing: 0,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      final w = painter.width;
      // 自证量到的是真字体而不是方块字：shift changed 明显比 11dp 单字宽。
      expect(w, greaterThan(20), reason: '字体没加载成功，量到的是占位字宽');
      expect(w + 8, lessThanOrEqualTo(box),
          reason: '「$text」在 13.2dp 下宽 ${w.toStringAsFixed(2)}dp + 8dp 边距 '
              '= ${(w + 8).toStringAsFixed(2)}dp > 徽章盒 ${box}dp —— 会被省略裁字');
      // 记录原始量测（与 docs/decisions/widget.md 的数一致）
      // ignore: avoid_print
      print('badge "$text" 13.2dp width=${w.toStringAsFixed(2)}dp box=${box}dp');
    }
    // 自证判据有鉴别力：把上限放到 11dp 也不会超过盒子；若把文案换成 20 字则会超。
    final longPainter = TextPainter(
      text: const TextSpan(
        text: 'Shift changed twice',
        style: TextStyle(fontFamily: 'Roboto', fontSize: 11 * 1.2),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    expect(longPainter.width + 8, greaterThan(96),
        reason: '判据太松：更长文案都量不出超出，测不出裁字');
  });
}
