// app/tool/visual/invariant_baseline.dart
//
// 视觉矩阵不变量基线的**纯逻辑层**（解析 / 记账 / 平台校准比较 / 编解码）。
// 设计依据与实证见 `visual_invariant_test.dart` 文件头与
// `docs/decisions/ui-rules.md`「视觉工装矩阵」条。
//
// 核心：把「缺陷身份」与「敏感量级」拆开。
//   - 身份（identity）跨平台稳定：屏 × 类别 × 主体 × 阈值/字号，不含随
//     字体光栅化、布局亚像素、玻璃模糊漂移的实测数值。
//   - 量级（measure）平台敏感，**按平台（Platform.operatingSystem）分片**存
//     储与比较：
//       · tap：实测尺寸 token（`WxH`）。实证 Windows/Linux 差 0.1~1dp
//         （123.1 vs 123、行高 41 vs 42），且个别身份在一侧少一个配置量级
//         （07_profile `Enable` 的 66.3x36 仅 Windows 观测到）。
//       · contrast：0.1 对比度桶 token（`<=x.x`）。实证同一键跨平台比值差
//         可达 2.6（工具提示行 3.7 vs 1.1）、桶集合形态不同（1 vs 4 个），
//         边界键会在一侧整体通过（如 en "Today"）。
//   - overflow / text：精确签名（量级已在签名里，两平台实测完全一致）。
//   结论：tap / contrast 的「跨平台稳定签名」= 稳定身份；量级按平台切片校准，
//   同一份基线文件、同一套比较规则，两平台各自与本平台切片比。
//
// 计数口径：单配置内同一签名/量级的出现次数，跨配置取**最大值**（与旧版
// schema 1 一致）。同一签名跨配置不合并：若开始出现在另一个配置、而单配置次数
// 不增，不会触发红 —— 这是控制 JSON 体积的已知局限（见 ui-rules 与基线 note）；
// 新身份、新量级、次数激增与消失都会红。
//
// 更新完整性守卫：`VISUAL_BASELINE_UPDATE=1` 只有在**本轮成功跑满预期矩阵**
// 时才允许覆盖基线（`baselineUpdateIncompleteReason`）；残缺运行（过滤 / 失败 /
// 异常中断）会拒绝写入，避免把没跑到的既有缺陷当「已修复」删掉。

import 'dart:io' show Platform;

import 'visual_harness.dart' show kDeviceMatrixReviewedOn, kMaxReadableLineWidth;

/// 平台无关类（overflow / text）：slug → kind → 精确签名 → 单配置最大出现次数。
typedef NeutralTally = Map<String, Map<String, Map<String, int>>>;

/// 本次运行（当前平台）的量级实测：slug → 身份 → 量级 token → 单配置最大出现次数。
typedef MeasuredActualTally = Map<String, Map<String, Map<String, int>>>;

/// 基线里的量级：slug → 身份 → 平台 → 量级 token → 单配置最大出现次数。
typedef MeasuredBaselineTally =
    Map<String, Map<String, Map<String, Map<String, int>>>>;

/// 对比度基线 schema 版本。
const int kInvariantBaselineSchema = 2;

/// 单条平台无关发现（规范化签名 + 人读明细）：overflow / text。
class InvariantIssue {
  const InvariantIssue(this.signature, this.detail);
  final String signature;
  final String detail;
}

/// 带「稳定身份 + 平台敏感量级」的发现：tap / contrast。
class MeasuredFinding {
  const MeasuredFinding(this.identity, this.measure, this.detail);
  final String identity;
  final String measure;
  final String detail;
}

class InvariantActual {
  const InvariantActual({
    this.neutral = const <String, Map<String, Map<String, int>>>{},
    this.tap = const <String, Map<String, Map<String, int>>>{},
    this.contrast = const <String, Map<String, Map<String, int>>>{},
  });
  final NeutralTally neutral;

  /// 当前平台实测：slug → 身份 → 尺寸 token → 次数。
  final MeasuredActualTally tap;

  /// 当前平台实测：slug → 身份 → 桶 token → 次数。
  final MeasuredActualTally contrast;
}

