// app/test/help_copy_accuracy_test.dart
//
// 帮助 / 入口文案与真实界面一致：入口走错路、术语不对，都比漏翻更难发现
// （用户照着说明找不到按钮，不会报错）。
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/features/profile/help_content.dart';

List<HelpFaqItem> _allItems() =>
    [for (final g in helpFaqGroups) for (final s in g.sections) ...s.items];

HelpFaqItem _itemByQuestion(String zhPart) =>
    _allItems().firstWhere((it) => it.question.zh.contains(zhPart));

void main() {
  tearDown(() => L10n.locale = 'zh');

  test('日历帮助：顶栏按钮指向「统计」，不再是「排班时段」总览', () {
    L10n.locale = 'zh';
    final zh = L10n.guideCalDesc.join('\n');
    L10n.locale = 'en';
    final en = L10n.guideCalDesc.join('\n');
    expect(zh, contains('统计'));
    expect(zh, isNot(contains('顶栏那颗按钮点开是「排班时段」')));
    expect(en.toLowerCase(), contains('statistics'));
    expect(en, isNot(contains('schedule-timeline overview')));
  });

  test('日历帮助英文：调休上班日的短标签是 W，不是「班」', () {
    L10n.locale = 'en';
    final en = L10n.guideCalDesc.join('\n');
    expect(en, contains('"W"'));
    expect(en.contains('"班"'), isFalse,
        reason: '英文帮助里不该再写中文标签');
  });

  test('调整班次帮助：恢复轮转在面板底部，不在最上面，且写明只恢复班次、备注保留', () {
    final item = _itemByQuestion('改错了想改回去');
    expect(item.answer.zh, contains('最下面'));
    expect(item.answer.zh, isNot(contains('最上面')));
    expect(item.answer.zh, contains('备注'));
    expect(item.answer.zh, contains('保留'));
    expect(item.answer.en.toLowerCase(), contains('bottom'));
    expect(item.answer.en.toLowerCase(), isNot(contains('at the top')));
    expect(item.answer.en.toLowerCase(), contains('keeps the note'));
  });

  test('查看日志的帮助文案：入口是「我的 → 关于倒班助手Pro → 查看日志」', () {
    final item = _itemByQuestion('闹钟偶尔有一两次不响');
    expect(item.answer.zh, contains('我的 → 关于倒班助手Pro → 查看日志'));
    expect(item.answer.en, contains('Me → About Shift Assistant Pro → View log'));
  });

  test('界面术语统一为「支持者功能」（英文 Supporter features 不变）', () {
    L10n.locale = 'zh';
    expect(L10n.supporterFeaturesTitle, '支持者功能');
    L10n.locale = 'en';
    expect(L10n.supporterFeaturesTitle, 'Supporter features');
  });

  test('CONTRIBUTING 的诊断包入口写成「我的 → 关于倒班助手Pro → 查看日志」', () {
    final text = File('../CONTRIBUTING.md').readAsStringSync();
    expect(text, contains('我的 → 关于倒班助手Pro → 查看日志'));
    expect(text.contains('我的 → 查看日志'), isFalse);
  });
}
