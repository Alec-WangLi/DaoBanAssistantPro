// app/tool/visual/visual_invariant_test.dart
//
// **矩阵不变量护栏（阻断项）**：在设备矩阵（device_matrix.dart）× App 自管
// 字号四档 × 中 / 英 × 浅 / 深（深色只跑关键页）上，逐屏断言：
//
//   ① 无 RenderFlex / 布局溢出（`failOnOverflow`，溢出即硬失败，无基线）；
//   ② 文字不被静默截断 / 不铺得比可读行宽更开（`truncatedParagraphs` /
//      `overlongLines`，口径同 `text_fit_guard_test.dart`）；
//   ③ 触控目标 ≥ 48dp（`androidTapTargetGuideline`，Flutter 官方 Android 口径）；
//   ④ 文字对比度（`textContrastGuideline`，口径同 `contrast_audit_test.dart`）。
//
// ②③④ 的**既有存量问题**登记在 `known_defects.json`（按屏 × 类别 × 签名 +
// 单配置最大出现次数；签名带量级：截断方式 / 框高差、点击目标实测尺寸、
// 对比度 0.1 粒度桶）。判据：
//   - 新签名（新增缺陷 / 尺寸或对比度恶化到新量级）→ 红；
//   - 同一签名在某配置里出现次数超过基线 → 红；
//   - 基线里的签名在整套矩阵里一次都没再出现 → 红（提示已修复，去更新基线）。
//
// 覆盖范围（不悄悄砍覆盖）：
//   - `text_fit_guard_test.dart` 继续覆盖**全部 104 屏**（既有档位 + 393/411
//     新增 6 条配置）。
//   - 本文件把「矩阵 × 四档字号 × 中英」的完整交叉铺在 10 个核心屏上；
//     浅色全量；深色只跑 5 个主视觉页（对比度/配色变化的主战场；其余 104 屏
//     的深色对比度由 `contrast_audit_test.dart` 每日巡场覆盖）。耗时与理由
//     见 `docs/decisions/ui-rules.md` 视觉工装矩阵条与 `work/notes/visual-matrix/report.md`。
//
// 生成 / 更新基线（只允许在「对当前代码的完整运行」后做，并人审 diff）：
//   VISUAL_BASELINE_UPDATE=1 bash tools/flutter-test.sh --no-pub tool/visual/visual_invariant_test.dart
//
// ⚠️ 口径限制：
//   - 这是 **App 自管字号**（AppFontSize → TextScaler.linear），**不是 Android
//     系统字号**；系统字号与原生小组件归 Android JVM 层（app/android/.../test）。
//   - 像素金样只认 Linux CI（见 golden_screens_test.dart），本文件是跨平台
//     结构 / 语义不变量，Windows 本机与 Linux CI 都应绿。

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shiftassistantpro/core/clock.dart' show appNow;
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/state/app_settings.dart';

import '../../test/support/fixed_clock.dart';
import 'visual_harness.dart';
import 'visual_screens.dart';

/// 核心受测屏：矩阵 × 四档字号 × 中英（浅色全量）。
const List<String> kInvariantCoreSlugs = <String>[
  '00_home_shell',
  '01_calendar',
  '02_editor',
  '03_management',
  '04_template_picker',
  '05_todos',
  '06_alarm',
  '07_profile',
  '08_ringing',
  '18_help_center',
];

/// 深色必要性页面：主视觉 / 配色与对比度最集中的 5 屏（× 四档字号 × 中英）。
const List<String> kInvariantDarkSlugs = <String>[
  '00_home_shell',
  '01_calendar',
  '05_todos',
  '06_alarm',
  '07_profile',
];

/// 基线文件路径（相对 `app/`，与 flutter test 的工作目录一致）。
const String kKnownDefectsPath = 'tool/visual/known_defects.json';

/// 单条不变量发现（规范化签名 + 人读明细）。
class InvariantIssue {
  const InvariantIssue(this.signature, this.detail);
  final String signature;
  final String detail;
}