class InvariantBaseline {
  const InvariantBaseline({
    this.neutral = const <String, Map<String, Map<String, int>>>{},
    this.tap = const <String, Map<String, Map<String, Map<String, int>>>>{},
    this.contrast =
        const <String, Map<String, Map<String, Map<String, int>>>>{},
  });
  final NeutralTally neutral;

  /// slug → 身份 → 平台 → 尺寸 token → 次数。
  final MeasuredBaselineTally tap;

  /// slug → 身份 → 平台 → 桶 token → 次数。
  final MeasuredBaselineTally contrast;
}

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

/// 解析 `androidTapTargetGuideline` 的失败原因 → 稳定身份 + 实测尺寸 token。
List<MeasuredFinding> parseTapFailures(String? reason) {
  if (reason == null || reason.isEmpty) return const <MeasuredFinding>[];
  final findings = <MeasuredFinding>[];
  final re = RegExp(
    r'^SemanticsNode#\d+\(([^\n]*)\): expected tap target size of at least '
    r'Size\(([^)]*)\), but found Size\(([^)]*)\)\s*$',
    multiLine: true,
  );
  for (final m in re.allMatches(reason)) {
    final subject = _nodeSubject(m.group(1)!);
    final min = _sizeToken(m.group(2)!);
    final found = _sizeToken(m.group(3)!);
    findings.add(MeasuredFinding(
      'tap|$subject|min=$min',
      found,
      '点击目标 $found（应 ≥$min）「$subject」',
    ));
  }
  return findings;
}

/// 解析 `textContrastGuideline` 的失败原因 → 稳定身份 + 0.1 对比度桶 token。
List<MeasuredFinding> parseContrastFailures(String? reason) {
  if (reason == null || reason.isEmpty) return const <MeasuredFinding>[];
  final findings = <MeasuredFinding>[];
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
    findings.add(MeasuredFinding(
      'contrast|$subject|min=$min|font=$font',
      '<=${bucket.toStringAsFixed(1)}',
      '对比度 ${found.toStringAsFixed(2)}（应 ≥$min，字号 $font）「$subject」',
    ));
  }
  return findings;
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

