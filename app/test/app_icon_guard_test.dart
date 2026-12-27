// app/test/app_icon_guard_test.dart
//
// 图标守门（D18，批次 3 落地）：
//   1. 界面层禁 `Icons.`（白名单仅 `lib/core/app_icons.dart`）；禁 `_outline` / `_rounded` 禁词；
//   2. 禁 `fill:` / `weight:` / `grade:` / `opticalSize:`（只扫 Icon / AppIcon / IconButton /
//      IconThemeData 调用的直接参数，避免误伤 CustomPainter 的 `fill:`）；
//   3. `IconButton(` 必须带 `tooltip:` 或外层 `Semantics(`（同行或紧邻上一行）；
//   4. `AppIcons` 全部 `static const IconData`、角色名唯一、一个码点只对一个角色；
//   5. 禁其它图标包 import 与自定义 `IconData(`（app_icons.dart 白名单）；
//   6. 图标种数 / 文件数基线只减不增（种数 ≤ 138、出现 `Icons.` 的文件数 == 1）；
//   7. Icon+Text 同 Row 间隙只许 `gapIconText` / `gapIconTextLg`（`spaceXs` 存量 = 计数棘轮，
//      盲区：只认「Icon → SizedBox(width:) → Text」三行相邻的写法）；禁裸 `GestureDetector`
//      直接包 `Icon`（计数 0）。
// 规则跑在剥壳副本上（`support/source_scan.dart`），豁免标记 `// icon-guard-ignore: <理由>`
// 需回到原始源码查。
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'support/source_scan.dart';

const List<String> _scanDirs = <String>[
  'lib/features',
  'lib/core/widgets',
  'lib/core/glass',
  'lib/core/theme',
];

const String _iconsFile = 'lib/core/app_icons.dart';

/// 图标种数 / 出现 `Icons.` 的文件数基线（2026-12-28 批次 3 迁移后实测）。只减不增。
const int kIconNameBaseline = 138;
const int kIconsFileBaseline = 1;

/// Icon+Text 间隙里 `spaceXs` 的存量（棘轮，只减不增；盲区见文件头）。
/// 2026-12-28 批次 3 实测 4 处（改间距属观感变化，本批不动，留批次 4）。
const int kIconTextSpaceXsBaseline = 4;

/// 其它图标包（deny-list，按 import 行扫原始源码 —— 包名在字符串字面量里，剥壳会清掉）。
const List<String> _otherIconPackages = <String>[
  'cupertino_icons',
  'material_symbols_icons',
  'flutter_iconpicker',
  'icons_plus',
  'font_awesome_flutter',
  'line_icons',
  'eva_icons',
  'flutter_feather_icons',
];

final RegExp _iconsRe = RegExp(r'\bIcons\.[A-Za-z0-9_]+');
final RegExp _forbiddenNameRe = RegExp(r'\b\w+_(?:outline|rounded)\b');
final RegExp _iconDataCtorRe = RegExp(r'\bIconData\s*\(');
final RegExp _callHeadRe = RegExp(r'\b(Icon|AppIcon|IconButton|IconThemeData)\(');
final RegExp _axisRe = RegExp(r'(?<![\w.])(fill|weight|grade|opticalSize)\s*:');
final RegExp _tooltipRe = RegExp(r'(?<![\w.])tooltip\s*:');
final RegExp _ignoreStrict = RegExp(r'//\s*icon-guard-ignore:\s*(\S.*?)\s*$');

/// 取 `open` 处 `(` 起配平的一整段参数（含括号）。
String _balanced(String src, int open) {
  var depth = 0;
  for (var i = open; i < src.length; i++) {
    final c = src[i];
    if (c == '(') depth++;
    if (c == ')') {
      depth--;
      if (depth == 0) return src.substring(open, i + 1);
    }
  }
  return src.substring(open);
}

/// 参数里深度 1 的片段（去掉嵌套调用内部，避免 `Icon(...)` 里嵌的别的 `fill:` 误报）。
String _depth1(String args) {
  final out = StringBuffer();
  var depth = 0;
  for (var i = 0; i < args.length; i++) {
    final c = args[i];
    if (c == '(') depth++;
    if (depth == 1) out.write(c);
    if (c == ')') depth--;
  }
  return out.toString();
}

