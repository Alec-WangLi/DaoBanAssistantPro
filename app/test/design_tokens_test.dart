// app/test/design_tokens_test.dart
//
// 这一轮（设计语言 v2）把「界面层不写数值」从文档里的一句话变成了会红的东西。
//
// 三组：
//   1. 角色令牌的字号 / 字重 / 行高必须等于规格里那张表 —— 改令牌就得先改规格。
//   2. lib/features · lib/core/widgets · lib/core/glass 下不许出现字面量。
//      迁移期间曾用 _pending 兜住还没迁完的文件，收口时已连同进度用例一起删除；
//      这条规则从此扫**全部**文件、没有任何豁免。
//   3. 间距类常量（名字带 Pad/Gap/Inset/Spacing 的 const）的值也必须在 4px 栅格上
//      —— 否则把字面量提成常量就能绕过第 2 条。真要保留 off-grid 值必须写
//      `// design-tokens-ignore: <理由>` 具名豁免（作用域：同一行或紧邻上一行），
//      命中的豁免会打进日志 —— 故意不扫要看得见（见 `_constantViolationsIn`）。
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/core/design_tokens.dart';
import 'package:shiftassistantpro/core/app_motion.dart';
import 'package:shiftassistantpro/core/app_sizes.dart';
import 'package:shiftassistantpro/core/nav_tokens.dart';
import 'package:shiftassistantpro/core/capsule_edge_tokens.dart';
import 'package:shiftassistantpro/core/shift_palette.dart';
import 'package:shiftassistantpro/core/theme/app_colors.dart';

import 'support/source_scan.dart';

double _wcagContrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

/// 把半透明的 [fg] 压到 [bg] 上（对比度要按**真正画出来**的那层算）。
Color _over(Color fg, Color bg) => Color.fromARGB(
      255,
      (fg.r * 255 * fg.a + bg.r * 255 * (1 - fg.a)).round(),
      (fg.g * 255 * fg.a + bg.g * 255 * (1 - fg.a)).round(),
      (fg.b * 255 * fg.a + bg.b * 255 * (1 - fg.a)).round(),
    );

const List<String> _scanDirs = [
  'lib/features',
  'lib/core/widgets',
  'lib/core/glass',
  'lib/core/theme',
];

/// 白字压在**实心主色面**上过不过 AA —— 按渐变**最浅**的那一端（0.92 不透明度）
/// 压在页面底上算，那是最坏的一点。
bool _whiteFitsOnSolid(Color surface) => _wcagContrast(
      Colors.white,
      _over(surface.withValues(alpha: 0.92), const Color(0xFFF5F6FA)),
    ) >=
    4.5;

/// 文件级豁免：**配色层本身**。
///
/// 这两个文件是颜色的**定义处**，不是颜色的**用法** —— 主色板与中性 seed 本来
/// 就该写成字面量，扫它们等于要求令牌引用自己。目录里其余文件（渲染件）照常扫。
///
/// 豁免只在 `_violations` 的**入口**处生效（见该函数），所以无论从目录遍历进来、
/// 还是直接点某个文件，结果一致 —— 不会出现「目录扫是绿的、单点这个文件是红的」。
const Set<String> _exemptFiles = {
  'lib/core/theme/app_colors.dart',
  'lib/core/theme/app_theme.dart',
};

/// 界面层禁止的字面量。这一组**整文件扫描**：正则在全文上跑、命中偏移再换算回行号。
///
/// 不逐行跑，是因为迁移期实测出三个漏洞 —— 值一旦与关键字**分行**就会静默漏检
/// （逐行的正则只看得到一行）：
///
///   1. 图标：`Icon(` 与 `size: 28` 分写两行时，逐行的 `[^)]*` 跨不过换行
///      （Task 5 实测的响铃界面那处就是这么写的）。这条现在**不在这张表里** ——
///      它挪进了 `_iconViolationsIn`，用配对括号扫（`[^)]*` 连嵌套的 `)` 都跨不过），
///      但它代表的「值分行必漏」适用于本表其余规则；
///   2. 明度：`Theme.of(context)` / `.colorScheme` / `.onSurface` / `.withValues(…)`
///      链式跨行时关键字不在同一行（Task 7 实测的导航未选中标签色）；
///   3. 字重：`fontWeight: selected\n ? FontWeight.w700\n : FontWeight.w500`
///      这种三元跨行写法（Task 7 审查发现，`home_shell.dart` 导航标签）。
///
/// 既然这三条会漏，其余几条就没有理由再逐行 —— 「逐行」是整类缺陷，不是这三条的
/// 特例。所以**一律**整文件扫：省下的那点开销，远抵不上「守门测试绿」失去可信度。
final Map<String, RegExp> _rules = {
  '字号字面量（改用角色令牌）': RegExp(r'fontSize:\s*[0-9]'),
  // 图标尺寸**不在这张表里** —— 旧的 `Icon\([^)]*size:` 里那个 `[^)]*` 跨不过
  // 嵌套的 `)`，于是 `Icon(getIcon(d), size: 28)` 整条不匹配、静默漏检。现已挪进
  // `_iconViolationsIn`，用配对括号扫（与间距那条同一个理由，见该函数）。汇总在
  // `_violationsIn` 里接回来。
  // 明度：`onSurface` 与 `.withValues(` 之间允许换行 —— 链式写法会把它拆到下一行。
  '文字明度字面量（改用 inkMuted / inkFaint）':
      RegExp(r'onSurface\s*\.\s*withValues\(\s*alpha:'),
  // 字重：`fontWeight:` 与 `FontWeight.` 之间允许一段不含 `,` `;` `)` 的值表达式，
  // 于是 `fontWeight: selected ? FontWeight.w700 : FontWeight.w500` 这类三元也认得。
  // 逗号/分号/右括号当作值的边界，免得跨过语句去匹配后面无关的 `FontWeight.`。
  '字重字面量（改用角色令牌，个别变化走 copyWith）':
      RegExp(r'fontWeight:[^;,)]*?FontWeight\.'),
  '圆角字面量（改用 radiusS/M/L/XL 或 pillOf）': RegExp(r'circular\([0-9]'),
  // 时长：**只认 `milliseconds:`** —— `seconds:` / `microseconds:` 在这张表里不匹配
  //（批次 2 起 `Duration(seconds:)` 由 `ui_literals_guard_test` 单独守：4 目录内
  // 只许具名豁免；本表保持原样，见「时长规则边界」用例）。
  '时长字面量（改用 durFast/Med/Slow/RingEnter/GlassIn/GlassOut）':
      RegExp(r'Duration\(milliseconds:\s*[0-9]'),
  '颜色字面量（改用令牌）': RegExp(r'Color\(0x'),
  '旧的按尺寸命名的字号令牌（改用角色令牌）': RegExp(r'AppTokens\.font[A-Z]'),
};

/// 逐文件入口。文件级豁免（`_exemptFiles`）在这里判定 —— 不看调用方是谁：
/// 从目录遍历进来、还是直接点某个文件，结果都一样。
List<String> _violations(String path) {
  if (_exemptFiles.contains(path)) return const [];
  return _violationsIn(path, File(path).readAsStringSync());
}

/// 扫一段源码里的字面量。拆出「读文件」这一步是为了能用临时文本单测 ——
/// [path] 只进报告、不参与判断（与 `_spacingViolationsIn` 同一套路）。
///
/// **双轨**：规则跑在 [blankNonCode] 剥过的副本上（注释与字符串内容已成空格），
/// 免得注释里写 `fontSize: 10` 这种示例把测试打红；而**报告行文本**要回到原始
/// 源码上取，才能拿到带注释的可读上下文。两份串等长，偏移通用。
/// 具名豁免标记写在注释里，因此豁免判定也一律回原文查（见 `_ignoreReasonAt`）。
List<String> _violationsIn(String path, String src) {
  final code = blankNonCode(src);
  final out = <String>[];
  for (final rule in _rules.entries) {
    for (final m in rule.value.allMatches(code)) {
      // `copyWith(fontWeight: …)` 是一个角色内的刻意变化，允许（见规格 §3.2）。
      // 判据是「这次匹配落在某个 `copyWith(` 调用的括号里」，而不是「同一行含
      // copyWith」—— 值跨行时 `copyWith(` 会留在上一行，行级判定会把合法调用误报。
      //
      // 注意这里查的是 `code`（剥过的副本）：字符串里的 `copyWith` 文本不该
      // 影响括号配对。偏移在两份串上一致（等长替换）。
      if (rule.key.startsWith('字重') && _insideCopyWith(code, m.start)) continue;
      final at = _lineAt(src, m.start); // 行号在两份源码上一致（等长替换）
      out.add('$path:${at.line}  ${rule.key}\n      ${at.text}');
    }
  }
  // 图标尺寸那条不在这张正则表里（它要用配对括号扫，见 `_iconViolationsIn`），
  // 在**这里**接回汇总 —— 于是 `_violations`、以及所有调 `_violationsIn` 的用例
  // 都照常覆盖图标，调用方不用记得「还有一条得单独扫」。
  out.addAll(_iconViolationsIn(path, src));
  return out;
}

/// [offset] 处在 [src] 的哪一行（1 起），以及那一行的文本（去首尾空白）。
({int line, String text}) _lineAt(String src, int offset) {
  final before = src.substring(0, offset);
  final line = '\n'.allMatches(before).length + 1;
  final start = before.lastIndexOf('\n') + 1;
  var end = src.indexOf('\n', offset);
  if (end < 0) end = src.length;
  return (line: line, text: src.substring(start, end).trim());
}

final RegExp _identChar = RegExp(r'[A-Za-z0-9_$]');

