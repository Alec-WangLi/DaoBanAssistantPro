// app/test/christmas_ornament_scope_guard_test.dart
//
// 守门：**圣诞小挂件（`SeasonalOrnament`）只许出现在定义处与下面 [_allowed]
// 列的具名宿主**（弹窗 / 底部弹层 / 日历年月胶囊与信息卡 / 底栏 / 三个主页面）。
//
// 为什么要守：挂件是装饰，只该叠在「外壳 / 页面留白」上。搬到列表行、日格、
// 响铃页就会重演 v0.10.2「往列表行加光 → 用户报边缘丑」那条；而且只有关档零节点
// （宿主判 `christmasPalette == null` 不插入）才保得住中性档逐像素不变。
//
// v0.14.31：新增三页的页头角簇 / 页顶雪檐 / 空态花环 / 待办 FAB 圣诞帽 / 闹钟
// 金铃（闹钟、待办、我的三个页面文件）；`SeasonalPageEave` 与全部画法都在
// `seasonal_ornament*.dart` 里，不另占宿主。
//
// 规则跑在剥过壳的副本上（`support/source_scan.dart`）：注释里提一句不算。
// 两条断言：① 名单之外没有引用；② 常驻自证 —— 不豁免时命中的恰好是名单那几处
// （少一个 = 扫描 / 匹配 / 剥壳坏了；多一个 = 真有人往名单外搬了）。
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'support/source_scan.dart';

/// 允许出现 `SeasonalOrnament` 的文件（按字典序）。
const List<String> _allowed = <String>[
  'lib/core/widgets/glass_dialog.dart', // 弹窗右上角（冬青霜果）
  'lib/core/widgets/glass_sheet_panel.dart', // 底部弹层（松枝金铃）
  'lib/core/widgets/seasonal_ornament.dart', // 定义处（含 SeasonalPageEave）
  'lib/features/alarm/alarm_screen.dart', // v0.14.31 页顶雪檐 / 标题角簇 / 金铃 / 空态花环
  'lib/features/calendar/calendar_screen.dart', // 年月胶囊（单行档）+ 信息卡环带
  'lib/features/home/glass_nav_bar.dart', // 底栏胶囊（松枝金铃 + 雪帽）
  'lib/features/profile/profile_screen.dart', // v0.14.31 页顶雪檐 / 标题角簇 / 外观卡环带
  'lib/features/schedule/schedule_screen.dart', // v0.14.31 页顶雪檐 / 胶囊雪帽 / 空态花环 / FAB 圣诞帽
];

const String _needle = 'SeasonalOrnament';

List<String> _readers() {
  final List<String> hits = <String>[];
  for (final FileSystemEntity entity
      in Directory('lib').listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.dart')) continue;
    final String path = entity.path.replaceAll(r'\', '/');
    if (blankNonCode(entity.readAsStringSync()).contains(_needle)) {
      hits.add(path);
    }
  }
  hits.sort();
  return hits;
}

void main() {
  test('挂件只允许出现在定义处与名单里的具名宿主', () {
    final List<String> offenders =
        _readers().where((String p) => !_allowed.contains(p)).toList();
    expect(
      offenders,
      isEmpty,
      reason: '这些文件引用了 $_needle，但挂件只许挂在具名外壳上：\n'
          '  ${offenders.join('\n  ')}\n'
          '要加新落点先想清楚这一处有没有「外壳」可挂，并同步改名单与'
          'docs/decisions/ui-rules.md（D16 具名豁免）。',
    );
  });

  test('守门自证：不豁免时命中的恰好是名单里那几处', () {
    expect(
      _readers(),
      _allowed,
      reason: '去掉豁免后应恰好命中名单：少命中 = 扫描 / 匹配 / 剥壳坏了；'
          '多命中 = 有文件在名单外引用了挂件（上一条也该同时红）。',
    );
  });
}
