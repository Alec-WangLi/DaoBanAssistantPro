// app/test/i18n_guard_test.dart
//
// 守门（D/E12）：**`Text(...)` 的第一个位置参数、以及实参列表里的具名参数位，
// 不许是裸中文字面量。**
//
// E12 一直是「自守」—— 桩理由写得很实在：「12 个 *guard_test 无一扫文案」。
// v0.14.1 复核时实测：`Text('中文')` 这种写法现在**一处都没有**，唯一的真漏
// （`app.dart:31` 的品牌名）早已改成 `L10n.appName`。所以这条护栏是从零开始守，
// 而不是在追债 —— 定得窄一点值得。
//
// **为什么只认 `Text(` 的第一个位置参数**：这是「一定画到屏幕上」且语法上没有
// 歧义的那一类。收宽会产生误报，而误报多了这条就会被写成豁免、然后失效：
//   - `title: '…'` 在双语数据表（`L10nText`）里也是合法位置；
//   - `appendLog('…')` / `logInfo('…')` 是日志，本来就该是给人看的中文；
//   - `'yyyy年M月'` 是日期格式串，不是文案。
//
// **2026-12-21 补上两个盲区**（审计追踪到两处真漏：格子里 `TextSpan(text: '班 ')`
// 在英文界面漏出中文、`AlarmService` 的 `'测试闹钟'` 绕开了守门）：
//   - `TextSpan(text: '…')` / `Tooltip(message: '…')` / `hintText: '…'` 等
//     具名参数位（`ident: '含汉字字面量'`，且 `ident` 前面紧邻 `(` 或 `,` —— 即
//     真正的实参位置，不是三元表达式的 `:`）；
//   - 仍然不扫：拼接出来的文案（`'共' + n + '条'`）、插值里嵌字面量、
//     `tool/` 与 `test/`（工装里的中文是给看图的人看的）。
//
// 合法的中文具名参数（诊断日志、量行高的占位串）走具名豁免：
//   `// i18n-ignore: <理由>`（同一行或紧邻上一行），理由为空不算数。
//
// 规则跑在 `blankNonCode` 上（注释已清成空格），但**字面量内容要从原始源码取**
// —— 那一层正是被清掉的。两份串等长，偏移通用。

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'support/source_scan.dart';

final RegExp _han = RegExp(r'[一-鿿]');
final RegExp _identChar = RegExp(r'[A-Za-z0-9_$]');
final RegExp _ignoreMarker = RegExp(r'//\s*i18n-ignore:\s*(\S.*?)\s*$');

/// 具名豁免标记（`// i18n-ignore: <理由>`）。与 `design_tokens_test` 同一条规矩：
/// 必须是注释、必须回**原始源码**查、必须带非空理由。
String? _ignoreReasonAt(String rawSrc, int line) {
  final lines = rawSrc.split('\n');
  for (final i in [line - 1, line - 2]) {
    if (i < 0 || i >= lines.length) continue;
    final m = _ignoreMarker.firstMatch(lines[i]);
    if (m != null) return m.group(1);
  }
  return null;
}

/// 豁免过的条目 —— 让「故意不扫」看得见，而不是默不作声。
final List<String> waived = [];

/// [start] 处（`Text(` 的 `T`）**紧邻前缀**的标识符。
///
/// 匹配串是 `Text(`，所以完整名字是「前缀 + Text」：前缀为 `L10n` 即
/// `L10nText(` —— 那是双语数据表的合法写法，不是裸文案。
String _identBefore(String code, int start) {
  var j = start - 1;
  while (j >= 0 && _identChar.hasMatch(code[j])) {
    j--;
  }
  return code.substring(j + 1, start);
}

/// 从左引号 [open] 处取出**原始源码**里的字面量内容；不是字面量返回 null。
///
/// `blankNonCode` 只清内容、**保留引号**，所以「下一个引号就是结束引号」在
/// 剥过壳的副本上成立（内容里的转义引号也被清掉了）。三引号按三个一组认。
String? _literalAt(String code, String src, int open) {
  final q = src[open];
  if (q != "'" && q != '"') return null;
  final triple = code.startsWith(q * 3, open);
  final quote = triple ? q * 3 : q;
  final close = code.indexOf(quote, open + quote.length);
  if (close < 0) return null; // 未闭合（源码被截断），当没有
  return src.substring(open + quote.length, close);
}