/// [index] 处的字符是否落在某个 `copyWith(` 调用的括号内：从匹配点向前走、做括号
/// 配对，找到**包裹它的那个左括号**，再看左括号前面的标识符是不是 `copyWith`。
/// 比「同一行含 copyWith」稳 —— 值跨行时行级判定会把合法调用误报（见 `_violationsIn`）。
bool _insideCopyWith(String src, int index) {
  var depth = 0;
  for (var i = index - 1; i >= 0; i--) {
    final c = src[i];
    if (c == ')') {
      depth++;
    } else if (c == '(') {
      if (depth > 0) {
        depth--;
        continue;
      }
      var j = i - 1;
      while (j >= 0 && (src[j] == ' ' || src[j] == '\n')) {
        j--;
      }
      final end = j + 1;
      while (j >= 0 && _identChar.hasMatch(src[j])) {
        j--;
      }
      return src.substring(j + 1, end) == 'copyWith';
    }
  }
  return false;
}

/// 间距位置上只允许两类数字：`1`（描边与发丝线），以及**节奏档集合**
/// `{4, 8, 12, 16, 20, 24, 32}`（从 `AppTokens.rhythmScale` 派生，不手写第二个真相）。
///
/// 批次 2 从「4px 栅格（4 的倍数都放行）」收紧为节奏档集合（D20）：
/// 2 / 3 / 6 / 10 是**光学档**，不进允许集 —— 必须写成光学令牌
///（gapHair / padChipV / gapIconText / gapIconTextLg）；`0` 也不放行；
/// 28 / 36 / 40 / 44 / 56 / 120 这类档外值要么归控件尺寸令牌（`AppSizes`）或
/// 具名常量，要么加 `// design-tokens-ignore: <理由>` 具名豁免。
bool _spacingOk(double n) =>
    n == 1 || AppTokens.rhythmScale.contains(n);

/// 间距调用的**函数头**：`SizedBox(`、`SizedBox.square(`、`EdgeInsets.<某方法>(`、
/// `EdgeInsetsDirectional.<某方法>(`（批次 2 扩扫 5 项里的 2 项；其余 3 项
/// `Row/Column/Flex/Wrap(spacing:)`、`SizedBox.fromSize`、`BorderSide(width:)`
/// 在 `_extraSpacingViolationsIn` 里按具名参数扫）。
final RegExp _spacingHead =
    RegExp(r'(SizedBox|SizedBox\.square|EdgeInsets\.[a-zA-Z]+|EdgeInsetsDirectional\.[a-zA-Z]+)\(');
final RegExp _numberIn = RegExp(r'[0-9]+(?:\.[0-9]+)?');

/// 从 `open`（左括号的下标）出发找它的配对右括号，返回**参数串**在原串里的
/// `[start, end)`。找不到闭合（源码被截断）返回 null，当作没有这次调用。
///
/// 为什么不能用 `\(([^()]*)\)`：那样 `SizedBox(width: 6, child: Center(…))`
/// 整条不匹配 —— 带子 widget 的写法里写多大的间距都没人管（v0.6.11 审查发现）。
///
/// 字符串在调用方已经用 `blankNonCode` 清成空格，所以参数里的 `)` 不会干扰深度。
(int, int)? _balancedArgs(String code, int open) {
  var depth = 0;
  for (var i = open; i < code.length; i++) {
    final c = code[i];
    if (c == '(') {
      depth++;
    } else if (c == ')') {
      depth--;
      if (depth == 0) return (open + 1, i);
    }
  }
  return null;
}

/// [index] 处在参数串 [s] 里的括号嵌套深度（`(` 记 +1，`)` 记 -1）。
///
/// 只有**深度 0** 的数字才是这次调用的直接参数。嵌套调用里的数字一律不算 ——
/// 那正是旧正则 `\(([^()]*)\)` 用「有嵌套括号就整条跳过」挡住的那一批：
/// `child: Row(…)` 里的 `withValues(alpha: 0.35)` / `strokeWidth: 2.6` /
/// `maxLength: 2` / `List.generate(7, …)`。改成配对括号扫描后，闸门得从「整条
/// 跳过」挪到这里 —— 否则带子 widget 的 `SizedBox` 一放开，child 里的透明度、
/// 描边宽、个数全成了间距误报（实测 15 处）。
///
/// 嵌套调用自己的间距不会被漏：它的函数头会被 `_spacingHead` 单独命中。
int _depthAt(String s, int index) {
  var depth = 0;
  for (var i = 0; i < index; i++) {
    final c = s[i];
    if (c == '(') {
      depth++;
    } else if (c == ')') {
      depth--;
    }
  }
  return depth;
}

String _charBefore(String s, int i) {
  var j = i - 1;
  while (j >= 0 && (s[j] == ' ' || s[j] == '\n')) {
    j--;
  }
  return j >= 0 ? s[j] : '';
}

/// 返回参数里这个数字「后面」紧跟的字符；到参数末尾返回空串
/// （`SizedBox(width: 6)` 这样的单参数调用，最后一个数字后面没有逗号）。
String _charAfter(String s, int i) {
  var j = i;
  while (j < s.length && (s[j] == ' ' || s[j] == '\n')) {
    j++;
  }
  return j < s.length ? s[j] : '';
}

List<String> _spacingViolations(String path) =>
    _spacingViolationsIn(path, File(path).readAsStringSync());

/// 扫一段源码里的间距字面量。拆出「读文件」这一步是为了能用临时文本单测 ——
/// [path] 只进报告、不参与判断。
///
/// 调用与参数**分两步取**：`_spacingHead` 只认函数头，参数再用 `_balancedArgs`
/// 按括号深度配平取出（而不是一条正则吃下整条调用）—— 否则参数里一旦有嵌套
/// 括号（`child: Row(…)`）就会整条跳过。取出后再用 `_depthAt` 只留**直接参数**
/// 上的数字：嵌套调用里的 `alpha:` / `strokeWidth:` / 个数不是间距（见 `_depthAt`）。
/// 规则跑在 [blankNonCode] 剥过的副本上，参数里的 `)` 不会打乱深度；
/// 报告行号回原始 [src] 取（两份等长，偏移通用）。
List<String> _spacingViolationsIn(String path, String src) {
  final code = blankNonCode(src);
  final out = <String>[];
  final seen = <String>{};
  for (final head in _spacingHead.allMatches(code)) {
    final span = _balancedArgs(code, head.end - 1);
    if (span == null) continue;
    final (argStart, argEnd) = span;
    final args = code.substring(argStart, argEnd);
    for (final m in _numberIn.allMatches(args)) {
      // 嵌套调用里的数字不归这次调用管（`alpha: 0.35` / `strokeWidth: 2.6` …）。
      if (_depthAt(args, m.start) != 0) continue;
      final before = _charBefore(args, m.start);
      final after = _charAfter(args, m.end);
      // 只把「整个参数就是一个数字」的当成间距值，跳过算式里的数字
      // （`width: cellW - _cellInset * 2` 的 2 是算式的一部分）。
      //
      // **空串要放行**：位置 0 的数字前面没有字符可看，`_charBefore` 返回空串 ——
      // 那正说明它就是整个参数本身（`EdgeInsets.all(2)` 的 args 就是 `"2"`，
      // `SizedBox(width: 6)` 的 args 是 `"width: 6"` 有 `':'`）。少了这一条，
      // 单参数写法会静默漏检，「守门测试绿」就不等于「文件里没有字面量」了。
      if (before != '' && before != ':' && before != ',' && before != '(') {
        continue;
      }
      if (after != ',' && after != ')' && after != '') continue;
      final n = double.parse(m.group(0)!);
      if (_spacingOk(n)) continue;
      final line = _lineAt(src, argStart + m.start).line;
      final key = '$line:$n';
      if (!seen.add(key)) continue;
      final reason = _ignoreReasonAt(src, line);
      if (reason != null) {
        spacingConstantWaivers.add('$path:$line  间距字面量 $n —— $reason');
        continue;
      }
      out.add('$path:$line  间距不在节奏档上：$n'
          '（改用 spaceXxx，或控件尺寸归 AppSizes，或加 // design-tokens-ignore: <理由>）');
    }
  }
  out.addAll(_extraSpacingViolationsIn(path, src, seen));
  return out;
}

/// 批次 2 扩扫的另 3 项（具名参数，不走「整个参数就是一个数字」那条路）：
///   - `Row/Column/Flex/Wrap(spacing: n)` 与 `Wrap(runSpacing: n)`；
///   - `SizedBox.fromSize(size: Size(w, h))` 的两个分量；
///   - `BorderSide(width: n)`。
/// 同样只认**直接参数**（`_depthAt == 0`），注释/字符串已由 `blankNonCode` 剥掉。
List<String> _extraSpacingViolationsIn(String path, String src, Set<String> seen) {
  final code = blankNonCode(src);
  final out = <String>[];
  void check(int offsetInCode, double n, String what) {
    if (_spacingOk(n)) return;
    final line = _lineAt(src, offsetInCode).line;
    final key = '$line:$n';
    if (!seen.add(key)) return;
    final reason = _ignoreReasonAt(src, line);
    if (reason != null) {
      spacingConstantWaivers.add('$path:$line  $what $n —— $reason');
      return;
    }
    out.add('$path:$line  $what 不在节奏档上：$n'
        '（改用 spaceXxx，或控件尺寸归 AppSizes，或加 // design-tokens-ignore: <理由>）');
  }

  final flexHead = RegExp(r'\b(Row|Column|Flex|Wrap)\(');
  final namedSpacing = RegExp(r'\b(spacing|runSpacing):\s*([0-9]+(?:\.[0-9]+)?)');
  for (final head in flexHead.allMatches(code)) {
    final span = _balancedArgs(code, head.end - 1);
    if (span == null) continue;
    final (argStart, argEnd) = span;
    final args = code.substring(argStart, argEnd);
    for (final m in namedSpacing.allMatches(args)) {
      if (_depthAt(args, m.start) != 0) continue;
      check(argStart + m.start, double.parse(m.group(2)!), '${m.group(1)} 间距');
    }
  }

  final fromSizeHead = RegExp(r'SizedBox\.fromSize\(');
  final sizeCall = RegExp(
      r'\bsize:\s*(?:const\s+)?Size\(\s*([0-9]+(?:\.[0-9]+)?)\s*,\s*([0-9]+(?:\.[0-9]+)?)\s*\)');
  for (final head in fromSizeHead.allMatches(code)) {
    final span = _balancedArgs(code, head.end - 1);
    if (span == null) continue;
    final (argStart, argEnd) = span;
    final args = code.substring(argStart, argEnd);
    for (final m in sizeCall.allMatches(args)) {
      if (_depthAt(args, m.start) != 0) continue;
      check(argStart + m.start, double.parse(m.group(1)!), 'SizedBox.fromSize 宽');
      check(argStart + m.start, double.parse(m.group(2)!), 'SizedBox.fromSize 高');
    }
  }

  final borderHead = RegExp(r'BorderSide\(');
  final borderWidth = RegExp(r'\bwidth:\s*([0-9]+(?:\.[0-9]+)?)');
  for (final head in borderHead.allMatches(code)) {
    final span = _balancedArgs(code, head.end - 1);
    if (span == null) continue;
    final (argStart, argEnd) = span;
    final args = code.substring(argStart, argEnd);
    for (final m in borderWidth.allMatches(args)) {
      if (_depthAt(args, m.start) != 0) continue;
      check(argStart + m.start, double.parse(m.group(1)!), 'BorderSide.width');
    }
  }
  return out;
}