/// 扫一段源码（剥壳后），返回违规行描述列表。
List<String> scanIcons(String path, String raw, {bool isIconsFile = false}) {
  final code = blankNonCode(raw);
  final rawLines = raw.split('\n');
  final codeLines = code.split('\n');
  final violations = <String>[];
  final lines = rawLines;
  final codeLinesCount = codeLines.length;

  void report(int line, String what) {
    for (final i in <int>[line - 1, line - 2]) {
      if (i < 0 || i >= rawLines.length) continue;
      if (_ignoreStrict.hasMatch(rawLines[i])) return;
    }
    violations.add('$path:$line  $what\n      ${rawLines[line - 1].trim()}');
  }

  // 1. Icons. 只许在 app_icons.dart；禁词 _outline / _rounded。
  if (!isIconsFile) {
    for (var i = 0; i < codeLinesCount; i++) {
      for (final m in _iconsRe.allMatches(codeLines[i])) {
        report(i + 1, '产品层出现 ${m.group(0)}（改用 AppIcons.<角色>）');
      }
    }
  }
  for (var i = 0; i < codeLinesCount; i++) {
    for (final m in _forbiddenNameRe.allMatches(codeLines[i])) {
      report(i + 1, '禁词图标名 ${m.group(0)}（用 _outlined 一代）');
    }
  }

  // 2. 四轴参数：只扫 Icon / AppIcon / IconButton / IconThemeData 的直接参数。
  for (final head in _callHeadRe.allMatches(code)) {
    final args = _balanced(code, head.end - 1);
    final line = '\n'.allMatches(code.substring(0, head.start)).length + 1;
    final direct = _depth1(args);
    for (final m in _axisRe.allMatches(direct)) {
      report(line, '图标四轴参数 ${m.group(0)}（D18 禁止）');
    }
    // 3. IconButton 必须带 tooltip: 或外层 Semantics(。
    if (head.group(1) == 'IconButton') {
      if (!_tooltipRe.hasMatch(direct)) {
        var sem = false;
        for (final j in <int>[line - 4, line - 3, line - 2]) {
          if (j >= 0 && j < lines.length && lines[j].contains('Semantics(')) {
            sem = true;
          }
        }
        if (!sem) report(line, 'IconButton 没有 tooltip:（或外层 Semantics）');
      }
    }
  }

  // 5. 自定义 IconData( 只许在 app_icons.dart。
  if (!isIconsFile) {
    for (final m in _iconDataCtorRe.allMatches(code)) {
      final line = '\n'.allMatches(code.substring(0, m.start)).length + 1;
      report(line, '自定义 IconData(（只许在 app_icons.dart）');
    }
  }

  // 7. Icon+Text 间隙棘轮 + 裸 GestureDetector 包 Icon。
  for (var i = 0; i < codeLinesCount; i++) {
    final l = codeLines[i];
    final sized = RegExp(r'SizedBox\(\s*width:\s*([^),]+)\)').firstMatch(l);
    if (sized != null) {
      final back = i >= 1 ? codeLines[i - 1] : '';
      final back2 = i >= 2 ? codeLines[i - 2] : '';
      final fwd = i + 1 < codeLinesCount ? codeLines[i + 1] : '';
      final fwd2 = i + 2 < codeLinesCount ? codeLines[i + 2] : '';
      final iconBefore = RegExp(r'\b(?:App)?Icon\(').hasMatch(back) ||
          RegExp(r'\b(?:App)?Icon\(').hasMatch(back2);
      final textAfter =
          RegExp(r'\bText\(').hasMatch(fwd) || RegExp(r'\bText\(').hasMatch(fwd2);
      if (iconBefore && textAfter) {
        final w = sized.group(1)!.trim();
        if (w != 'AppTokens.gapIconText' &&
            w != 'AppTokens.gapIconTextLg' &&
            w != 'AppTokens.spaceXs') {
          report(i + 1, 'Icon+Text 间隙 $w（只许 gapIconText / gapIconTextLg）');
        }
      }
    }
    final gd = RegExp(r'GestureDetector\(\s*(?:child:\s*)?(?:const\s+)?(?:App)?Icon\(')
        .firstMatch(l);
    if (gd != null) {
      report(i + 1, '裸 GestureDetector 直接包 Icon（用 GlassPressable / IconButton）');
    }
  }

  return violations;
}