/// 扫一段源码，返回「裸中文字面量直接落在界面上」的位置。
///
/// 两类命中：
///   1. `Text('中文'…)` 的第一个位置参数（`L10nText(` 除外）；
///   2. 实参列表里的具名参数位 `ident: '中文'`（`TextSpan(text: …)`、`Tooltip(message: …)`、
///      `hintText: …` 等）—— `ident` 前面紧邻 `(` 或 `,` 才算，避免把三元表达式的
///      `cond ? a : '中文'` 误报成具名参数。
///
/// 拆出「读文件」这一步是为了能用合成文本正反两面钉（与 `design_tokens_test`
/// 的 `_violationsIn` 同一套路）。
List<String> _bareTextLiterals(String path, String src) {
  final String code = blankNonCode(src);
  final List<String> out = <String>[];
  final Set<int> reported = <int>{};

  void report(int at) {
    if (!reported.add(at)) return;
    final int line = '\n'.allMatches(code.substring(0, at)).length + 1;
    final String? reason = _ignoreReasonAt(src, line);
    if (reason != null) {
      waived.add('$path:$line  ($reason)');
      return;
    }
    // 报告回**原始源码**取那一行，带注释可读（与 design_tokens_test 同一做法）。
    // `lastIndexOf` 的 start 不能是 -1，所以首行单独处理。
    final int lineStart =
        at == 0 ? 0 : src.lastIndexOf('\n', at - 1) + 1;
    var lineEnd = src.indexOf('\n', at);
    if (lineEnd < 0) lineEnd = src.length;
    out.add('$path:$line  ${src.substring(lineStart, lineEnd).trim()}');
  }

  bool literalHasHan(int open) {
    if (open >= code.length) return false;
    final String? content = _literalAt(code, src, open);
    return content != null && _han.hasMatch(content);
  }

  // ① Text( 的第一个位置参数。
  for (final RegExpMatch m in RegExp(r'Text\(\s*').allMatches(code)) {
    if (_identBefore(code, m.start) == 'L10n') continue;
    if (literalHasHan(m.end)) report(m.start);
  }

  // ② 实参列表里的具名参数位：`(` 或 `,` 后面紧跟 `ident: '字面量'`。
  // 报在 ident 自己的位置（不是前面那个逗号 / 括号），行号才对得上。
  for (final RegExpMatch m
      in RegExp(r'[(,]\s*([A-Za-z_][A-Za-z0-9_]*)\s*:\s*').allMatches(code)) {
    if (literalHasHan(m.end)) {
      final group = m.group(0)!;
      final ident = m.group(1)!;
      report(m.start + group.indexOf(ident));
    }
  }
  return out;
}

void main() {
  test('lib/ 里没有「直接写进界面的裸中文」文案', () {
    waived.clear();
    final List<String> offenders = <String>[];
    int scanned = 0;
    for (final FileSystemEntity entity
        in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      scanned++;
      final String path = entity.path.replaceAll(r'\', '/');
      offenders.addAll(_bareTextLiterals(path, entity.readAsStringSync()));
    }
    // 扫到的文件数兜底（E7）：目录写错或剥壳过头会让 offenders 恒为空。
    expect(scanned, greaterThan(50), reason: '扫到的 lib 文件数太少，守门可能空转');
    expect(
      offenders,
      isEmpty,
      reason: '这些地方直接把中文写进了界面文案（E12）：\n  ${offenders.join('\n  ')}\n'
          '单个短路走 `t(\'…\')`，成对的双语数据走 `L10nText(\'中文\',\'English\')`；'
          '日志/量具这类合法中文用 `// i18n-ignore: <理由>` 具名豁免。',
    );
  });

  test('自证：该报的报、不该报的不报', () {
    // 正面：裸中文照报。
    expect(_bareTextLiterals('t.dart', "Text('保存')"), hasLength(1));
    // 跨行写法也要报（值分行是这一类最常见的漏检形态）。
    expect(_bareTextLiterals('t.dart', "Text(\n  '保存',\n)"), hasLength(1));
    // 双引号同样算。
    expect(_bareTextLiterals('t.dart', 'Text("保存")'), hasLength(1));

    // 反面一：双语数据表的合法写法。
    expect(_bareTextLiterals('t.dart', "L10nText('保存', 'Save')"), isEmpty);
    // 反面二：走 t() 的就地翻译，第一个参数根本不是字面量。
    expect(_bareTextLiterals('t.dart', "Text(t('保存'))"), isEmpty);
    // 反面三：纯英文不归这条管。
    expect(_bareTextLiterals('t.dart', "Text('Save')"), isEmpty);
    // 反面四：注释里写的不算（剥壳之后就是空格）。
    expect(_bareTextLiterals('t.dart', "// Text('保存')"), isEmpty);
    // 正面：TextSpan(text: …) 与具名参数位（Tooltip / hintText）现在也要报。
    expect(_bareTextLiterals('t.dart', "TextSpan(text: '保存')"), hasLength(1));
    expect(_bareTextLiterals('t.dart', "Tooltip(message: '保存')"), hasLength(1));
    expect(_bareTextLiterals('t.dart', "InputDecoration(hintText: '保存')"),
        hasLength(1));
    // 跨行的具名参数也要报。
    expect(
        _bareTextLiterals('t.dart', "TextSpan(\n  text: '保存',\n)"), hasLength(1));
    // 反面五：具名参数的值不是字面量（走 L10n）不报。
    expect(_bareTextLiterals('t.dart', "TextSpan(text: L10n.save)"), isEmpty);
    // 反面六：三元表达式的 else 分支不是具名参数位，不报。
    expect(_bareTextLiterals('t.dart', "final x = cond ? foo : '保存';"), isEmpty);
    // 反面七：日志/量具这类合法中文写法可以具名豁免（必须带理由）。
    expect(
        _bareTextLiterals(
            't.dart', "f(detail: '班次', // i18n-ignore: 诊断日志\n)"),
        isEmpty);
    expect(
        _bareTextLiterals(
            't.dart', "f(\n  // i18n-ignore: 量行高的占位串\n  text: '班次',\n)"),
        isEmpty);
    // 没写理由的豁免不算数。
    expect(
        _bareTextLiterals(
            't.dart', "f(detail: '班次', // i18n-ignore:\n)"),
        hasLength(1));
    // 豁免只作用于紧邻的那一行，隔了行不算。
    expect(
        _bareTextLiterals(
            't.dart', "f(\n  // i18n-ignore: 只豁免下一行\n\n  detail: '班次',\n)"),
        hasLength(1));
  });
}