/// `Icon(` / `IconThemeData(` 的**函数头**。参数由 `_balancedArgs` 配对取，
/// 不用一条正则吃下整条调用 —— 见 `_iconViolationsIn`。
final RegExp _iconHead = RegExp(r'(Icon|IconThemeData)\(');

/// 图标尺寸的 `size:` —— 后面必须**直接跟数字**（引用令牌的写法 `size: AppTokens.x`
/// 不匹配，那是我们要的）。
final RegExp _iconSize = RegExp(r'size:\s*[0-9]');

/// 扫一段源码里的**图标尺寸字面量**。拆出「读文件」这一步是为了能用临时文本单测 ——
/// [path] 只进报告、不参与判断（与 `_spacingViolationsIn` 同一套路）。
///
/// 调用与参数**分两步取**（`_iconHead` 认函数头 + `_balancedArgs` 按括号深度配平），
/// 而不是一条 `Icon\([^)]*size:` 正则吃下整条调用。理由与间距那条**完全相同**：
/// `[^)]*` 跨不过嵌套的 `)`，于是 `Icon(getIcon(d), size: 28)` 这种**参数里带函数
/// 调用**的写法整条不匹配、静默漏检 —— 与 §3.2 修掉的 `SizedBox` 洞同类（当时把
/// `SizedBox`/`EdgeInsets` 从 `[^()]*` 换成配对括号，只有图标这条没跟着改，
/// v0.6.12 审查发现）。配对括号**天然跨行**，所以 `Icon(` 与 `size: 28` 分写两行
/// 也照报（Task 5 那处就是这样）。
///
/// `size:` 还要求落在**深度 0**（`_depthAt`）—— 嵌套调用自己的 `size:` 不是图标
/// 尺寸（`Icon(buildGlyph(d, size: 2))` 里那个），深度闸挡住这类误报。
///
/// 规则跑在 [blankNonCode] 剥过的副本上，参数里的 `)` 不会打乱深度；报告行号回
/// 原始 [src] 取（两份等长，偏移通用）。
List<String> _iconViolationsIn(String path, String src) {
  final code = blankNonCode(src);
  final out = <String>[];
  for (final head in _iconHead.allMatches(code)) {
    final span = _balancedArgs(code, head.end - 1);
    if (span == null) continue;
    final (argStart, argEnd) = span;
    final args = code.substring(argStart, argEnd);
    for (final m in _iconSize.allMatches(args)) {
      // 嵌套调用里的 `size:` 不归这次调用管。
      if (_depthAt(args, m.start) != 0) continue;
      final at = _lineAt(src, argStart + m.start); // 行号在两份源码上一致
      out.add('$path:${at.line}  图标尺寸字面量（改用 iconSm/Md/Lg）\n'
          '      ${at.text}');
    }
  }
  return out;
}

/// 间距类常量：名字里带 `Pad` / `Gap` / `Inset` / `Spacing` 的 `const`。
///
/// 为什么按名字收窄：实测扫描目录里 off-grid 的常量有 15 处，**只有 4 处是
/// 真间距**，其余是控件几何（`_trackHeight` 190）、比例（`_cellAspect` 0.78）、
/// 计数（`maxSlots` 14）甚至一个测试 id。全扫要付 11 条永久豁免注释，豁免一多
/// 就没人读了 —— 那是「守门测试绿但没人信」的另一条路。
///
/// 已知边界：把间距提成名字不含这四个词的常量（比如叫 `_k`）仍能逃。
/// 这条规则拦的是「顺手提成常量」的习惯，不是对抗性绕过 —— 要拦后者得做标识符
/// 解析，不划算。
/// **大小写不敏感**：真实的那处 `const inset = 3.0;` 是全小写，区分大小写会漏掉它。
///
/// 行首要写 `[ \t]*` 而**不是** `\s*`：`\s` 含换行，多行模式下 `^` 会在空行的
/// 行首先匹配，再把中间的空行一并吃掉 —— 匹配起点落到**空行**上，`_lineAt` 报出
/// 的行号也跟着上移，于是 `_ignoreReasonAt` 查错了行：声明上方隔两行的标记会被
/// 当成本行豁免。`[ \t]*` 只吃缩进，匹配起点稳落在声明自己那一行。
///
/// **已知边界（有意不处理）**：只认**字面** `const` + **数字** RHS，所以下面三种
/// 写法会逃 —— 它们拦的是「顺手把间距提成常量」，不是对抗性绕过：
///   - `final double _pad = 6;`（不是 `const`）；
///   - `const double _a = 1, _pad = 6;`（多声明符，第二项不落在行首、前面没有 `const`）；
///   - `static const double _pad = AppTokens.spaceXs / 2;`（RHS 是算式而非数字）。
final RegExp _constDecl = RegExp(
    r'^[ \t]*(?:static\s+)?const\s+(?:double\s+)?'
    r'(\w*(?:Pad|Gap|Inset|Spacing)\w*)\s*=\s*(-?[0-9][0-9.]*)\s*;',
    multiLine: true,
    caseSensitive: false);

/// 具名豁免标记。冒号后必须**有非空理由**。
final RegExp _ignoreMarker = RegExp(r'//\s*design-tokens-ignore:\s*(\S.*?)\s*$');

/// 查某一行（或紧邻上一行）有没有具名豁免，有则返回理由。
///
/// **必须在原始源码上查** —— 规则跑的是 `blankNonCode` 的副本，注释在那里已经
/// 是空格了。两份串等长，所以行号通用。
///
/// **已知边界（有意不处理）**：它按**行**在原始源码上找 marker，不做「这行是不是
/// 字符串内容」的判断 —— 于是「声明上一行的字符串内容里恰好写着
/// `// design-tokens-ignore: x`」能伪造一次豁免。要堵得让豁免判定也过一遍词法，
/// 但豁免标记**本身是注释**、必须看原文，与「规则看剥过的副本」不同源，本轮不做。
String? _ignoreReasonAt(String rawSrc, int line) {
  final lines = rawSrc.split('\n');
  for (final i in [line - 1, line - 2]) {
    if (i < 0 || i >= lines.length) continue;
    final m = _ignoreMarker.firstMatch(lines[i]);
    if (m != null) return m.group(1);
  }
  return null;
}

/// 豁免过的条目会打进日志 —— 让「故意不扫」看得见，而不是默不作声。
final List<String> spacingConstantWaivers = [];

List<String> _constantViolations(String path) =>
    _constantViolationsIn(path, File(path).readAsStringSync());

/// 扫一段源码里的**间距类常量**。拆出「读文件」这一步是为了能用临时文本单测 ——
/// [path] 只进报告、不参与判断（与 `_spacingViolationsIn` 同一套路）。
///
/// 与字面量规则同走**双轨**：规则跑在 [blankNonCode] 剥过的副本上 —— 否则一行
/// **被注释掉的** `// static const double _oldPad = 6;` 会被误报；而具名豁免标记
/// 是注释，必须回到原始 [src] 上查（见 `_ignoreReasonAt`）。两份串等长，行号通用。
List<String> _constantViolationsIn(String path, String src) {
  final code = blankNonCode(src);
  final out = <String>[];
  for (final m in _constDecl.allMatches(code)) {
    final name = m.group(1)!;
    final value = double.parse(m.group(2)!);
    if (_spacingOk(value)) continue;
    final at = _lineAt(src, m.start);
    final reason = _ignoreReasonAt(src, at.line);
    if (reason != null) {
      spacingConstantWaivers.add('$path:${at.line}  $name = $value —— $reason');
      continue;
    }
    out.add('$path:${at.line}  间距类常量的值不在节奏档上：'
        '$name = $value\n      ${at.text}\n'
        '      要么改引用已有令牌（spaceXxx / gapHair / padChipV / '
        'gapIconText / gapIconTextLg），要么加 '
        '`// design-tokens-ignore: <理由>` 说明它为什么不是设计间距');
  }
  return out;
}