/// 扫 4 个界面目录（+ app_icons.dart 单独判定），返回全部违规。
({List<String> violations, int iconNames, int iconFiles, int spaceXsHits}) scanTree() {
  final violations = <String>[];
  final names = <String>{};
  var iconFiles = 0;
  var spaceXsHits = 0;
  final files = <String>[..._scanDirs, _iconsFile];
  for (final dir in files) {
    final List<File> entries;
    if (FileSystemEntity.typeSync(dir) == FileSystemEntityType.file) {
      entries = <File>[File(dir)];
    } else {
      final d = Directory(dir);
      if (!d.existsSync()) {
        fail('扫描目录不存在：$dir —— 这条用例假定工作目录是 app/');
      }
      entries = d.listSync(recursive: true).whereType<File>().toList();
    }
    for (final e in entries) {
      if (!e.path.endsWith('.dart')) continue;
      final path = e.path.replaceAll(Platform.pathSeparator, '/');
      final raw = e.readAsStringSync();
      final isIcons = path == _iconsFile;
      violations.addAll(scanIcons(path, raw, isIconsFile: isIcons));
      final code = blankNonCode(raw);
      final hits = _iconsRe.allMatches(code).toList();
      if (hits.isNotEmpty) {
        iconFiles++;
        for (final m in hits) {
          names.add(m.group(0)!.substring('Icons.'.length));
        }
      }
      // 计数棘轮：Icon+Text 间的 spaceXs（含已豁免的）。
      final codeLines = code.split('\n');
      for (var i = 0; i < codeLines.length; i++) {
        if (codeLines[i].contains('width: AppTokens.spaceXs')) {
          final back = i >= 1 ? codeLines[i - 1] : '';
          final fwd = i + 1 < codeLines.length ? codeLines[i + 1] : '';
          if (RegExp(r'\b(?:App)?Icon\(').hasMatch(back) &&
              RegExp(r'\bText\(').hasMatch(fwd)) {
            spaceXsHits++;
          }
        }
      }
      // 其它图标包 import（原始行，包名在字符串里）。
      for (final line in raw.split('\n')) {
        if (!line.startsWith('import ') && !line.startsWith('export ')) continue;
        for (final pkg in _otherIconPackages) {
          if (line.contains(pkg)) {
            violations.add('$path  import 其它图标包 $pkg（D18 只许 Material Icons）');
          }
        }
      }
    }
  }
  return (
    violations: violations,
    iconNames: names.length,
    iconFiles: iconFiles,
    spaceXsHits: spaceXsHits,
  );
}