void recordNeutralIssues(
  NeutralTally tally,
  String slug,
  String kind,
  List<InvariantIssue> issues,
) {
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

void _recordMeasured(
  MeasuredActualTally tally,
  String slug,
  List<MeasuredFinding> findings,
) {
  if (findings.isEmpty) return;
  final perKey = <String, Map<String, int>>{};
  for (final f in findings) {
    final measures = perKey.putIfAbsent(f.identity, () => <String, int>{});
    measures[f.measure] = (measures[f.measure] ?? 0) + 1;
  }
  final bySlug = tally.putIfAbsent(slug, () => <String, Map<String, int>>{});
  for (final e in perKey.entries) {
    final existing = bySlug.putIfAbsent(e.key, () => <String, int>{});
    for (final m in e.value.entries) {
      if ((existing[m.key] ?? 0) < m.value) existing[m.key] = m.value;
    }
  }
}

void recordTapFindings(
  MeasuredActualTally tally,
  String slug,
  List<MeasuredFinding> findings,
) =>
    _recordMeasured(tally, slug, findings);

void recordContrastFindings(
  MeasuredActualTally tally,
  String slug,
  List<MeasuredFinding> findings,
) =>
    _recordMeasured(tally, slug, findings);

/// 当前比较平台：默认 `Platform.operatingSystem`；`VISUAL_PLATFORM_OVERRIDE`
/// 仅用于拿本机实际结果去核对另一个平台的切片（诊断，不用于写入）。
String currentVisualPlatform() {
  final override = Platform.environment['VISUAL_PLATFORM_OVERRIDE'];
  if (override != null && override.isNotEmpty) return override;
  return Platform.operatingSystem;
}

void _diffFlatMaps(
  String slug,
  String kind,
  Map<String, int> actual,
  Map<String, int> baseline,
  String Function(String key) format,
  List<String> newOrWorse,
  List<String> fixed,
) {
  for (final e in actual.entries) {
    final base = baseline[e.key] ?? 0;
    if (base == 0) {
      newOrWorse.add('$slug/$kind/新增▸ ${format(e.key)}（出现 ${e.value} 次）');
    } else if (e.value > base) {
      newOrWorse.add('$slug/$kind/加剧▸ ${format(e.key)}（现 ${e.value} 次 > 基线 $base）');
    }
  }
  for (final e in baseline.entries) {
    if (!actual.containsKey(e.key)) {
      fixed.add('$slug/$kind/已消失▸ ${format(e.key)}');
    }
  }
}

void _diffNeutral(
  NeutralTally actual,
  NeutralTally baseline,
  List<String> newOrWorse,
  List<String> fixed,
) {
  final slugs = <String>{...actual.keys, ...baseline.keys}.toList()..sort();
  for (final slug in slugs) {
    final kinds = <String>{
      ...?actual[slug]?.keys,
      ...?baseline[slug]?.keys,
    }.toList()
      ..sort();
    for (final kind in kinds) {
      _diffFlatMaps(
        slug,
        kind,
        actual[slug]?[kind] ?? const <String, int>{},
        baseline[slug]?[kind] ?? const <String, int>{},
        (k) => k,
        newOrWorse,
        fixed,
      );
    }
  }
}

void _diffMeasured(
  String kind,
  MeasuredActualTally actual,
  MeasuredBaselineTally baseline,
  String platform,
  String Function(String identity, String measure) format,
  List<String> newOrWorse,
  List<String> fixed,
) {
  final slugs = <String>{...actual.keys, ...baseline.keys}.toList()..sort();
  for (final slug in slugs) {
    final aIds = actual[slug] ?? const <String, Map<String, int>>{};
    final bIds = baseline[slug] ?? const <String, Map<String, Map<String, int>>>{};
    final ids = <String>{...aIds.keys, ...bIds.keys}.toList()..sort();
    for (final id in ids) {
      _diffFlatMaps(
        slug,
        kind,
        aIds[id] ?? const <String, int>{},
        bIds[id]?[platform] ?? const <String, int>{},
        (measure) => format(id, measure),
        newOrWorse,
        fixed,
      );
    }
  }
}

/// 比较实际与基线：返回新增/恶化 + 已消失（已修复）的键。
({List<String> newOrWorse, List<String> fixed}) diffKnownDefects(
  InvariantActual actual,
  InvariantBaseline baseline, {
  String? platform,
}) {
  final plat = platform ?? currentVisualPlatform();
  final newOrWorse = <String>[];
  final fixed = <String>[];
  _diffNeutral(actual.neutral, baseline.neutral, newOrWorse, fixed);
  _diffMeasured('tap', actual.tap, baseline.tap, plat,
      (id, measure) => '$id|found=$measure', newOrWorse, fixed);
  _diffMeasured('contrast', actual.contrast, baseline.contrast, plat,
      (id, measure) => '$id|found$measure', newOrWorse, fixed);
  return (newOrWorse: newOrWorse, fixed: fixed);
}

Map<String, dynamic> _sortedIntMap(Map<String, int> m) {
  final out = <String, dynamic>{};
  final keys = m.keys.toList()..sort();
  for (final k in keys) {
    out[k] = m[k];
  }
  return out;
}

MeasuredBaselineTally _mergePlatformSlices(
  MeasuredBaselineTally? previous,
  MeasuredActualTally actual,
  String platform,
) {
  final merged =
      <String, Map<String, Map<String, Map<String, int>>>>{};
  if (previous != null) {
    previous.forEach((slug, ids) {
      ids.forEach((id, platforms) {
        platforms.forEach((p, measures) {
          if (measures.isEmpty) return;
          merged
              .putIfAbsent(
                  slug, () => <String, Map<String, Map<String, int>>>{})
              .putIfAbsent(id, () => <String, Map<String, int>>{})[p] =
              Map<String, int>.of(measures);
        });
      });
    });
  }
  final slugs = <String>{...merged.keys, ...actual.keys};
  for (final slug in slugs) {
    final prevIds =
        merged[slug] ?? <String, Map<String, Map<String, int>>>{};
    final curIds = actual[slug] ?? const <String, Map<String, int>>{};
    final ids = <String>{...prevIds.keys, ...curIds.keys};
    final outIds = <String, Map<String, Map<String, int>>>{};
    for (final id in ids) {
      final platforms = <String, Map<String, int>>{};
      prevIds[id]?.forEach((p, measures) {
        if (p != platform && measures.isNotEmpty) {
          platforms[p] = Map<String, int>.of(measures);
        }
      });
      final cur = curIds[id];
      if (cur != null && cur.isNotEmpty) {
        platforms[platform] = Map<String, int>.of(cur);
      }
      if (platforms.isNotEmpty) outIds[id] = platforms;
    }
    if (outIds.isNotEmpty) {
      merged[slug] = outIds;
    } else {
      merged.remove(slug);
    }
  }
  return merged;
}

Map<String, dynamic> _encodeMeasuredSlices(
  Map<String, Map<String, Map<String, int>>> merged,
  Set<String> platformsSeen, {
  required bool collectPlatforms,
}) {
  final out = <String, dynamic>{};
  final ids = merged.keys.toList()..sort();
  for (final id in ids) {
    final platforms = merged[id]!;
    if (platforms.isEmpty) continue;
    final pOut = <String, dynamic>{};
    final pKeys = platforms.keys.toList()..sort();
    for (final p in pKeys) {
      final measures = platforms[p]!;
      if (measures.isEmpty) continue;
      pOut[p] = _sortedIntMap(measures);
      if (collectPlatforms) platformsSeen.add(p);
    }
    if (pOut.isNotEmpty) out[id] = pOut;
  }
  return out;
}

/// 更新模式完整性守卫：`VISUAL_BASELINE_UPDATE=1` 只有在本轮**成功跑满预期
/// 矩阵**时才允许覆盖基线。`completedConfigs` 只统计正常跑完的配置（用例中途
/// 失败 / 抛错 / 被 `--plain-name` 过滤掉一部分都不会计入）。
/// 返回 null 表示完整；否则返回拒绝原因（调用方在写文件前 `fail`）。
String? baselineUpdateIncompleteReason({
  required int completedConfigs,
  required int expectedConfigs,
}) {
  if (expectedConfigs <= 0) {
    return '预期配置数 $expectedConfigs 非法（矩阵为空？）—— 拒绝覆盖基线。';
  }
  if (completedConfigs != expectedConfigs) {
    return '本轮只成功跑完 $completedConfigs / $expectedConfigs 个配置，'
        '拒绝覆盖基线（残缺运行会把没跑到的既有缺陷当「已修复」删掉）；'
        '请完整重跑 tool/visual/visual_invariant_test.dart（不要加 --plain-name / 过滤路径）后再更新。';
  }
  return null;
}

/// 编码 schema 2 基线。`platform` 是本次实跑平台：
///   - overflow / text：平台无关，整体以本次实测替换；
///   - tap / contrast：量级按平台切片，只替换 `platform` 切片；`previous` 里
///     其它平台的切片原样保留（本次没观测到的身份在本平台切片中移除；若其它
///     平台还有切片则保留该身份）。
Map<String, dynamic> encodeInvariantBaseline(
  InvariantActual actual, {
  required String platform,
  InvariantBaseline? previous,
}) {
  final tapMerged = _mergePlatformSlices(previous?.tap, actual.tap, platform);
  final contrastMerged =
      _mergePlatformSlices(previous?.contrast, actual.contrast, platform);

  final slugs = <String>{
    ...actual.neutral.keys,
    ...tapMerged.keys,
    ...contrastMerged.keys,
  }.toList()
    ..sort();
  final screens = <String, dynamic>{};
  final platformsSeen = <String>{};
  for (final slug in slugs) {
    final entry = <String, dynamic>{};

    final kinds = actual.neutral[slug];
    if (kinds != null) {
      final kindKeys = kinds.keys.toList()..sort();
      for (final kind in kindKeys) {
        if (kind != 'overflow' && kind != 'text') continue;
        final sigs = kinds[kind]!;
        if (sigs.isNotEmpty) entry[kind] = _sortedIntMap(sigs);
      }
    }

    final tapOut = _encodeMeasuredSlices(
      tapMerged[slug] ?? const <String, Map<String, Map<String, int>>>{},
      platformsSeen,
      collectPlatforms: true,
    );
    if (tapOut.isNotEmpty) entry['tap'] = tapOut;

    final contrastOut = _encodeMeasuredSlices(
      contrastMerged[slug] ?? const <String, Map<String, Map<String, int>>>{},
      platformsSeen,
      collectPlatforms: true,
    );
    if (contrastOut.isNotEmpty) entry['contrast'] = contrastOut;

    if (entry.isNotEmpty) screens[slug] = entry;
  }

  final platformList = platformsSeen.toList()..sort();
  return <String, dynamic>{
    'schema': kInvariantBaselineSchema,
    'kind': 'visual_invariant_known_defects',
    'matrixReviewedOn': kDeviceMatrixReviewedOn,
    'platforms': platformList,
    'note':
        'App 自管字号矩阵的存量不变量缺陷（schema 2：稳定身份 + 平台校准量级）。'
        'overflow/text 为精确签名；tap 为身份→平台→实测尺寸（WxH）；'
        'contrast 为身份→平台（${platformList.join(' / ')}）→对比度桶（<=x.x）。'
        'tap/contrast 的身份跨平台稳定，量级按平台切片分别校准：实证 Windows/Linux '
        'tap 尺寸差 0.1~1dp 且个别量级一侧缺失，contrast 同键比值差最大 2.6、桶集合形态不同、'
        '边界键一侧整体通过 —— 统一容差无法同时压住，按平台校准才能在共用一份基线时'
        '如实反映每个平台的新增/恶化/修复。计数为单配置内同一签名/量级的最大出现次数'
        '（已知局限：跨配置同签名不合并 —— 同一签名/量级若开始出现在另一配置、而单配置'
        '次数不增，不触发红；新身份、新量级、次数激增与消失仍会红）。'
        '由 visual_invariant_test.dart 的 VISUAL_BASELINE_UPDATE=1 完整运行生成'
        '（只替换当前平台 tap/contrast 切片；残缺 / 有失败的本轮运行拒绝覆盖基线）；'
        '新增/恶化/修复都会让护栏红，修复后按提示更新基线。',
    'screens': screens,
  };
}

/// 解码 schema 2 基线；旧版 schema 1 直接拒收并提示重新生成。
InvariantBaseline decodeInvariantBaseline(Map<String, dynamic> json) {
  final schema = json['schema'];
  if (schema != kInvariantBaselineSchema) {
    throw FormatException(
      'known_defects.json schema=$schema，本工装只认 schema $kInvariantBaselineSchema；'
      '请在完整运行后用 VISUAL_BASELINE_UPDATE=1 重新生成'
      '（Linux 切片用 visual.yml 的 update_baseline=true 上传 artifact）。',
    );
  }
  final neutral = <String, Map<String, Map<String, int>>>{};
  final tap = <String, Map<String, Map<String, Map<String, int>>>>{};
  final contrast = <String, Map<String, Map<String, Map<String, int>>>>{};
  final screens = json['screens'];
  if (screens is Map) {
    screens.forEach((slugKey, raw) {
      if (raw is! Map) return;
      final slug = '$slugKey';
      for (final kind in const <String>['overflow', 'text']) {
        final rawKind = raw[kind];
        if (rawKind is! Map) continue;
        final m = <String, int>{};
        rawKind.forEach((sig, count) {
          if (count is num) m['$sig'] = count.toInt();
        });
        if (m.isNotEmpty) {
          neutral.putIfAbsent(slug, () => <String, Map<String, int>>{})[kind] = m;
        }
      }
      Map<String, Map<String, Map<String, int>>> decodeMeasured(dynamic rawKind) {
        final ids = <String, Map<String, Map<String, int>>>{};
        if (rawKind is! Map) return ids;
        rawKind.forEach((id, platforms) {
          if (platforms is! Map) return;
          final pMap = <String, Map<String, int>>{};
          platforms.forEach((p, measures) {
            if (measures is! Map) return;
            final m = <String, int>{};
            measures.forEach((measure, count) {
              if (count is num) m['$measure'] = count.toInt();
            });
            if (m.isNotEmpty) pMap['$p'] = m;
          });
          if (pMap.isNotEmpty) ids['$id'] = pMap;
        });
        return ids;
      }
      final tapIds = decodeMeasured(raw['tap']);
      if (tapIds.isNotEmpty) tap[slug] = tapIds;
      final contrastIds = decodeMeasured(raw['contrast']);
      if (contrastIds.isNotEmpty) contrast[slug] = contrastIds;
    });
  }
  return InvariantBaseline(neutral: neutral, tap: tap, contrast: contrast);
}
