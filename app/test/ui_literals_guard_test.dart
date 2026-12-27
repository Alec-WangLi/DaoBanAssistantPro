// app/test/ui_literals_guard_test.dart
//
// 批次 2 新增的字面量计数棘轮守卫（D19 / D21）：
//   1. `Curves.` —— 界面层 4 目录内应为 0（曲线走 `AppMotion.curve*`）。
//   2. `Duration(seconds:` —— 4 目录内只允许带有效 `// design-tokens-ignore: <理由>` 的行。
//   3. `Colors.(white|black*|grey*)` —— 计数基线只减不增（`Colors.transparent` 合法）。
//   4. 非 `core/glass/**` 的 `.withValues(alpha: 数字` —— 计数基线只减不增。
// 豁免约定与 `design_tokens_test.dart` 相同：标记写在违规行或紧邻上一行，冒号后必须有
// 非空理由；理由为空 → 不生效并报错；命中不到任何违规/可疑字面量的孤立标记 → 报错。
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'support/source_scan.dart';

/// 与 `design_tokens_test` 同一张扫描网。
const List<String> _scanDirs = <String>[
  'lib/features',
  'lib/core/widgets',
  'lib/core/glass',
  'lib/core/theme',
];

/// 配色层两文件是颜色的定义处，与 `design_tokens_test` 一致地整文件豁免。
const Set<String> _exemptFiles = <String>{
  'lib/core/theme/app_colors.dart',
  'lib/core/theme/app_theme.dart',
};

/// alpha 棘轮只扫 features + core/widgets（core/glass 的透镜配方 alpha 是冻结的 D4）。
const List<String> _alphaScanDirs = <String>['lib/features', 'lib/core/widgets'];

final RegExp _colorsRe = RegExp(r'\bColors\.(white|black[0-9]*|grey[0-9]*)\b');
final RegExp _alphaRe = RegExp(r'\.withValues\(\s*alpha:\s*[0-9]');
final RegExp _curvesRe = RegExp(r'\bCurves\.');
final RegExp _durSecondsRe = RegExp(r'\bDuration\(\s*seconds:');

/// 计数基线（2026-12-28 批次 2 实跑）。只减不增：清掉存量就同步往下改。
const int kColorsBaseline = 75;
const int kAlphaBaseline = 214;

final RegExp _ignoreStrict = RegExp(r'//\s*design-tokens-ignore:\s*(\S.*?)\s*$');
final RegExp _ignoreLoose = RegExp(r'//\s*design-tokens-ignore\s*:(.*)$');

/// 别的守门文件也可能消费同一个标记（间距规则在 `design_tokens_test`、
/// 裸主色填色在 `solid_accent_guard_test`）—— 孤立标记判定要把它们算进去。
///
/// 间距规则的违规都发生在「整个参数就是一个不在允许集里的数字」上，所以判据是
/// **附近 3 行里有没有纯数字参数**（`0` / `28` / `44` / `36` / `76` … 后面紧跟
/// `,` 或 `)`），而不是认关键词 —— 标记本身有时会插在参数列表中间（例如
/// `EdgeInsets.fromLTRB(` 的下一行、数字之前）。
final RegExp _bareNumberArg = RegExp(r'(?:^|[,(:]\s*)([0-9]+(?:\.[0-9]+)?)\s*(?=[,)])');
final RegExp _spacingConst = RegExp(
    r'const\s+(?:double\s+)?\w*(?:Pad|Gap|Inset|Spacing)\w*\s*=\s*[0-9]',
    caseSensitive: false);

/// `solid_accent_guard_test` 的目标：裸主色当 `BoxDecoration` 填色。
/// 与那份守卫同口径 —— `color: primary.withValues(...)` 是叠色，不算目标。
final RegExp _solidAccentFill = RegExp(
    r'\bcolor:\s*(?:primary|accent)\b\s*(?=[,)]|$)');

bool _hasGuardTarget(String line) {
  if (_spacingConst.hasMatch(line)) return true;
  if (_solidAccentFill.hasMatch(line)) return true;
  for (final m in _bareNumberArg.allMatches(line)) {
    final v = double.parse(m.group(1)!);
    // 只把「不在允许集里」的数字当作别的守门规则会消费的目标（4/8/16… 这些裸数字
    // 现在合法，不构成目标；0 与档外值才是）。
    if (v != 1 && v != 4 && v != 8 && v != 12 && v != 16 && v != 20 && v != 24 && v != 32) {
      return true;
    }
  }
  return false;
}

bool _isRuleLine(String line) =>
    _colorsRe.hasMatch(line) ||
    _alphaRe.hasMatch(line) ||
    _curvesRe.hasMatch(line) ||
    _durSecondsRe.hasMatch(line) ||
    _hasGuardTarget(line);