/// slug → kind（tap/contrast/text）→ 签名 → 单配置最大出现次数。
typedef DefectTally = Map<String, Map<String, Map<String, int>>>;

String _normNum(double v) {
  if (v == v.roundToDouble()) return v.toStringAsFixed(0);
  return v.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
}

String _normSpace(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();

String _sizeToken(String raw) {
  final parts = raw.split(',').map((e) => double.parse(e.trim())).toList();
  return '${_normNum(parts[0])}x${_normNum(parts[1])}';
}

/// 从 guideline 的节点描述里取稳定主体（优先 tooltip / label，其次去噪描述）。
String _nodeSubject(String descriptor) {
  final m = RegExp(r'(?:tooltip|label): "([^"]*)"').firstMatch(descriptor);
  if (m != null) return _normSpace(m.group(1)!);
  var s = descriptor;
  s = s.replaceAll(RegExp(r'Rect\.fromLTRB\([^)]*\)'), '');
  s = s.replaceAll(RegExp(r'SemanticsNode#\d+'), '');
  s = s.replaceAll(RegExp(r'traversalParentIdentifier: [^,)]+'), '');
  return _normSpace(s);
}

/// 解析 `androidTapTargetGuideline` 的失败原因 → 稳定签名（含实测尺寸量级）。
List<InvariantIssue> parseTapFailures(String? reason) {
  if (reason == null || reason.isEmpty) return const <InvariantIssue>[];
  final issues = <InvariantIssue>[];
  final re = RegExp(
    r'^SemanticsNode#\d+\(([^\n]*)\): expected tap target size of at least '
    r'Size\(([^)]*)\), but found Size\(([^)]*)\)\s*$',
    multiLine: true,
  );
  for (final m in re.allMatches(reason)) {
    final subject = _nodeSubject(m.group(1)!);
    final min = _sizeToken(m.group(2)!);
    final found = _sizeToken(m.group(3)!);
    issues.add(InvariantIssue(
      'tap|$subject|min=$min|found=$found',
      '点击目标 $found（应 ≥$min）「$subject」',
    ));
  }
  return issues;
}

/// 解析 `textContrastGuideline` 的失败原因 → 稳定签名（对比度按 0.1 下取整桶）。
List<InvariantIssue> parseContrastFailures(String? reason) {
  if (reason == null || reason.isEmpty) return const <InvariantIssue>[];
  final issues = <InvariantIssue>[];
  final re = RegExp(
    r'^SemanticsNode#\d+\(([^\n]*)\):\s*\n'
    r'Expected contrast ratio of at least ([0-9.]+) but found ([0-9.]+) '
    r'for a font size of ([0-9.]+)\.',
    multiLine: true,
  );
  for (final m in re.allMatches(reason)) {
    final subject = _nodeSubject(m.group(1)!);
    final min = _normNum(double.parse(m.group(2)!));
    final found = double.parse(m.group(3)!);
    final bucket = ((found * 10 + 1e-9).floorToDouble()) / 10;
    final font = _normNum(double.parse(m.group(4)!));
    issues.add(InvariantIssue(
      'contrast|$subject|min=$min|font=$font|found<=${bucket.toStringAsFixed(1)}',
      '对比度 ${found.toStringAsFixed(2)}（应 ≥$min，字号 $font）「$subject」',
    ));
  }
  return issues;
}

/// 把 Flutter 的 `A RenderFlex overflowed by 6.0 pixels on the bottom.` 规范化成
/// 带量级签名（溢出像素 + 方向）；恶化（像素变大）或换方向都会变成新签名。
InvariantIssue normalizeOverflow(String rawLine) {
  final norm = _normSpace(rawLine);
  final m = RegExp(r'overflowed by ([0-9.]+) pixels on the (\w+)').firstMatch(norm);
  if (m != null) {
    return InvariantIssue(
      'overflow|RenderFlex|${_normNum(double.parse(m.group(1)!))}px|${m.group(2)}',
      norm,
    );
  }
  return InvariantIssue('overflow|raw|$norm', norm);
}

/// 把 `truncatedParagraphs` / `overlongLines` 的命中行规范化成带量级签名。
List<InvariantIssue> normalizeTextHits(Iterable<String> hits) {
  final issues = <InvariantIssue>[];
  for (final raw in hits) {
    final hit = raw.trim();
    if (hit.isEmpty) continue;
    if (hit.startsWith('方式 1')) {
      final text = RegExp(r'「(.*)」').firstMatch(hit)?.group(1) ?? hit;
      issues.add(InvariantIssue('text|maxlines|$text', '段落按 maxLines 截断「$text」'));
      continue;
    }
    if (hit.startsWith('方式 2')) {
      final text = RegExp(r'「(.*)」').firstMatch(hit)?.group(1) ?? hit;
      final nums = RegExp(r'需要 ([0-9.]+)，只拿到 ([0-9.]+)').firstMatch(hit);
      if (nums != null) {
        final need = double.parse(nums.group(1)!);
        final have = double.parse(nums.group(2)!);
        final over = (need - have).ceil();
        issues.add(InvariantIssue(
          'text|container|$text|over>=${over}dp',
          '容器裁短「$text」：需要 ${need.toStringAsFixed(1)}，只拿到 ${have.toStringAsFixed(1)}（差 $over dp）',
        ));
      } else {
        issues.add(InvariantIssue('text|container|$text', hit));
      }
      continue;
    }
    if (hit.startsWith('最宽一行')) {
      final text = RegExp(r'「(.*)」').firstMatch(hit)?.group(1) ?? hit;
      final w = double.tryParse(
              RegExp(r'最宽一行 ([0-9.]+)').firstMatch(hit)?.group(1) ?? '') ??
          0;
      final over = (w - kMaxReadableLineWidth).ceil();
      issues.add(InvariantIssue(
        'text|overlong|$text|over>=${over}dp',
        '一行铺得超过可读行宽：${w.toStringAsFixed(1)}（上限 ${kMaxReadableLineWidth.toStringAsFixed(0)}，超 $over dp）「$text」',
      ));
      continue;
    }
    // 未知命中格式：原样作签名（宁可红，不吞）。
    issues.add(InvariantIssue('text|raw|$hit', hit));
  }
  return issues;
}

void _recordTally(DefectTally tally, String slug, String kind,
    List<InvariantIssue> issues) {
  if (issues.isEmpty) return;
  final perSig = <String, int>{};
  for (final i in issues) {
    perSig[i.signature] = (perSig[i.signature] ?? 0) + 1;
  }
  final byKind = tally.putIfAbsent(slug, () => <String, Map<String, int>>{});
  final existing = byKind.putIfAbsent(kind, () => <String, int>{});
  for (final e in perSig.entries) {
    if ((existing[e.key] ?? 0) < e.value) existing[e.key] = e.value;
  }
}

/// 比较实际与基线：返回新增/恶化 + 已消失（已修复）的键。
({List<String> newOrWorse, List<String> fixed}) diffKnownDefects(
  DefectTally actual,
  DefectTally baseline,
) {
  final newOrWorse = <String>[];
  final fixed = <String>[];
  final allSlugs = <String>{...actual.keys, ...baseline.keys}.toList()..sort();
  for (final slug in allSlugs) {
    final kinds = <String>{
      ...?actual[slug]?.keys,
      ...?baseline[slug]?.keys,
    }.toList()..sort();
    for (final kind in kinds) {
      final a = actual[slug]?[kind] ?? const <String, int>{};
      final b = baseline[slug]?[kind] ?? const <String, int>{};
      for (final e in a.entries) {
        final base = b[e.key] ?? 0;
        if (base == 0) {
          newOrWorse.add('$slug/$kind/新增▸ ${e.key}（出现 ${e.value} 次）');
        } else if (e.value > base) {
          newOrWorse.add('$slug/$kind/加剧▸ ${e.key}（现 ${e.value} 次 > 基线 $base）');
        }
      }
      for (final e in b.entries) {
        if (!a.containsKey(e.key)) {
          fixed.add('$slug/$kind/已消失▸ ${e.key}');
        }
      }
    }
  }
  return (newOrWorse: newOrWorse, fixed: fixed);
}

DefectTally _decodeTally(Map<String, dynamic> json) {
  final out = <String, Map<String, Map<String, int>>>{};
  final screens = json['screens'];
  if (screens is! Map) return out;
  screens.forEach((slug, byKind) {
    if (byKind is! Map) return;
    final kinds = <String, Map<String, int>>{};
    byKind.forEach((kind, sigs) {
      if (sigs is! Map) return;
      final m = <String, int>{};
      sigs.forEach((sig, count) {
        m['$sig'] = (count as num).toInt();
      });
      if (m.isNotEmpty) kinds['$kind'] = m;
    });
    if (kinds.isNotEmpty) out['$slug'] = kinds;
  });
  return out;
}

Map<String, dynamic> _encodeTally(DefectTally tally) {
  final screens = <String, dynamic>{};
  final slugs = tally.keys.toList()..sort();
  for (final slug in slugs) {
    final kinds = tally[slug]!;
    final byKind = <String, dynamic>{};
    final kindKeys = kinds.keys.toList()..sort();
    for (final kind in kindKeys) {
      final sigs = kinds[kind]!;
      final sorted = <String, dynamic>{};
      final keys = sigs.keys.toList()..sort();
      for (final k in keys) {
        sorted[k] = sigs[k];
      }
      if (sorted.isNotEmpty) byKind[kind] = sorted;
    }
    if (byKind.isNotEmpty) screens[slug] = byKind;
  }
  return <String, dynamic>{
    'schema': 1,
    'kind': 'visual_invariant_known_defects',
    'matrixReviewedOn': kDeviceMatrixReviewedOn,
    'note':
        'App 自管字号矩阵的存量不变量缺陷（布局溢出 / 点击目标 <48dp / 对比度启发式命中 / '
            '文字截断）。由 visual_invariant_test.dart 的 VISUAL_BASELINE_UPDATE=1 '
            '完整运行生成；新增/恶化/修复都会让护栏红，修复后按提示删对应键。',
    'screens': screens,
  };
}

void main() {
  // 固定时钟：2026-10-15（kAnchor，5 行月）—— 视觉截图 / 基线 / 金样不随墙钟漂移。
  useFixedNow();
  setUpAll(() async {
    await initializeDateFormatting('zh');
    await initializeDateFormatting('en');
    await ensureVisualFonts();
  });
  setUp(setUpVisualPrefs);

  // ── 纯函数自证：解析 / 基线比较必须能抓住新缺陷、恶化与修复 ──
  test('自证：点击目标签名解析（含实测尺寸量级）', () {
    const reason = 'SemanticsNode#6(Rect.fromLTRB(12.0, 24.0, 52.0, 64.0), '
        'actions: [tap], traversalParentIdentifier: _OverlayPortalState#f6675, '
        'tooltip: "上个月", textDirection: ltr): expected tap target size of at '
        'least Size(48.0, 48.0), but found Size(40.0, 40.0)\n'
        'See also: https://support.google.com/accessibility/android/answer/7101858?hl=en\n'
        'SemanticsNode#9(Rect.fromLTRB(0.0, 0.0, 36.0, 36.0), actions: [tap], '
        'label: "确定", textDirection: ltr): expected tap target size of at '
        'least Size(48.0, 48.0), but found Size(36.0, 32.0)\n'
        'See also: x\n';
    final issues = parseTapFailures(reason);
    expect(issues, hasLength(2));
    expect(issues[0].signature, 'tap|上个月|min=48x48|found=40x40');
    expect(issues[1].signature, 'tap|确定|min=48x48|found=36x32');
    // 尺寸恶化 → 签名变化（新签名会被当新增）。
    final worse = parseTapFailures(reason.replaceFirst(
        'found Size(40.0, 40.0)', 'found Size(38.0, 38.0)'));
    expect(worse.first.signature, isNot(issues.first.signature));
  });

  test('自证：对比度签名解析（含 0.1 量级桶）', () {
    const reason = 'SemanticsNode#18(Rect.fromLTRB(224.9, 6.0, 271.8, 21.0), '
        'label: "2 项待办", textDirection: ltr):\n'
        'Expected contrast ratio of at least 4.5 but found 4.37 for a font size of 12.0.\n'
        'The computed colors was:\n'
        'light - Color(alpha: 1.0000, red: 0.8510, green: 0.8588, blue: 0.9451), '
        'dark - Color(alpha: 1.0000, red: 0.2863, green: 0.3294, blue: 0.8353)\n'
        'See also: https://www.w3.org/TR/UNDERSTANDING-WCAG20/\n';
    final issues = parseContrastFailures(reason);
    expect(issues, hasLength(1));
    expect(issues.single.signature,
        'contrast|2 项待办|min=4.5|font=12|found<=4.3');
    // 4.37 → 4.29 跨桶 → 新签名；4.38 同桶（仍红靠其它判据，不因噪声假红）。
    final worse = parseContrastFailures(reason.replaceFirst('found 4.37', 'found 4.29'));
    expect(worse.single.signature, isNot(issues.single.signature));
    final same = parseContrastFailures(reason.replaceFirst('found 4.37', 'found 4.38'));
    expect(same.single.signature, issues.single.signature);
  });

  test('自证：布局溢出签名带像素量级', () {
    final six = normalizeOverflow('A RenderFlex overflowed by 6.0 pixels on the bottom.');
    expect(six.signature, 'overflow|RenderFlex|6px|bottom');
    final worse = normalizeOverflow('A RenderFlex overflowed by 8.5 pixels on the bottom.');
    expect(worse.signature, 'overflow|RenderFlex|8.5px|bottom');
    expect(worse.signature, isNot(six.signature));
  });

  test('自证：文字截断签名带量级，新缺陷 / 加剧 / 修复都能判', () {
    final hits = normalizeTextHits(const <String>[
      '方式 1（段落自己截）▸ 「保存并重排闹钟」',
      '方式 2（容器裁短）▸ 「很长的副标题」（本来需要 30.0，只拿到 20.0）',
      '最宽一行 760.0 > 720 ▸ 「一行太长的说明」',
    ]);
    expect(hits[0].signature, 'text|maxlines|保存并重排闹钟');
    expect(hits[1].signature, 'text|container|很长的副标题|over>=10dp');
    expect(hits[2].signature, 'text|overlong|一行太长的说明|over>=40dp');

    final baseline = <String, Map<String, Map<String, int>>>{
      '01_calendar': <String, Map<String, int>>{
        'text': <String, int>{hits[0].signature: 1},
      },
    };
    final actual = <String, Map<String, Map<String, int>>>{
      '01_calendar': <String, Map<String, int>>{
        'text': <String, int>{hits[0].signature: 1},
      },
    };
    var diff = diffKnownDefects(actual, baseline);
    expect(diff.newOrWorse, isEmpty);
    expect(diff.fixed, isEmpty);

    // 出现新缺陷。
    actual['01_calendar']!['text']![hits[1].signature] = 1;
    diff = diffKnownDefects(actual, baseline);
    expect(diff.newOrWorse.single, contains('新增'));
    expect(diff.newOrWorse.single, contains('over>=10dp'));

    // 同签名次数加剧。
    actual['01_calendar']!['text']![hits[0].signature] = 2;
    diff = diffKnownDefects(actual, baseline);
    expect(diff.newOrWorse.any((e) => e.contains('加剧')), isTrue);

    // 基线签名消失（修复）→ 提示更新基线。
    actual['01_calendar']!['text']!.remove(hits[0].signature);
    diff = diffKnownDefects(actual, baseline);
    expect(diff.fixed.single, contains('已消失'));
  });

  test('视觉工装时钟固定在 kAnchor（禁止墙钟漂移）', () {
    // useFixedNow() 必须在 main() 里注册；否则「还有 N 小时」一类倒计时会在
    // 整点前后变字，基线 / 金样 / 截图随之漂移（2026-12-23 实测踩到 18:30 翻字）。
    expect(appNow(), kAnchor);
  });

  // ── 受测清单自检 ──
  test('核心受测屏 / 深色页面都在屏单里且不重复', () {
    final slugs = visualScreens.map((s) => s.slug).toSet();
    expect(kInvariantCoreSlugs.toSet().length, kInvariantCoreSlugs.length);
    expect(kInvariantDarkSlugs.toSet().length, kInvariantDarkSlugs.length);
    for (final s in kInvariantCoreSlugs) {
      expect(slugs, contains(s), reason: '核心受测屏 $s 不在 visualScreens');
    }
    for (final s in kInvariantDarkSlugs) {
      expect(kInvariantCoreSlugs, contains(s), reason: '深色页 $s 必须在核心受测屏内');
    }
  });

  final DefectTally actual = <String, Map<String, Map<String, int>>>{};

  Future<void> runConfig(
    WidgetTester tester, {
    required String slug,
    required DeviceProfile device,
    required AppFontSize fontSize,
    required String language,
    required Brightness brightness,
  }) async {
    final screen = visualScreens.firstWhere((s) => s.slug == slug,
        orElse: () => throw StateError('屏单里没有 $slug —— 屏改名了？'));
    useStandardGlassTier();
    addTearDown(useStandardGlassTier);
    // 溢出也登记基线（口径同截断/触控/对比度）：存量缺陷按量级签名登记，
    // 新增 / 加剧 / 修复都会红。非溢出错误仍交回框架（直接失败）。
    final overflows = <String>[];
    final void Function(FlutterErrorDetails)? previousOnError = FlutterError.onError;
    FlutterError.onError = (FlutterErrorDetails details) {
      final text = details.exceptionAsString();
      if (text.contains('overflowed')) {
        final line = text.split('\n').first.trim();
        overflows.add(line);
        debugPrint('[visual-invariant] 溢出（已记录）：$line');
      } else {
        previousOnError?.call(details);
      }
    };
    // SemanticsHandle 必须在本用例体内 dispose（不能只挂 addTearDown：框架在
    // tearDown 之前就校验它已被释放），否则每条都会红在 _verifySemanticsHandlesWereDisposed。
    final semantics = tester.ensureSemantics();
    final db = await makeVisualDatabase();
    final extraPrefs = <String, Object>{
      ...(screen.needsOnboardingPrefs ? onboardingPrefs : const {}),
      ...screenExtraPrefs(screen.slug),
    };
    if (extraPrefs['liquidGlass'] == true) useLiquidGlassTier();
    try {
      await pumpScreen(
        tester,
        home: await screen.build(db),
        overrides: <Override>[databaseProvider.overrideWithValue(db)],
        device: device,
        brightness: brightness,
        language: language,
        fontSize: fontSize,
        extraPrefs: extraPrefs,
      );

      // ① 无布局溢出（存量缺陷按签名进基线）。
      _recordTally(
          actual, slug, 'overflow', overflows.map(normalizeOverflow).toList());

      // ② 文字：截断 + 过宽行（沿用 text_fit_guard 口径）。
      _recordTally(actual, slug, 'text', normalizeTextHits(<String>[
        ...truncatedParagraphs(tester),
        ...overlongLines(tester),
      ]));

      // ③ 点击区 ≥48dp（Android 官方口径）。
      final tap = await androidTapTargetGuideline.evaluate(tester);
      _recordTally(actual, slug, 'tap', parseTapFailures(tap.reason));

      // ④ 对比度（沿用 contrast_audit_test 的 textContrastGuideline 口径）。
      final contrast = await textContrastGuideline.evaluate(tester);
      _recordTally(actual, slug, 'contrast', parseContrastFailures(contrast.reason));
    } finally {
      FlutterError.onError = previousOnError;
      semantics.dispose();
      await teardownVisual(tester);
      await db.close();
    }
  }

  // 浅色：核心屏 × 全矩阵 × 四档 App 字号 × 中 / 英。
  for (final slug in kInvariantCoreSlugs) {
    final screen = visualScreens.firstWhere((s) => s.slug == slug);
    for (final device in kDeviceMatrix) {
      for (final fontSize in AppFontSize.values) {
        for (final language in const <String>['zh', 'en']) {
          testWidgets(
              '${screen.title} · ${device.id} · ${fontSize.name} · $language · light',
              (tester) async {
            await runConfig(
              tester,
              slug: slug,
              device: device,
              fontSize: fontSize,
              language: language,
              brightness: Brightness.light,
            );
          });
        }
      }
    }
  }

  // 深色：必要性页面 × 全矩阵 × 标准 / 特大两档 × 中 / 英（四档全量由浅色 +
  // 现有 contrast_audit（全 104 屏 dark）覆盖；理由见文件头）。
  for (final slug in kInvariantDarkSlugs) {
    final screen = visualScreens.firstWhere((s) => s.slug == slug);
    for (final device in kDeviceMatrix) {
      for (final fontSize in const <AppFontSize>[
        AppFontSize.standard,
        AppFontSize.extraLarge,
      ]) {
        for (final language in const <String>['zh', 'en']) {
          testWidgets(
              '${screen.title} · ${device.id} · ${fontSize.name} · $language · dark',
              (tester) async {
            await runConfig(
              tester,
              slug: slug,
              device: device,
              fontSize: fontSize,
              language: language,
              brightness: Brightness.dark,
            );
          });
        }
      }
    }
  }

  // 汇总：声明顺序保证跑在全部配置之后。
  test('汇总：不变量已知缺陷基线', () {
    final update = Platform.environment['VISUAL_BASELINE_UPDATE'] == '1';
    final file = File(kKnownDefectsPath);
    if (update) {
      file.parent.createSync(recursive: true);
      final encoded = _encodeTally(actual);
      file.writeAsStringSync(
          '${const JsonEncoder.withIndent('  ').convert(encoded)}\n',
          flush: true);
      final total = actual.values
          .expand((k) => k.values)
          .expand((m) => m.keys)
          .length;
      stdout.writeln('[visual-invariant] 基线已写入 ${file.path}（$total 个签名）');
      return;
    }
    if (!file.existsSync()) {
      fail('缺少基线文件 $kKnownDefectsPath —— 先在干净完整运行后生成：\n'
          '  VISUAL_BASELINE_UPDATE=1 bash tools/flutter-test.sh --no-pub '
          'tool/visual/visual_invariant_test.dart');
    }
    final decoded = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    final baseline = _decodeTally(decoded);
    final diff = diffKnownDefects(actual, baseline);
    if (diff.newOrWorse.isEmpty && diff.fixed.isEmpty) return;
    final buf = StringBuffer();
    if (diff.newOrWorse.isNotEmpty) {
      buf.writeln('新增 / 恶化的不变量缺陷（${diff.newOrWorse.length} 条）：');
      for (final l in diff.newOrWorse) {
        buf.writeln('  $l');
      }
      buf.writeln('→ 不允许放宽断言或改生产 UI 来绕过：先区分测试错误 vs 真实缺陷；'
          '真实既有缺陷按量级签名登记进 $kKnownDefectsPath，并在 '
          'work/notes/visual-matrix/report.md 留明细。');
    }
    if (diff.fixed.isNotEmpty) {
      buf.writeln('基线里已消失的缺陷（${diff.fixed.length} 条，已修复请更新基线）：');
      for (final l in diff.fixed) {
        buf.writeln('  $l');
      }
      buf.writeln('→ 复跑 VISUAL_BASELINE_UPDATE=1 重新生成并人审 diff。');
    }
    fail(buf.toString());
  });
}