void main() {
  test('图标规则自证：违规样例报、合规放行、豁免要理由', () {
    final bad = scanIcons('t.dart', '''
Icon(Icons.alarm_outline, fill: 1, weight: 400);
IconButton(icon: const Icon(AppIcons.add), onPressed: null);
final d = IconData(0xe000, fontFamily: 'MaterialIcons');
Row(children: [AppIcon(AppIcons.add), const SizedBox(width: 12), Text('x')]);
Row(children: [AppIcon(AppIcons.add), const SizedBox(width: AppTokens.spaceXs), Text('x')]);
GestureDetector(child: const Icon(AppIcons.add));
''');
    expect(bad.length, greaterThanOrEqualTo(6), reason: bad.join('\n'));
    expect(bad.any((v) => v.contains('产品层出现 Icons.alarm_outline')), isTrue);
    expect(bad.any((v) => v.contains('禁词图标名')), isTrue);
    expect(bad.any((v) => v.contains('四轴参数')), isTrue);
    expect(bad.any((v) => v.contains('没有 tooltip')), isTrue);
    expect(bad.any((v) => v.contains('自定义 IconData')), isTrue);
    expect(bad.any((v) => v.contains('Icon+Text 间隙 12')), isTrue);
    expect(bad.any((v) => v.contains('spaceXs')), isFalse,
        reason: 'spaceXs 走计数棘轮，不进 violations');
    expect(bad.any((v) => v.contains('GestureDetector')), isTrue);

    final good = scanIcons('t.dart', '''
Icon(AppIcons.alarm, size: AppTokens.iconLg);
IconButton(tooltip: L10n.add, icon: const Icon(AppIcons.add), onPressed: null);
Semantics(
  label: 'x',
  child: IconButton(icon: const Icon(AppIcons.add), onPressed: null),
);
Row(children: [AppIcon(AppIcons.add), const SizedBox(width: AppTokens.gapIconText), Text('x')]);
// Icons.alarm_outline 写在注释里不算
''');
    expect(good, isEmpty, reason: good.join('\n'));

    final waived = scanIcons('t.dart', '''
// icon-guard-ignore: 单点例外演示
Icon(Icons.alarm_outline);
''');
    expect(waived, isEmpty);
  });

  test('AppIcons 全 static const、角色唯一、一码点一角色', () {
    final raw = File(_iconsFile).readAsStringSync();
    final code = blankNonCode(raw);
    final decls = <String, String>{};
    for (final line in code.split('\n')) {
      if (!line.contains('static const IconData') && !RegExp(r'\bIcons\.').hasMatch(line)) continue;
      final m = RegExp(r'^\s*static const IconData (\w+) = Icons\.(\w+);\s*$')
          .firstMatch(line);
      expect(m, isNotNull,
          reason: 'AppIcons 只许 `static const IconData <角色> = Icons.<名>;`：\n$line');
      final role = m!.group(1)!;
      expect(RegExp(r'^[a-z][A-Za-z0-9]*$').hasMatch(role), isTrue,
          reason: '角色名要 lowerCamel：$role');
      expect(decls.containsKey(role), isFalse, reason: '角色重复：$role');
      decls[role] = m.group(2)!;
    }
    expect(decls, isNotEmpty);
    final values = decls.values.toList();
    expect(values.toSet().length, values.length,
        reason: '同一个 Icons.* 只许对应一个角色（同语义合并为一个角色）');
    expect(decls.length, lessThanOrEqualTo(kIconNameBaseline),
        reason: '角色数 ${decls.length} 超过基线 $kIconNameBaseline（只减不增）');
    for (final v in values) {
      expect(RegExp(r'_(outline|rounded)$').hasMatch(v), isFalse,
          reason: '名册里不得出现 _outline / _rounded 结尾：$v');
    }
  });

  test('界面层没有 Icons.*、没有禁词、没有四轴参数、IconButton 全带 tooltip', () {
    final r = scanTree();
    expect(r.violations, isEmpty,
        reason: '图标守门违规：\n${r.violations.join('\n')}');
  });

  test('图标种数 / 出现 Icons. 的文件数基线只减不增', () {
    final r = scanTree();
    expect(r.iconNames, lessThanOrEqualTo(kIconNameBaseline),
        reason: '图标种数 ${r.iconNames} 超过基线 $kIconNameBaseline');
    expect(r.iconFiles, equals(kIconsFileBaseline),
        reason: '出现 Icons. 的文件数应为 $kIconsFileBaseline（只许 app_icons.dart），'
            '实际 ${r.iconFiles}');
  });

  test('Icon+Text 间隙棘轮：spaceXs 存量只减不增', () {
    final r = scanTree();
    expect(r.spaceXsHits, lessThanOrEqualTo(kIconTextSpaceXsBaseline),
        reason: 'Icon+Text 间 spaceXs 命中 ${r.spaceXsHits} 超过基线 '
            '$kIconTextSpaceXsBaseline（只减不增）');
  });

  test('自证：剥壳后注释里的 Icons./禁词不算违规', () {
    final v = scanIcons('t.dart', '''
// 这里讲 Icons.alarm_outline 与 Icons.alarm_rounded 的来历
/* Icons.alarm_outline 在块注释里 */
final s = 'Icons.alarm_outline';
''');
    expect(v, isEmpty, reason: v.join('\n'));
  });
}