/// 扫一段源码。返回「未被豁免的违规」与「无效/孤立标记」两类错误。
///
/// 入口先把 CRLF 归一成 LF：`_ignoreLoose` 的 `(.*)$` 里 `.` 不匹配 `\r`，
/// 不归一则 CRLF 文件（Windows autocrlf 检出）上一个标记都匹配不到、整条检查空转。
({List<String> violations, List<String> ratchetHits, List<String> markerErrors}) scanLiterals(
    String path, String input, {bool includeAlpha = true}) {
  final raw = input.replaceAll('\r\n', '\n');
  final code = blankNonCode(raw);
  final lines = raw.split('\n');
  final codeLines = code.split('\n');
  final violations = <String>[];
  final markerErrors = <String>[];
  final consumedMarkerLines = <int>{};

  // 规则分「严格」（Curves. / Duration(seconds:)，必须 0 或具名豁免）与
  // 「棘轮」（Colors.* / alpha：存量不清零，只靠计数基线只减不增）。
  final ratchetHits = <String>[];

  void record(int line, String what, {bool ratchet = false}) {
    // 标记在同一行或紧邻上一行 → 豁免生效，并记下是哪一行被消费。
    for (final i in <int>[line - 1, line - 2]) {
      if (i < 0 || i >= lines.length) continue;
      if (_ignoreStrict.hasMatch(lines[i])) {
        consumedMarkerLines.add(i + 1);
        return;
      }
    }
    final msg = '$path:$line  $what\n      ${lines[line - 1].trim()}';
    if (ratchet) {
      ratchetHits.add(msg);
    } else {
      violations.add(msg);
    }
  }

  for (var i = 0; i < codeLines.length; i++) {
    final line = i + 1;
    final codeLine = codeLines[i];
    for (final m in _curvesRe.allMatches(codeLine)) {
      record(line, '曲线字面量 ${m.group(0)}（改用 AppMotion.curve*）');
    }
    for (final m in _durSecondsRe.allMatches(codeLine)) {
      record(line, '时长字面量 ${m.group(0)}（改用 AppMotion.dur* 或加豁免理由）');
    }
    for (final m in _colorsRe.allMatches(codeLine)) {
      record(line, '颜色字面量 ${m.group(0)}（改用语义角色令牌）', ratchet: true);
    }
    if (includeAlpha) {
      for (final m in _alphaRe.allMatches(codeLine)) {
        record(line, 'alpha 字面量 ${m.group(0)}（改用令牌或加豁免理由）',
            ratchet: true);
      }
    }
  }

  // 标记本身的两类错误：理由为空（不生效）与孤立（没命中任何可疑行）。
  for (var i = 0; i < lines.length; i++) {
    final rawLine = lines[i];
    final loose = _ignoreLoose.firstMatch(rawLine);
    if (loose == null) continue;
    final line = i + 1;
    final strict = _ignoreStrict.firstMatch(rawLine);
    if (strict == null) {
      markerErrors.add('$path:$line  design-tokens-ignore 标记没有理由（不生效）');
      continue;
    }
    if (consumedMarkerLines.contains(line)) continue;
    // 标记在违规行的上一行时，它自己那行不含违规文本 —— 看后 1~2 行。
    var hit = false;
    for (final j in <int>[i, i + 1, i + 2]) {
      if (j < 0 || j >= codeLines.length) continue;
      if (_isRuleLine(codeLines[j]) || _isRuleLine(lines[j])) {
        hit = true;
        break;
      }
    }
    if (!hit) {
      markerErrors.add('$path:$line  孤立的 design-tokens-ignore 标记（附近没有需要豁免的字面量）');
    }
  }
  return (
    violations: violations,
    ratchetHits: ratchetHits,
    markerErrors: markerErrors,
  );
}