/// 「阶梯」= 排版 / 图标 / 间距 / 光学 / 圆角 / 明度 alpha / 时长。
///
/// **排版按「声明类型」认，不按名字**：凡 `design_tokens.dart` 里声明为 `TextStyle`
/// 的常量一律算阶梯。用类型而不用一份手写名单，是因为名单本身会漂 —— 加一档角色
/// 令牌却忘了往名单里补，那条新令牌就静默逃过本检查，正是本检查要防的那类缺口
/// （`padChipV` 就是这么漏掉的）。类型跟声明走，加多少档都自动覆盖。
///
/// 其余按名字前缀认：`icon*` / `space*` / `gap*` / `pad*` / `radius*` / `dur*`，
/// 以及 `ink*Alpha`（文字明度两档）。
///
/// **不在内**（有意，不是遗漏）：配色（`bg*` / `surface*` / `ink*` / `danger` /
/// `success` / `holiday`）、玻璃配方（`blur*` / `glass*`）、弹簧与缩放
/// （`qSpring` / `pressScale` / `pillGrow`）、透镜配方（`lens*`，由
/// `liquid_lens_test` 等钉住）—— 它们不是阶梯，各自有别的用例盯着，或本身就是配方。
bool _isLadderToken(String type, String n) =>
    type == 'TextStyle' ||
    n.startsWith('icon') ||
    n.startsWith('space') ||
    n.startsWith('gap') ||
    n.startsWith('pad') ||
    n.startsWith('radius') ||
    n.startsWith('dur') ||
    n.startsWith('curve') ||
    (n.startsWith('ink') && n.endsWith('Alpha'));