void main() {
  test('Curves. / Duration(seconds:) 规则自证：正例报、反例放行、豁免要理由', () {
    final bad = scanLiterals('t.dart', '''
final a = CurvedAnimation(parent: c, curve: Curves.easeOut);
final b = const Duration(seconds: 2);
''');
    expect(bad.violations, hasLength(2), reason: bad.violations.join('\n'));

    final good = scanLiterals('t.dart', '''
final a = CurvedAnimation(parent: c, curve: AppMotion.curveEnter);
final b = AppMotion.durSnackShort;
''');
    expect(good.violations, isEmpty, reason: good.violations.join('\n'));
    expect(good.markerErrors, isEmpty);

    final waived = scanLiterals('t.dart', '''
// design-tokens-ignore: 排程偏移不是过渡时长
final b = const Duration(seconds: 10);
''');
    expect(waived.violations, isEmpty);
    expect(waived.markerErrors, isEmpty);

    final noReason = scanLiterals('t.dart', '''
// design-tokens-ignore:
final b = const Duration(seconds: 10);
''');
    expect(noReason.violations, hasLength(1), reason: '没理由的标记不生效');
    expect(noReason.markerErrors, hasLength(1), reason: '没理由的标记要报错');

    final orphan = scanLiterals('t.dart', '''
// design-tokens-ignore: 这里没有任何需要豁免的东西
final x = 1;
''');
    expect(orphan.violations, isEmpty);
    expect(orphan.markerErrors, hasLength(1), reason: '孤立标记要报错');

    // CRLF 源码（Windows checkout 的常态）里标记照样能匹配：有效豁免不报、孤立照报。
    final crlfWaived = scanLiterals(
        't.dart',
        '// design-tokens-ignore: 排程偏移不是过渡时长\r\n'
            'final b = const Duration(seconds: 10);\r\n');
    expect(crlfWaived.violations, isEmpty);
    expect(crlfWaived.markerErrors, isEmpty);
    final crlfOrphan = scanLiterals(
        't.dart',
        '// design-tokens-ignore: 这里没有任何需要豁免的东西\r\n'
            'final x = 1;\r\n');
    expect(crlfOrphan.markerErrors, hasLength(1),
        reason: 'CRLF 下孤立标记也要报错（不能让守卫空转）');

    // 别的守卫消费的标记不算孤立：design_tokens_test 的间距常量（大小写不敏感）、
    // solid_accent_guard_test 的裸主色填色。
    final otherGuards = scanLiterals('t.dart', '''
// design-tokens-ignore: 底部留白推导值
static const double _gapBelow = 96;
// design-tokens-ignore: 装饰色条
BoxDecoration(color: accent)
''');
    expect(otherGuards.markerErrors, isEmpty,
        reason: otherGuards.markerErrors.join('\n'));
  });

  test('Colors.* 与 alpha 规则自证：正例报、transparent 合法、反例放行', () {
    final hit = scanLiterals('t.dart', '''
final a = Colors.white;
final b = Colors.black87;
final c = Colors.grey;
final d = c.withValues(alpha: 0.5);
''');
    expect(hit.ratchetHits, hasLength(4), reason: hit.ratchetHits.join('\n'));

    final ok = scanLiterals('t.dart', '''
final a = Colors.transparent;
final b = AppTokens.inkMuted(context);
''');
    expect(ok.violations, isEmpty, reason: ok.violations.join('\n'));
    expect(ok.ratchetHits, isEmpty, reason: ok.ratchetHits.join('\n'));
  });

  test('界面层 Curves. 为 0、Duration(seconds:) 只留带理由的豁免', () {
    final curves = <String>[];
    final durSeconds = <String>[];
    final markerErrors = <String>[];
    var colorsCount = 0;
    var alphaCount = 0;

    for (final dir in _scanDirs) {
      final d = Directory(dir);
      if (!d.existsSync()) {
        fail('扫描目录不存在：$dir —— 这条用例假定工作目录是 app/');
      }
      for (final e in d.listSync(recursive: true)) {
        if (e is! File || !e.path.endsWith('.dart')) continue;
        final path = e.path.replaceAll(Platform.pathSeparator, '/');
        if (_exemptFiles.contains(path)) continue;
        final raw = e.readAsStringSync().replaceAll('\r\n', '\n');
        final r = scanLiterals(path, raw);
        markerErrors.addAll(r.markerErrors);
        curves.addAll(r.violations.where((v) => v.contains('曲线字面量')));
        durSeconds.addAll(r.violations.where((v) => v.contains('时长字面量')));
        // 计数棘轮按**原始命中数**（含已豁免的）算：豁免不清零计数，只让单行过关。
        final code = blankNonCode(raw);
        colorsCount += _colorsRe.allMatches(code).length;
        if (_alphaScanDirs.any(path.startsWith)) {
          alphaCount += _alphaRe.allMatches(code).length;
        }
      }
    }

    expect(curves, isEmpty, reason: '界面层还有 Curves.*：\n${curves.join('\n')}');
    expect(durSeconds, isEmpty,
        reason: '界面层还有未豁免的 Duration(seconds:)：\n${durSeconds.join('\n')}');
    expect(markerErrors, isEmpty,
        reason: 'design-tokens-ignore 标记有问题：\n${markerErrors.join('\n')}');

    // 棘轮：命中数（含豁免）不超过基线。
    expect(colorsCount, lessThanOrEqualTo(kColorsBaseline),
        reason: 'Colors.* 命中 $colorsCount 超过基线 $kColorsBaseline（只减不增）');
    expect(alphaCount, lessThanOrEqualTo(kAlphaBaseline),
        reason: 'alpha 命中 $alphaCount 超过基线 $kAlphaBaseline（只减不增）');
  });
}