void main() {
  test('角色令牌的尺寸与规格一致', () {
    void check(String name, TextStyle t, double size, FontWeight weight,
        [double? height]) {
      expect(t.fontSize, size, reason: '$name 的字号');
      expect(t.fontWeight, weight, reason: '$name 的字重');
      if (height != null) expect(t.height, height, reason: '$name 的行高');
    }

    check('ringClock', AppTokens.ringClock, 84, FontWeight.w800, 1.0);
    check('pageTitle', AppTokens.pageTitle, 28, FontWeight.w700);
    check('bigNumber', AppTokens.bigNumber, 24, FontWeight.w700);
    check('dialogTitle', AppTokens.dialogTitle, 20, FontWeight.w600);
    check('sectionTitle', AppTokens.sectionTitle, 18, FontWeight.w700);
    check('cellDate', AppTokens.cellDate, 18, FontWeight.w600, 1.15);
    check('cellDateSm', AppTokens.cellDateSm, 13, FontWeight.w600, 1.15);
    check('cellShift', AppTokens.cellShift, 12, FontWeight.w700, 1.15);
    check('titleStrong', AppTokens.titleStrong, 16, FontWeight.w700);
    check('labelStrong', AppTokens.labelStrong, 14, FontWeight.w700);
    check('rowPrimary', AppTokens.rowPrimary, 14, FontWeight.w500);
    check('rowSecondary', AppTokens.rowSecondary, 13, FontWeight.w400);
    check('labelSecondary', AppTokens.labelSecondary, 13, FontWeight.w600);
    check('microStrong', AppTokens.microStrong, 12, FontWeight.w700, 1.15);
    check('microLabel', AppTokens.microLabel, 12, FontWeight.w600);
    check('microText', AppTokens.microText, 12, FontWeight.w400);
    check('tinyLabel', AppTokens.tinyLabel, 11, FontWeight.w400, 1.15);

    // 图标三档。每项单列一行、各带 reason —— 早前这几组写成「手写枚举」
    // （`expect([a, b, c], [1, 2, 3])`），漏掉 `padChipV` 正是这么来的：加了
    // 令牌却忘了往枚举里补一项，断言照绿。逐项列出后，缺哪一项一眼可见。
    expect(AppTokens.iconSm, 16, reason: 'iconSm —— 小注 / 行内提示');
    expect(AppTokens.iconMd, 20, reason: 'iconMd —— 按钮内 / 列表项');
    expect(AppTokens.iconLg, 24,
        reason: 'iconLg —— 默认（IconTheme 也设成它）· 导航项');

    // 节奏：4px 栅格。
    expect(AppTokens.spaceXs, 4, reason: 'spaceXs');
    expect(AppTokens.spaceSm, 8, reason: 'spaceSm');
    expect(AppTokens.spaceMd, 12, reason: 'spaceMd');
    expect(AppTokens.spaceLg, 16, reason: 'spaceLg');
    expect(AppTokens.spaceXl, 20, reason: 'spaceXl');
    expect(AppTokens.space2xl, 24, reason: 'space2xl');
    expect(AppTokens.space3xl, 32, reason: 'space3xl');

    // 光学：一个控件内部两个元素的贴合。
    expect(AppTokens.gapHair, 2, reason: 'gapHair —— 发丝线 / 描边');
    expect(AppTokens.padChipV, 3, reason: 'padChipV —— 小胶囊 / 徽章上下内边距');
    expect(AppTokens.gapIconText, 6, reason: 'gapIconText —— 图标↔文字');
    expect(AppTokens.gapIconTextLg, 10,
        reason: 'gapIconTextLg —— 图标↔文字（大号）');

    expect(AppMotion.durRingEnter, const Duration(milliseconds: 650),
        reason: 'durRingEnter —— 响铃界面入场动画的一次性控制器（非背景光晕循环）');
    expect(AppMotion.durFast, const Duration(milliseconds: 120),
        reason: 'durFast —— 短促反馈（按下 / 淡入淡出）');
    expect(AppMotion.durMed, const Duration(milliseconds: 220),
        reason: 'durMed —— 常规过渡（展开 / 切换）');
    expect(AppMotion.durSlow, const Duration(milliseconds: 340),
        reason: 'durSlow —— 较慢的位移 / 形变过渡');
    expect(AppMotion.durGlassIn, const Duration(milliseconds: 300),
        reason: 'durGlassIn —— 玻璃浮层的入场（要够从容才看得清「凝聚」）');
    expect(AppMotion.durGlassOut, const Duration(milliseconds: 200),
        reason: 'durGlassOut —— 玻璃浮层的退场（比进场快，免得挡路）');
    expect(AppMotion.durSceneLight, const Duration(milliseconds: 720),
        reason: 'durSceneLight —— 圣诞卡暖窗的一次性点亮（只跑一遍，不循环）');
    expect(AppMotion.durCelebration, const Duration(milliseconds: 2600),
        reason: 'durCelebration —— 打开圣诞外观的一次性过场（disableAnimations 不播）');

    expect(AppTokens.inkMutedAlpha, 0.62,
        reason: '浅色最坏底 #F5F6FA 上 0.62 才到 4.70:1 过 AA（0.60 只有 4.33:1）');
    expect(AppTokens.inkFaintAlpha, 0.35,
        reason: '禁用/已完成档，有意低于 AA（见规格 §3.3）');
    // 曲线（批次 2，同值 + M3 三条新曲线）与新增时长令牌。
    expect(AppMotion.curveEnter, Curves.easeOutCubic, reason: 'curveEnter');
    expect(AppMotion.curveExit, Curves.easeInCubic, reason: 'curveExit');
    expect(AppMotion.curveOvershoot, Curves.easeOutBack, reason: 'curveOvershoot');
    expect(AppMotion.curveFade, Curves.easeOut, reason: 'curveFade');
    expect(AppMotion.curveStandard, const Cubic(0.2, 0, 0, 1),
        reason: 'curveStandard —— M3 标准曲线');
    expect(AppMotion.curveEmphasizedDecel, const Cubic(0.05, 0.7, 0.1, 1),
        reason: 'curveEmphasizedDecel —— M3 强调减速');
    expect(AppMotion.curveEmphasizedAccel, const Cubic(0.3, 0, 0.8, 0.15),
        reason: 'curveEmphasizedAccel —— M3 强调加速');
    expect(AppMotion.durSnackShort, const Duration(seconds: 2),
        reason: 'durSnackShort —— 无动作提示条停留');
    expect(AppMotion.durSnackLong, const Duration(seconds: 5),
        reason: 'durSnackLong —— 带动作提示条停留');
    expect(AppMotion.durAmbientCycle, const Duration(seconds: 26),
        reason: 'durAmbientCycle —— 流动背景循环周期');

    expect(AppTokens.pillOf(40),
        const BorderRadius.all(Radius.circular(20)));
  });

  test('AppSizes 令牌值与规格一致（批次 2 落地，零视觉）', () {
    expect(AppSizes.tapTargetMin, 48, reason: 'tapTargetMin —— D15 命中区下限（批次 4 换用）');
    expect(AppSizes.iconXl, 48, reason: 'iconXl —— 大图标（批次 3 换用）');
    expect(AppSizes.sizePillCompact, 36, reason: 'sizePillCompact —— 紧凑入口胶囊');
    expect(AppSizes.sizePill, 40, reason: 'sizePill —— GlassPill 默认');
    expect(AppSizes.sizePillTall, 44, reason: 'sizePillTall —— 高胶囊');
    expect(AppSizes.sizeSegment, 44, reason: 'sizeSegment —— GlassSegment 默认');
    expect(AppSizes.sizeButton, 56, reason: 'sizeButton —— GlassButton 默认');
    expect(AppSizes.sizeButtonCompact, 48, reason: 'sizeButtonCompact —— 编辑页保存');
    expect(AppSizes.sizeActionBar, 56, reason: 'sizeActionBar —— 操作条');
    expect(AppSizes.sizeNavCapsule, 64, reason: 'sizeNavCapsule —— 底栏胶囊');
    expect(AppSizes.sizeNavCapsuleShort, 52, reason: 'sizeNavCapsuleShort —— 短屏底栏胶囊');
    expect(AppSizes.dialogMaxWidth, 420, reason: 'dialogMaxWidth —— 弹窗最大宽');
    expect(AppSizes.strokeHair, 1, reason: 'strokeHair —— 发丝描边');
    expect(AppSizes.strokeThick, 2, reason: 'strokeThick —— 粗描边');
  });

  test('scaled：只动字号，字重与行高原样保留', () {
    // 日历格子按格子高度等比缩放三行字，缩放的是**字号**这一维；字重与行高
    // 是角色的身份，跟着一起变就等于格子里的字换了个角色。
    const base = AppTokens.cellShift;
    final big = AppTokens.scaled(base, 1.35);
    expect(big.fontSize, closeTo(base.fontSize! * 1.35, 1e-9));
    expect(big.fontWeight, base.fontWeight);
    expect(big.height, base.height);

    final small = AppTokens.scaled(AppTokens.tinyLabel, 0.9);
    expect(small.fontSize, closeTo(AppTokens.tinyLabel.fontSize! * 0.9, 1e-9));
    expect(small.fontWeight, AppTokens.tinyLabel.fontWeight);
    expect(small.height, AppTokens.tinyLabel.height);
  });

  test('自检覆盖了每一个阶梯令牌（漏一个就红）', () {
    // 批次 2 起阶梯分住两处：`design_tokens.dart` 的 `AppTokens` 与
    // `app_motion.dart` 的 `AppMotion`（时长 / 曲线 / 弹簧）。两份源码都要抽。
    final sources = <(String, String)>[
      ('AppTokens', File('lib/core/design_tokens.dart').readAsStringSync()),
      ('AppMotion', File('lib/core/app_motion.dart').readAsStringSync()),
    ];
    final testSrc = File('test/design_tokens_test.dart').readAsStringSync();

    // **已知边界（有意不处理）**：
    //   - 抽取正则只认 `static const`、且类型与名字之间**恰好一个空格** ——
    //     `static final TextStyle`（或两个空格）会静默逃过抽取，不会被要求断言；
    //   - `contains('AppTokens.$n')` 是「源码里出现过」的代理，不是「真的断言过」：
    //     排版那 15 条用的是 `check(...)` 而非 `expect(AppTokens.…)`，改成后者会让
    //     它们全部误报。故保留这份代理，只保证「名字被提到」，不保证「被比较」。
    // 类型也要捕获 —— 「排版」由声明类型（`TextStyle`）判定，而不是靠一份手写的
    // 令牌名单（见 `_isLadderToken`）。
    var total = 0;
    for (final (owner, src) in sources) {
      final names = RegExp(
              r'^\s*static const (double|TextStyle|Duration|Curve|SpringDescription) (\w+)\s*=',
              multiLine: true)
          .allMatches(src)
          .where((m) => _isLadderToken(m.group(1)!, m.group(2)!))
          .map((m) => m.group(2)!)
          .toList();
      expect(names, isNotEmpty, reason: '$owner 一个阶梯令牌都没抽到 —— 抽取的正则不对');
      total += names.length;
      final missing =
          names.where((n) => !testSrc.contains('$owner.$n')).toList();
      expect(missing, isEmpty,
          reason: '这些阶梯令牌没有自检断言，加令牌时漏了（$owner）：$missing');
    }
    expect(total, greaterThan(30), reason: '阶梯令牌总数异常：$total');
  });

  test('界面层不写数值', () {
    final offenders = <String>[];
    // 豁免清单只统计**真实界面文件**里命中的豁免：清一次，免得此前单测调用
    // `_constantViolationsIn` 留下的临时条目混进来。
    spacingConstantWaivers.clear();
    for (final dir in _scanDirs) {
      final d = Directory(dir);
      if (!d.existsSync()) {
        fail('扫描目录不存在：$dir —— 这条用例假定工作目录是 app/');
      }
      for (final e in d.listSync(recursive: true)) {
        if (e is! File || !e.path.endsWith('.dart')) continue;
        final path = e.path.replaceAll(Platform.pathSeparator, '/');
        offenders.addAll(_violations(path));
        offenders.addAll(_spacingViolations(path));
        offenders.addAll(_constantViolations(path));
      }
    }
    // 豁免是**故意不扫**，不能默不作声 —— 打进日志，让人一眼看见哪些地方被放过。
    if (spacingConstantWaivers.isNotEmpty) {
      // ignore: avoid_print
      print('间距类常量的具名豁免（design-tokens-ignore）：\n'
          '${spacingConstantWaivers.join('\n')}');
    }
    expect(offenders, isEmpty,
        reason: '界面层只能引用令牌，发现 ${offenders.length} 处字面量：\n'
            '${offenders.join('\n')}');
  });

  test('core/theme 纳入扫描，但配色层两文件显式豁免', () {
    // 扫描目录表里必须含 core/theme —— 少了它，这个目录的守门就静默消失。
    // 这一条断言专门钉住「扩范围」本身：把 core/theme 从 `_scanDirs` 里删掉，
    // 下面的 isEmpty 仍然会过（豁免是看文件的），只有这里会红。
    expect(_scanDirs, contains('lib/core/theme'));
    // 配色层本身：豁免（它们是颜色**定义**，不是颜色**用法** —— 主色板与中性
    // seed 本来就该写成字面量，扫它们等于要求令牌引用自己）。
    expect(_violations('lib/core/theme/app_colors.dart'), isEmpty);
    expect(_violations('lib/core/theme/app_theme.dart'), isEmpty);
    // 渲染件不豁免 —— bgBlob 已收进配色层，这个文件必须干净。
    expect(_violations('lib/core/theme/animated_background.dart'), isEmpty);
    // 用一段仿真文本钉住「豁免按文件、不按目录」：同目录的其余文件照扫。
    expect(
        _violationsIn('lib/core/theme/x.dart', 'const c = Color(0xFFB9BECF);'),
        hasLength(1));
  });

  test('间距扫描认得单参数写法（钉住空串放行那条）', () {
    // 回归钉：曾经因为 `_charBefore` 在位置 0 返回空串、过滤条件却不放行空串，
    // `EdgeInsets.all(2)` / `EdgeInsets.all(3)` 这类整个参数就是一个数字的写法
    // 会被静默跳过 —— 于是界面里的漏网字面量「测试是绿的」。
    const src = '''
Widget a() => Padding(padding: const EdgeInsets.all(2), child: c);
Widget b() => Padding(padding: const EdgeInsets.all(4), child: c);
Widget d() => SizedBox(width: 6);
Widget e() => const SizedBox(height: 8);
Widget f() => SizedBox(width: cellW - _cellInset * 2);
''';
    final hit = _spacingViolationsIn('synthetic.dart', src);
    expect(hit, hasLength(2), reason: hit.join('\n'));
    expect(hit[0], contains('2.0'));
    expect(hit[1], contains('6.0'));
  });

  // ── 三条整文件扫描规则的正反两面钉子 ──
  //
  // 这三条规则原先逐行跑，各有一个「值跨行时静默漏检」的洞（见 `_rules` 的注释）。
  // 每条都**正反两面**钉：正面是跨行写法必须报，反面是合法写法不得误报 ——
  // 只钉正面的话，把规则改成「一律不查」也能让用例过。

  test('图标规则整文件扫描：`size` 写在下一行也要报', () {
    const bad = '''
Icon(
  Icons.alarm,
  size: 28,
);
''';
    final hit = _violationsIn('synthetic.dart', bad);
    expect(hit, hasLength(1), reason: hit.join('\n'));
    expect(hit.single, contains('图标'));

    // 反面：同一写法改用令牌，不得误报。
    const good = '''
Icon(
  Icons.alarm,
  size: AppTokens.iconLg,
);
''';
    expect(_violationsIn('synthetic.dart', good), isEmpty);
  });

  test('图标规则走配对括号：参数里带函数调用也要报', () {
    // **旧行为已反转**：图标规则的参数部分曾写成 `Icon\([^)]*size:` ——
    // `[^)]*` **跨不过嵌套的 `)`**，于是 `Icon(getIcon(d), size: 28)` 这种
    // 「参数里带函数调用」的写法整条不匹配、静默漏检（v0.6.12 审查发现）。这跟
    // §3.2 修掉的 `SizedBox` 洞**是同一类**（当时把 `SizedBox`/`EdgeInsets` 从
    // `[^()]*` 换成配对括号，只有图标没跟着改）。现在 `_iconViolationsIn` 也走
    // `_iconHead` + `_balancedArgs`，下面钉住「买到的性质」。
    expect(_iconViolationsIn('t.dart', 'Icon(getIcon(d), size: 28)'),
        hasLength(1),
        reason: '嵌套调用之后的 size: 也要报 —— 本次修复买到的性质');
    // 汇总路径也要覆盖：`_violations`（经 `_violationsIn`）照样报它。
    expect(_violationsIn('t.dart', 'Icon(getIcon(d), size: 28)'), hasLength(1));

    // 反面：改用令牌，不得误报。
    expect(_iconViolationsIn('t.dart', 'Icon(Icons.x, size: AppTokens.iconMd)'),
        isEmpty);
    // 既有性质，别弄丢：直接数字照报。
    expect(_iconViolationsIn('t.dart', 'Icon(Icons.x, size: 28)'), hasLength(1));
    // 既有性质：`Icon(` 与 `size: 28` 分写两行照报（配对括号天然跨行）。
    expect(_iconViolationsIn('t.dart', 'Icon(\n  Icons.x,\n  size: 28,\n)'),
        hasLength(1));
    // 深度闸：嵌套调用自己的 `size:` 不是图标尺寸 —— 去掉 `_iconViolationsIn`
    // 里的 `_depthAt` 判据，这条立刻转红。
    expect(_iconViolationsIn('t.dart', 'Icon(buildGlyph(d, size: 2))'), isEmpty,
        reason: '嵌套调用里的 size 不是图标尺寸（深度闸）');
  });

  test('明度规则整文件扫描：链式跨行也要报', () {
    const bad = '''
final c = Theme.of(context)
    .colorScheme
    .onSurface
    .withValues(alpha: 0.5);
''';
    final hit = _violationsIn('synthetic.dart', bad);
    expect(hit, hasLength(1), reason: hit.join('\n'));
    expect(hit.single, contains('明度'));

    // 反面：改用 inkMuted / inkFaint，不得误报。
    const good = 'final c = AppTokens.inkMuted(context);';
    expect(_violationsIn('synthetic.dart', good), isEmpty);
  });

  test('字重规则整文件扫描：三元跨行也要报（copyWith 里不报）', () {
    // 正面：不在 copyWith 里的三元跨行 —— 逐行跑时 `fontWeight:` 那行没有
    // `FontWeight.`、`FontWeight.` 那行没有 `fontWeight:`，两边都漏。
    const bad = '''
Text('x', style: TextStyle(
  fontWeight: selected
      ? FontWeight.w700
      : FontWeight.w500,
));
''';
    final hit = _violationsIn('synthetic.dart', bad);
    expect(hit, hasLength(1), reason: hit.join('\n'));
    expect(hit.single, contains('字重'));

    // 反面：同样的三元放进 copyWith —— 一个角色内的刻意变化，合法、不得误报。
    // `copyWith(` 留在上一行，正是「行级豁免」会失手的地方。
    const good = '''
Text('x', style: AppTokens.tinyLabel.copyWith(
  fontWeight: selected
      ? FontWeight.w700
      : FontWeight.w500,
));
''';
    expect(_violationsIn('synthetic.dart', good), isEmpty);
  });

  // ── 间距扫描：带子 widget 的调用也要扫 ──
  //
  // **旧行为已反转**：`_spacingCall` 的参数部分曾写成 `[^()]*`，参数里一旦出现
  // 另一个括号就**整条跳过** —— 于是 `SizedBox(width: 6, child: Row(…))` 这种带
  // 子 widget 的写法里写多大的间距都不会被发现（v0.6.11 审查发现）。现在参数改用
  // 配对括号扫描（`_spacingHead` 认函数头 + `_balancedArgs` 按深度取参数）：字符串
  // 内容已由 `blankNonCode` 清成空格，参数里的 `)` 不会打乱深度，嵌套括号自然配平。

  test('节奏档集合与 space* 值一致，光学档与 0 不放行', () {
    // 允许集只从 AppTokens.rhythmScale 派生（防两处漂移）。
    expect(AppTokens.rhythmScale, const <double>[4, 8, 12, 16, 20, 24, 32]);
    expect(AppTokens.spaceXs, AppTokens.rhythmScale[0]);
    expect(AppTokens.spaceSm, AppTokens.rhythmScale[1]);
    expect(AppTokens.spaceMd, AppTokens.rhythmScale[2]);
    expect(AppTokens.spaceLg, AppTokens.rhythmScale[3]);
    expect(AppTokens.spaceXl, AppTokens.rhythmScale[4]);
    expect(AppTokens.space2xl, AppTokens.rhythmScale[5]);
    expect(AppTokens.space3xl, AppTokens.rhythmScale[6]);
    for (final optical in <double>[
      AppTokens.gapHair,
      AppTokens.padChipV,
      AppTokens.gapIconText,
      AppTokens.gapIconTextLg,
    ]) {
      expect(_spacingOk(optical), isFalse,
          reason: '光学档 $optical 必须写令牌，不能当裸数字放行');
    }
    expect(_spacingOk(0), isFalse, reason: '0 不放行');
    expect(_spacingOk(28), isFalse, reason: '档外值不放行');
    expect(_spacingOk(44), isFalse, reason: '档外值不放行');
    expect(_spacingOk(1), isTrue, reason: '1px 发丝线例外');
  });

  test('扩扫 5 项：EdgeInsetsDirectional / spacing: / SizedBox.square / fromSize / BorderSide.width', () {
    // 正例（每一项都要报；数字取不在节奏档里的 6 / 10 / 28）。
    expect(_spacingViolationsIn('t.dart',
        'EdgeInsetsDirectional.only(start: 6)'), hasLength(1));
    expect(_spacingViolationsIn('t.dart',
        'EdgeInsetsDirectional.fromSTEB(6, 8, 6, 8)'), hasLength(1));
    expect(_spacingViolationsIn('t.dart', 'Row(spacing: 10, children: [])'),
        hasLength(1));
    expect(_spacingViolationsIn('t.dart', 'Wrap(spacing: 8, runSpacing: 10)'),
        hasLength(1));
    expect(_spacingViolationsIn('t.dart', 'SizedBox.square(dimension: 6)'),
        hasLength(1));
    expect(
        _spacingViolationsIn('t.dart',
            'SizedBox.fromSize(size: const Size(6, 28))'),
        hasLength(2));
    expect(_spacingViolationsIn('t.dart', 'BorderSide(width: 1.6)'),
        hasLength(1));
    // 反例（令牌 / 允许值不得误报）。
    expect(_spacingViolationsIn('t.dart',
        'EdgeInsetsDirectional.only(start: AppTokens.spaceSm)'), isEmpty);
    expect(_spacingViolationsIn('t.dart', 'Row(spacing: AppTokens.spaceSm, children: [])'),
        isEmpty);
    expect(_spacingViolationsIn('t.dart', 'SizedBox.square(dimension: AppTokens.spaceSm)'),
        isEmpty);
    expect(_spacingViolationsIn('t.dart', 'SizedBox.fromSize(size: Size(w, h))'),
        isEmpty);
    expect(_spacingViolationsIn('t.dart', 'BorderSide(width: AppSizes.strokeHair)'),
        isEmpty);
    // 嵌套调用里的 spacing: 不算这一层（深度闸）。
    expect(_spacingViolationsIn('t.dart', 'Row(children: [Wrap(spacing: 10)])'),
        hasLength(1), reason: '嵌套的 Wrap 自己会被扫到，恰好 1 条');
  });

  test('带子 widget 的 SizedBox 也要扫', () {
    expect(
        _spacingViolationsIn('t.dart', 'SizedBox(width: 6, child: Text("x"))'),
        hasLength(1),
        reason: '带 child 的 SizedBox 必须照扫');
    expect(
        _spacingViolationsIn('t.dart', 'SizedBox(width: 4, child: Text("x"))'),
        isEmpty);
    // 保留原语义：算式里的数字不算间距值。
    expect(
        _spacingViolationsIn('t.dart',
            'SizedBox(width: cellW - _cellInset * 2, child: Text("x"))'),
        isEmpty,
        reason: '算式里的 2 不是间距值');
    // 嵌套两层也要能配平。
    expect(
        _spacingViolationsIn('t.dart',
            'SizedBox(width: 6, child: Center(child: Text("x")))'),
        hasLength(1));
    // 反面：子 widget 自己调用的参数不是这次调用的间距 —— 旧正则靠「有嵌套括号
    // 就整条跳过」挡住，现在靠 `_depthAt` 只扫深度 0 的数字。少了这道闸，下面
    // 这几个都会被误报（实测在现有代码里一次报出 15 处）。
    expect(
        _spacingViolationsIn(
            't.dart', 'SizedBox(width: 8, child: Text("x", overflow: 3))'),
        isEmpty,
        reason: '嵌套调用里的 3 不是间距');
    expect(
        _spacingViolationsIn('t.dart',
            'SizedBox(width: 12, child: BoxShadow(alpha: 0.35, blur: 2))'),
        isEmpty,
        reason: '嵌套调用里的 0.35 / 2 不是间距');
    // `EdgeInsets.symmetric` / `EdgeInsets.all` 两种形态都认得（`all` 那条在
    // 「间距扫描认得单参数写法」里钉过，这里补 `symmetric`）。
    expect(
        _spacingViolationsIn(
            't.dart', 'EdgeInsets.symmetric(horizontal: 6, vertical: 8)'),
        hasLength(1));
    // 调用没闭合（源码被截断）当成没有这次调用：既不报，也不能一路走到文件尾
    // 把后面的代码全当成参数（那样会误报）。
    expect(
        _spacingViolationsIn('t.dart', 'SizedBox(width: 6, child: Text("x")'),
        isEmpty,
        reason: '未闭合的调用跳过，不崩也不报');
  });

  // ── 间距类常量：提升成命名常量不能绕过扫描 ──
  //
  // 间距规则只看 `SizedBox` / `EdgeInsets` 的字面量参数；把 `6` 提成
  // `const double _innerPad = 6;` 再引用，数字本身就从参数位挪走了 —— 旧规则
  // 静默放行，等于给「顺手包一层常量」开了后门。下面两条把它堵上：规则**按名字
  // 收窄**到含 `Pad`/`Gap`/`Inset`/`Spacing` 的 `const`（大小写不敏感），并要求
  // 「真要保留 off-grid 值」必须**具名豁免**、且豁免要写清理由。

  test('间距类常量不再逃过扫描', () {
    // 名字带这四个词的常量要查
    expect(_constantViolationsIn('t.dart', 'static const double _extraPad = 6;'),
        hasLength(1));
    expect(
        _constantViolationsIn('t.dart', 'const double _fooSpacing = 2;'),
        hasLength(1));
    expect(_constantViolationsIn('t.dart', 'const inset = 3.0;'), hasLength(1));
    // 合法值不报
    expect(_constantViolationsIn('t.dart', 'static const double _aPad = 8;'),
        isEmpty);
    expect(_constantViolationsIn('t.dart', 'static const double _aGap = 1;'),
        isEmpty);
    // 名字不含这四个词的不查 —— 控件几何 / 比例不归间距管
    expect(_constantViolationsIn('t.dart', 'static const _trackHeight = 190.0;'),
        isEmpty);
    expect(_constantViolationsIn('t.dart', 'static const _aspect = 0.78;'),
        isEmpty);
    // 注释掉的声明不算
    expect(
        _constantViolationsIn('t.dart', '// static const double _oldPad = 6;'),
        isEmpty);
  });

  test('具名豁免：写了理由才豁免', () {
    expect(
        _constantViolationsIn('t.dart',
            '// design-tokens-ignore: 命中区推导值\nstatic const double _hitPad = 6;'),
        isEmpty,
        reason: '带理由的标记应当豁免');
    expect(
        _constantViolationsIn('t.dart',
            'static const double _hitPad = 6; // design-tokens-ignore: 同行也行'),
        isEmpty);
    expect(
        _constantViolationsIn(
            't.dart', '// design-tokens-ignore:\nstatic const double _hitPad = 6;'),
        hasLength(1),
        reason: '只有标记没理由不算数');
    expect(
        _constantViolationsIn('t.dart',
            '// design-tokens-ignore: 隔了两行\n\n\nstatic const double _hitPad = 6;'),
        hasLength(1),
        reason: '豁免只作用于紧邻的上一行或同一行');
  });

  // ── 扫描器自身的「已知边界」：也用能失败的用例钉住 ──
  //
  // 上面各条钉的是「会怎么报」；这一组钉的是**扫描器边界本身**（有意不处理的
  // 写法）。两条行为都是有意为之，将来一次「顺手重构」就可能把洞悄悄开大。
  // 每条都写成能失败的用例 —— 把对应实现改成相反的极端行为，用例会红。

  test('字面量扫描边界：注释与字符串内容不参与扫描', () {
    // **旧行为已反转**：扫描器曾读原始源码，注释里的 `fontSize: 10` 也会被报
    // （上一轮的设计，当时的理由是「跳过注释需要词法分析，本轮不做」）。那让
    // 「注释里不能提及被禁模式」成了一条没法长期维持的约定 —— 有人把基线值写进
    // 注释说明问题，构建就红了。那是**误报**，不是漏检。现在规则跑 `blankNonCode`
    // 剥过的副本（注释与字符串内容已成等长空格），二者里的字面量一律不报。
    //
    // 这条从**正面**钉住新语义：把实现改回「读原始源码」，下面几个 `isEmpty`
    // 立刻转红。**具名豁免标记仍是注释**，所以豁免判定必须回原始源码查 ——
    // 这个「规则看剥过的副本、豁免看原文」的双轨结构见 `_violationsIn`。
    const legacy = '''
// 历史遗留写法示例：fontSize: 10
Widget a() => const SizedBox.shrink();
''';
    expect(_violationsIn('synthetic.dart', legacy), isEmpty);

    // 行注释 / 块注释 / 单双引号字符串 / 跨行三引号字符串，内容都不参与扫描。
    expect(_violationsIn('t.dart', '// 基线是 fontSize: 10\n'), isEmpty);
    expect(_violationsIn('t.dart', '/*\n fontSize: 10\n*/\n'), isEmpty);
    expect(_violationsIn('t.dart', "Text('fontSize: 10');"), isEmpty);
    expect(_violationsIn('t.dart', 'Text("Color(0xFFFFFFFF)");'), isEmpty);
    expect(_violationsIn('t.dart', "Text('''\nfontSize: 10\n''');"), isEmpty);
    // 原始字符串内容同样清。
    expect(_violationsIn('t.dart', "Text(r'fontSize: 10');"), isEmpty);

    // 但真代码照报。
    expect(_violationsIn('t.dart', 'Text(x, style: TextStyle(fontSize: 10));'),
        hasLength(1));
    // 字符串里含 `//` 不能把后面的代码当成注释吞掉（否则会漏检真代码 ——
    // 那是把误报修成漏检，比原来更糟）。
    const src =
        "Text('https://example.com');\nText(x, style: TextStyle(fontSize: 10));";
    expect(_violationsIn('t.dart', src), hasLength(1),
        reason: '字符串里的 // 不得吞掉紧随其后的代码');

    // ── 原始字符串：结束引号前的 `\` 不转义，后面的真代码**不得**被吞掉 ──
    //
    // `r'a\'` 是合法 Dart（内容是 `a\`）。若照普通字符串「跳转义」，扫描器会
    // 以为引号没结束、一路吞到下一个引号或文件尾 —— 把中间的真代码静默清成
    // 空格，那是**漏检**。下面这条钉住「后面的 fontSize: 10 照报」。
    const rawBackslash = r"var s = r'a\'; var t = TextStyle(fontSize: 10);";
    final rawHit = _violationsIn('t.dart', rawBackslash);
    expect(rawHit, hasLength(1), reason: rawHit.join('\n'));
    expect(rawHit.single, contains('字号'));
    // 反面：普通字符串里的转义行为**不变** —— `'a\\'` 是两个字符 `a\`，
    // `\\` 吃掉的是反斜杠而不是引号，字符串正常结束，后面真代码照报。
    const escaped = r"var s = 'a\\'; var t = TextStyle(fontSize: 10);";
    expect(_violationsIn('t.dart', escaped), hasLength(1));

    // ── 块注释可嵌套：内层注释的正文不得被当成代码露出来 ──
    //
    // `/* a /* b */ fontSize: 10 */` 整体是一段注释（内层 `/* b */` 配对后
    // 仍在注释内）。若用 `indexOf('*/')` 停在第一个 `*/`，`fontSize: 10` 就
    // 会露成代码、被**误报** —— 正是本任务要消掉的那一类。
    expect(_violationsIn('t.dart', '/* a /* b */ fontSize: 10 */'), isEmpty);
    // 单层块注释（既有行为）照旧不报。
    expect(_violationsIn('t.dart', '/* fontSize: 10 */'), isEmpty);
    // 嵌套注释**结束之后**的真代码照报 —— 别把嵌套修成「一路吞到文件尾」。
    expect(_violationsIn('t.dart', '/* a /* b */ c */ TextStyle(fontSize: 10);'),
        hasLength(1));
  });

  test('字重扫描边界：条件表达式里带函数调用会漏（要修需括号感知解析）', () {
    // 字重正则把 `)` `,` `;` 当作值的边界（见 `_rules` 注释）。所以
    // `fontWeight: f(x) ? …` 里那个 `)` 会提前终止值的扫描、匹配不到后面的
    // `FontWeight.` —— 这是**已知边界**：要修需要括号感知的解析，本轮不做。
    // 这条钉住「它确实会漏」，免得将来有人把它当成「已经能处理」而据此清理
    // 代码里其实没被覆盖的写法。
    const src = '''
Text('x', style: TextStyle(
  fontWeight: heavy(x) ? FontWeight.w700 : FontWeight.w500,
));
''';
    final weight =
        _violationsIn('synthetic.dart', src).where((v) => v.contains('字重'));
    expect(weight, isEmpty,
        reason: '条件表达式里带函数调用时字重应当漏检（已知边界）');
  });

  test('时长规则边界：只认 milliseconds，seconds 会漏（已知边界）', () {
    // 时长规则是 `Duration\(milliseconds:\s*[0-9]`（见 `_rules`）—— `seconds:` /
    // `microseconds:` 一律不匹配。树里已真有这种写法
    //（`lib/core/widgets/glass_snackbar.dart` 的 `Duration(seconds: 2)`），本轮
    // 有意不收进令牌、也不扩规则。这条钉住「它确实会漏」，免得将来有人把它当成
    // 「已经能处理」而据此清理代码里其实没被覆盖的写法。
    expect(_violationsIn('t.dart', 'const d = Duration(seconds: 2);'), isEmpty,
        reason: 'seconds: 不在时长规则内（已知边界，非本轮范围）');
    // 反面：`milliseconds` 写法照报 —— 别把边界修成「时长一律不查」。
    expect(_violationsIn('t.dart', 'const d = Duration(milliseconds: 250);'),
        hasLength(1));
  });

  // ── 令牌规格（本文件原有的一组，随守门测试一并保留）──
  //
  // 这一组盯的是色板 / 圆角 / 玻璃配方 / WCAG 对比度这些**数值本身**，
  // 与上面两条（角色令牌尺寸、界面层字面量）是同一职责的两半，不要删。

  test('圆角/间距/模糊令牌为预期档位', () {
    expect(AppTokens.radiusHair, 2);
    expect(AppTokens.radiusS, 12);
    expect(AppTokens.radiusM, 16);
    expect(AppTokens.radiusL, 22);
    expect(AppTokens.radiusXL, 28);
    expect(AppTokens.blurCard, 18);
    expect(AppTokens.blurPanel, 24);
  });

  test('中性背景与语义色非空且区分明暗', () {
    expect(AppTokens.bgLight, isNot(equals(AppTokens.bgDark)));
    expect(AppTokens.inkLight, isNot(equals(AppTokens.inkDark)));
    expect(AppTokens.danger, const Color(0xFFE53935));
    // 批次 4a 新增的危险 / 警告 / 遮罩 / 状态层令牌（D19）。
    expect(AppTokens.dangerSolid(AppTokens.danger), const Color(0xFFDB211C),
        reason: 'dangerSolid 压深到 0.92 端压白 4.55:1 的 HSL 步进停点');
    expect(AppTokens.onDanger(AppTokens.dangerSolid(AppTokens.danger)),
        Colors.white);
    expect(AppTokens.dangerInkLight, const Color(0xFFD9201C));
    expect(AppTokens.dangerInkDark, const Color(0xFFE74743));
    expect(AppTokens.warningLight, const Color(0xFFB45309));
    expect(AppTokens.warningDark, const Color(0xFFF0A030));
    expect(AppTokens.onWarningLight, const Color(0xFFFFFFFF));
    expect(AppTokens.onWarningDark, const Color(0xFF1A1A1A));
    expect(AppTokens.warningContainerLight, const Color(0xFFFFF4D6));
    expect(AppTokens.warningContainerDark, const Color(0xFF3D2A08));
    expect(AppTokens.onWarningContainerLight, const Color(0xFF5C3B00));
    expect(AppTokens.onWarningContainerDark, const Color(0xFFFFE0A6));
    expect(AppTokens.scrim, const Color(0x73000000));
    expect(AppTokens.stateFocusAlpha, 0.10);
    expect(AppTokens.statePressedAlpha, 0.10);
    expect(AppTokens.stateDraggedAlpha, 0.16);
    expect(AppTokens.disabledContainerAlpha, 0.12);
    expect(AppTokens.disabledContentAlpha, 0.38);
  });

  test('实心面：白字在渐变两端、两档底色上都过 AA（5 个主题色）', () {
    // 2026-10-15 用户从三条对照路里选了 ②「字白 + 压深收手」：实心面（主按钮 /
    // 弹窗动作钮 / 导航选中 / 分段器滑块 / 悬浮按钮 / 开关 / 勾选块 / 液态档玻璃滴）
    // 走 `solidAccent` 压深，字一律白。
    //
    // **这条钉的就是那件事**：原主色配白字，teal 2.63 / orange 2.55 / rose 4.09，
    // 三颗都到不了 AA（而用户自己用的就是 teal）；而且旧渐变是半透明的
    // （0.85 → 0.50），压在白卡上连 primary 的尽头都只有 2.1:1。
    const bgLight = Color(0xFFF5F6FA);
    const bgDark = Color(0xFF16161E);
    for (final accent in AppColors.accentPalette) {
      final g = AppTokens.accentGradient(accent);
      for (final stop in g.colors) {
        expect(stop.a, greaterThanOrEqualTo(0.9),
            reason: '$accent：实心面不能是半透明的 —— 白字会在浅底色上读不出来');
        for (final bg in <Color>[bgLight, bgDark]) {
          expect(_wcagContrast(Colors.white, _over(stop, bg)),
              greaterThanOrEqualTo(4.5),
              reason: '$accent 的白字在 ${stop.a} 这一端（底色 $bg）不达 AA');
        }
      }
    }
  });

  test('压深「刚好够」：过 AA 就停，本来就够的主色一个像素都不许动', () {
    // v0.11.22 的收口。旧规则是**一律**把主色明度 ×0.62 —— 不问原来多深。
    // 默认那颗蓝配白字本来就有 5.26:1，被砍成 11.35:1，浅色档下那块面看着就是
    // 一块黑（用户 2026-10-15 真机：「太暗了」「胶囊的颜色之前浅一点挺好看的」）。
    // 真正需要压的只有 teal（2.63）与 orange（2.55）。
    for (final accent in AppColors.accentPalette) {
      final solid = AppTokens.solidAccent(accent);
      final before = HSLColor.fromColor(accent);
      final after = HSLColor.fromColor(solid);

      expect(after.hue, closeTo(before.hue, 1), reason: '$accent 的色相不该被改掉');
      expect(after.lightness, lessThanOrEqualTo(before.lightness + 1e-9),
          reason: '$accent 只该压深、不该变亮');

      if (_whiteFitsOnSolid(accent)) {
        // 本来就够 —— 不许再压。
        expect(solid, accent, reason: '$accent 本来就过 AA，不该再压一档');
      } else {
        expect(_whiteFitsOnSolid(solid), isTrue, reason: '$accent 压完必须过 AA');
        // **「刚好够」的鉴别力全在这一条**：再亮 2% 就不该过。
        // 仍然过 ⇒ 压过头了（旧的 ×0.62 就是压过头的极端情形）。
        expect(
            _whiteFitsOnSolid(
                after.withLightness(after.lightness + 0.02).toColor()),
            isFalse,
            reason: '$accent 压过头了：再亮 2% 白字照样过线');
      }
    }
  });

  test('玻璃配方随明暗变化（暗色更淡）', () {
    final lightTop = AppTokens.glassTint(false, true).first;
    final darkTop = AppTokens.glassTint(true, true).first;
    expect(lightTop.a, greaterThan(darkTop.a));
  });

  test('navBorder 亮色为深描边、暗色为白描边', () {
    final light = NavTokens.navBorder(false);
    final dark = NavTokens.navBorder(true);
    expect(light.r, lessThan(0.3)); // 深色
    expect(dark.r, greaterThan(0.9)); // 白
    expect(light.a, greaterThan(0.08));
  });

  test('导航选中项的字色：压在那块实心面上必须过 AA（5 个主题色 × 两档主题）', () {
    // ⚠️ **这条以前是「假的绿」**：它把滑块模拟成「主色与底色按 60% 混合」的
    // **半透明**面，于是 `navForeground` 在浅色档返回近黑字一直是"对"的。
    // v0.11.21 把滑块换成不透明 + 压深，谁也没回来改这里 —— 浅色档下实测
    // `#111118` 压在 `#1925AC` 上 = **1.66:1**（用户 2026-10-15 一眼看出来）。
    //
    // 判据改成按**真正画出来的那一层**算：底就是 `solidAccent`（与那个常量同源），
    // 两档主题都得过 —— 因为这块底在两档下是同一个颜色。
    const bgLight = Color(0xFFF5F6FA);
    const bgDark = Color(0xFF16161E);
    for (final accent in AppColors.accentPalette) {
      final surface = AppTokens.solidAccent(accent);
      final ink = NavTokens.navForeground(accent);
      for (final stop in <Color>[
        surface,
        surface.withValues(alpha: 0.92),
      ]) {
        for (final bg in <Color>[bgLight, bgDark]) {
          expect(_wcagContrast(ink, _over(stop, bg)), greaterThanOrEqualTo(4.5),
              reason: '$accent：导航选中项的字压在实心块上（底色 $bg）不达 AA');
        }
      }
    }
  });

  test('onSolid：任何底色上的文字对比度都 ≥ 4.5', () {
    // 白/黑两条对比度曲线在亮度 0.179 处交叉，交叉点上各是 4.58:1 ——
    // 所以「取对比度高的一侧」对**任何**底色都能过 AA。
    // **盘的 16 颗直接引用 `kShiftPalette`，别手抄一遍** —— 手抄的那份迟早与盘
    // 走岔（这一版从 8 颗扩到 16 颗就是这么发现的：原来这里写着 8 个字面量）。
    // 这一条**不会**给新预设添负担：`max(对白, 对黑)` 的最小值落在亮度 0.179 处、
    // 恒 ≥ 4.58:1，任何底色都过（见上面那两行注释）。
    final samples = <Color>[
      for (final c in kShiftPalette) Color(c),
      const Color(0xFFFFFFFF),
      const Color(0xFF000000),
    ];
    for (final bg in samples) {
      expect(_wcagContrast(AppTokens.onSolid(bg), bg), greaterThanOrEqualTo(4.5),
          reason: '底色 $bg 上取到的文字色不可读');
    }
    for (final accent in AppColors.accentPalette) {
      expect(_wcagContrast(AppTokens.onSolid(accent), accent),
          greaterThanOrEqualTo(4.5),
          reason: '主题色 $accent 上取到的文字色不可读');
    }

    // 钉住几个具体选择：只断言「对比度够」的话，把实现换成恒定白字仍然
    // 会在橙、绿、灰上失败，但在蓝紫上会通过 —— 那说明它没在按底色选。
    expect(AppTokens.onSolid(const Color(0xFF4C8DFF)), Colors.black);
    expect(AppTokens.onSolid(const Color(0xFF7A5CFF)), Colors.black);
    expect(AppTokens.onSolid(const Color(0xFF9AA0B4)), Colors.black);
    expect(AppTokens.onSolid(const Color(0xFFFF9F0A)), Colors.black);
    expect(AppTokens.onSolid(const Color(0xFF5A5F73)), Colors.white);
  });

  // ── 底栏边光的**数值**（用户报的是亮度，结构守住了不算守住）─────────────

  test('底栏边光：深色是一层 0.42 的白、浅色是一道暗线（不是白线）', () {
    // 2026-11-05 用户报「深色底栏边缘太亮、刺眼；浅色尤其上边看不清」。根因是
    // 两圈边光叠了一层（见 `liquid_track.dart` 的注释），改法是拆掉一圈 + 把
    // 剩下这圈的亮度从 0.92 收到 0.42、浅色的白线换成 ink 暗线。
    //
    // 为什么数值也要守：全 app 只有这一处画底栏的边光，把 0.42 改回 0.92 是
    // 「一行手滑」，而它换来的就是那条 202 级的白光 —— 结构用例（`if (!refract)`）
    // 对此一言不发。像素合成值由 `glass_refraction_test.dart` 的「底栏边光亮度」
    // 那条按真组件渲出来量（深色差 122±4、浅色压暗 85±4），这里守的是原料。
    final List<Color> dark = CapsuleEdgeTokens.capsuleEdgeRim(true);
    final List<Color> light = CapsuleEdgeTokens.capsuleEdgeRim(false);
    expect(dark, hasLength(2), reason: '边光只有「上端亮、下端收」两个停靠点');
    expect(light, hasLength(2));

    expect(dark.first.a, closeTo(0.42, 0.02),
        reason: '深色上端现在是 ${dark.first.a}。0.92 就是 v0.12.9 那条 202 级的白光'
            '（真机上沿 249 压在 47 的底色上）—— 用户报「刺眼」的原样');
    expect(light.first.a, closeTo(0.18, 0.02),
        reason: '浅色上端现在是 ${light.first.a}');

    // 浅色上端必须**比底色暗**：浅色玻璃的边靠「接触阴影」读，不靠高光。
    expect(
      light.first.computeLuminance(),
      lessThan(AppTokens.bgLight.computeLuminance()),
      reason: '浅色上端又变回亮色了 —— 白线压在 239 的近白底上读不出来，'
          '用户原话「浅色尤其上边看不清」（改前只有 5~11 级落差）',
    );
    // 深色上端反过来：它是一层白光，必须比底色亮。
    expect(
      dark.first.computeLuminance(),
      greaterThan(AppTokens.bgDark.computeLuminance()),
      reason: '深色上端掉到了底色以下 —— 深色玻璃的边是高光，不是阴影',
    );

    // 别把别的令牌直接拿过来当这个 alpha（0.42 / 0.18 是按 202 → 122 与
    // 5~11 → 85 这两笔实测账量出来的，不是随手借一个数）。
    for (final double other in <double>[
      AppMotion.lensStretch,
      AppMotion.lensSquash,
      AppMotion.lensVelocityRef / 1000,
    ]) {
      expect(dark.first.a, isNot(closeTo(other, 0.01)),
          reason: '$other 是别处的令牌值 —— 边光的 alpha 是量出来的，不是借来的');
      expect(light.first.a, isNot(closeTo(other, 0.01)));
    }
  });
}
