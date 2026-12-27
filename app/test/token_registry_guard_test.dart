// app/test/token_registry_guard_test.dart
//
// 令牌登记表守门（D22，批次 5 落地）：
//   1. 双向核对：源码公开静态成员（AppTokens / AppMotion / AppSizes / AppIcons / NavTokens /
//      CapsuleEdgeTokens / AppColors + ChristmasPalette 字段与 kChristmas* / shift_palette 顶层 /
//      layout 顶层与 AppLayout）必须逐个以反引号名字出现在登记表；反向：登记表各 `###` 小节表格里的
//      令牌名必须在对应源文件存在（按小节 → 源文件映射）。
//   2. 命名白名单：既有名字（快照 kExistingNames）放行；白名单外的新名必须命中 D22 规则
//      （颜色角色 / 状态 / 图表 / 既有前缀 / 17 个 TextStyle / 其余既有族）。
//   3. removedTokens：登记表 §5 每个旧名——「已删」不得再出现在源码令牌类中；
//      「保留 / 已别名」必须在源码中存在且登记表有记录。
//   4. 用途注释：AppTokens / AppSizes / AppMotion 的每个公开 `static const` 上方 3 行内或同行
//      必须有 `//` 注释，或位于带分组注释（`// ── … ──`）的区块内；豁免具名可查（kCommentExempt）。
// 规则跑在剥壳副本上（`support/source_scan.dart`），豁免标记回到原始源码查。
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'support/source_scan.dart';

const String _registryPath = '../docs/decisions/ui-tokens-registry.md';

/// 登记表 `###` 小节 → 源文件。小节标题里含反引号路径或类名，这里按标题关键字映射。
const Map<String, String> _sectionSources = <String, String>{
  '1.1 `AppTokens`': 'lib/core/design_tokens.dart',
  '1.2 `NavTokens`': 'lib/core/nav_tokens.dart',
  '1.3 `CapsuleEdgeTokens`': 'lib/core/capsule_edge_tokens.dart',
  '1.4 `ChristmasPalette`': 'lib/core/seasonal_tokens.dart',
  '1.5 班次色盘': 'lib/core/shift_palette.dart',
  '1.6 布局': 'lib/core/layout.dart',
  '1.7 `AppColors`': 'lib/core/theme/app_colors.dart',
  '3.1 `AppMotion`': 'lib/core/app_motion.dart',
  '3.2 `AppSizes`': 'lib/core/app_sizes.dart',
  '3.3 `AppIcons`': 'lib/core/app_icons.dart',
};

/// 命名白名单（D22）：既有名字全量快照 —— 白名单外的名字必须过 `_namingOk`。
const Set<String> kExistingNames = <String>{
  // AppTokens
  'christmasLook', 'christmasDefaultLook', 'christmasPalette', 'bgLight', 'bgDark',
  'surfaceLight', 'surfaceDark', 'inkLight', 'inkDark', 'inkMutedDark',
  'danger', 'success', 'holiday', 'noteMark',
  'dangerSolid', 'onDanger', 'dangerGradient', 'dangerInkLight', 'dangerInkDark',
  'dangerInk', 'warningLight', 'warningDark', 'warning', 'onWarningLight',
  'onWarningDark', 'onWarning', 'warningContainerLight', 'warningContainerDark',
  'warningContainer', 'onWarningContainerLight', 'onWarningContainerDark',
  'onWarningContainer', 'scrim', 'stateFocusAlpha', 'statePressedAlpha',
  'stateDraggedAlpha', 'disabledContainerAlpha', 'disabledContentAlpha',
  'disabledContainer', 'disabledContent', 'stateLayerFor', 'stateLayer',
  'chartOvertime', 'chartLeave', 'chartBlank', 'chartUnscheduled', 'chartRing',
  'chartSegmentGap', 'chartTrack', 'tabularFigures',
  'radiusHair', 'radiusS', 'radiusM', 'radiusL', 'radiusXL', 'pillOf',
  'spaceXs', 'spaceSm', 'spaceMd', 'spaceLg', 'spaceXl', 'space2xl', 'space3xl',
  'rhythmScale', 'gapHair', 'padChipV', 'gapIconText', 'gapIconTextLg',
  'blurCard', 'blurPanel', 'navRefractSigma',
  'ringClock', 'pageTitle', 'bigNumber', 'dialogTitle', 'sectionTitle', 'cellDate',
  'cellDateSm', 'cellShift', 'titleStrong', 'labelStrong', 'rowPrimary',
  'rowSecondary', 'labelSecondary', 'microStrong', 'microLabel', 'microText',
  'tinyLabel', 'scaled', 'iconSm', 'iconMd', 'iconLg',
  'solidAccent', 'accentGradient', 'glassSaturation', 'glassTint', 'glassSurface',
  'glassBorder', 'glassTintEmphasis', 'glassBorderEmphasis', 'glassChipTint',
  'glassChipBorder', 'glassChipShadow', 'glassChipInk', 'glassRimProbe',
  'glassRimProbeWidth', 'navLensProtrude', 'glassHighlight', 'glassHighlightStop',
  'glassShadow', 'inkMutedAlpha', 'inkFaintAlpha', 'inkMuted', 'inkFaint',
  'contrastRatio', 'inkFor', 'onSolid',
  // AppMotion
  'curveEnter', 'curveExit', 'curveOvershoot', 'curveFade', 'curveStandard',
  'curveEmphasizedDecel', 'curveEmphasizedAccel', 'durFast', 'durMed', 'durSlow',
  'durRingEnter', 'durGlassIn', 'durGlassOut', 'durSceneLight', 'durCelebration',
  'durSnackShort', 'durSnackLong', 'durAmbientCycle', 'qSpring', 'pressScale',
  'pillGrow', 'lensLiftOmega', 'lensLiftZeta', 'lensDropOmega', 'lensDropZeta',
  'lensSlideOmega', 'lensSlideZeta', 'lensStretchOmega', 'lensStretchZeta',
  'lensIconPinch', 'lensIconPush', 'lensIconRingSigma', 'lensRingWidth',
  'lensRingCoreWidth', 'lensHaloWidth', 'lensHaloBlur', 'lensHaloInnerWidth',
  'lensHaloInnerBlur', 'lensGlowWidth', 'lensGlowBlur', 'lensLitOmega',
  'lensLitZeta', 'lensUnlitOmega', 'lensUnlitZeta', 'lensRingFullSpeed',
  'lensMaxStep', 'lensLiftWidth', 'lensVelocityRef', 'lensStretch', 'lensSquash',
  'lensHoldDelay', 'lensLiftRatio', 'lensRimRefCapsuleH', 'lensEdgeFade',
  // AppSizes
  'tapTargetMin', 'fontScaleMax', 'iconXl', 'sizePillCompact', 'sizePill',
  'sizePillTall', 'sizeSegment', 'sizeButton', 'sizeButtonCompact', 'sizeActionBar',
  'sizeNavCapsule', 'sizeNavCapsuleShort', 'dialogMaxWidth', 'strokeHair',
  'strokeThick',
  // 其它令牌类
  'navFill', 'navBorder', 'navForeground', 'navInactiveForeground',
  'capsuleEdgeShadowDepth', 'capsuleEdgeShadowWidth', 'capsuleEdgeShadowBlur',
  'capsuleEdgeRimDepth', 'capsuleEdgeRimWidth', 'capsuleEdgeGlowWidth',
  'capsuleEdgeGlowBlur', 'capsuleEdgeWarmDepth', 'capsuleEdgeCoolDepth',
  'capsuleEdgeFringeWidth', 'capsuleEdgeRim', 'capsuleEdgeShadow',
  'capsuleEdgeWarm', 'capsuleEdgeCool',
  'kChristmasFrost', 'kChristmasFestive', 'kChristmasPlayful',
  'kShiftPalette', 'kShiftChipTintAlpha', 'kShiftChipStrokeAlpha',
  'kShiftCardAppLight', 'kShiftCardAppDark', 'kShiftCardWidgetLight',
  'kShiftCardWidgetDark', 'kShiftCardSurfaces', 'kShiftColorBar',
  'compoundOver', 'shiftChipStrokeContrast',
  'kNavCapsuleInset', 'kFloatingActionInset', 'kFloatingBarInset',
  'kFloatingSaveInset', 'kNavCapsuleMaxWidth', 'sanitizeSystemInsets',
  'maxContentWidth', 'of',
  'primary', 'sky', 'teal', 'orange', 'rose', 'accentPalette', 'bgBlob',
  // AppIcons 角色（130）
  'add', 'addCircle', 'alarm', 'alarmOff', 'alarmOn', 'archiveCollapsed', 'archiveExpanded', 'arrowForward',
  'autoStart', 'backup', 'backupExport', 'backupRestore', 'barChart', 'batterySaver', 'brief', 'bugReport',
  'calculate', 'calendar', 'changelog', 'chartPie', 'checkBoxChecked', 'checkBoxUnchecked', 'chevronDown', 'chevronNext',
  'chevronPrevious', 'chevronUp', 'christmasTree', 'christmasTreeSolid', 'clear', 'clearReset', 'close', 'community',
  'confirm', 'contentCopy', 'copy', 'copyAll', 'cycleStart', 'dateRange', 'delete', 'donut',
  'download', 'edit', 'editCalendar', 'editNote', 'error', 'expandLess', 'expandMore', 'factCheck',
  'favorite', 'folderOpen', 'fullScreen', 'help', 'info', 'insights', 'layers', 'license',
  'lock', 'lockScreen', 'log', 'mail', 'manualShift', 'monthView', 'nightShift', 'notificationsOff',
  'notificationsOn', 'numberedList', 'openExternal', 'overlayWindow', 'overtime', 'overtimeSummary', 'palette', 'payments',
  'percent', 'permissionSummary', 'person', 'pieceWork', 'playPreview', 'premium', 'qrCode', 'radioChecked',
  'radioUnchecked', 'receipt', 'refresh', 'remove', 'removeCircle', 'repeat', 'repository', 'reset',
  'rest', 'restart', 'ringtone', 'saveAsTemplate', 'schedule', 'search', 'sectionCollapse', 'sectionExpand',
  'selected', 'settings', 'shield', 'sleep', 'snooze', 'snowflake', 'sparkle', 'startupSpeed',
  'support', 'swap', 'syncProblem', 'systemUpdate', 'templateSaved', 'testAlarm', 'time', 'tip',
  'today', 'todo', 'touch', 'trendDown', 'trendUp', 'tune', 'unlocked', 'unselected',
  'vibrate', 'volumeUp', 'wallet', 'website', 'weekend', 'widgets', 'work', 'xiaohongshu',
  // ChristmasPalette 字段
  'blobLight', 'blobDark', 'blobAccentLight', 'blobAccentDark', 'glassTintLight',
  'glassTintDark', 'rimLight', 'rimDark', 'snowLight', 'snowDark', 'snowAlpha',
  'accentLight', 'accentDark', 'sceneText', 'berryLight', 'berryDark',
  'pineLight', 'pineDark',
};

/// 命名白名单（D22 §4）：既有名字快照之外的新名必须命中其一。
final RegExp _colorRoleRe = RegExp(r'^(on)?[a-z][A-Za-z]*(Container)?$');
final RegExp _stateRe = RegExp(r'^state(Hover|Focus|Pressed|Dragged|Selected)$');
final RegExp _disabledRe = RegExp(r'^disabled(Container|Content)$');
final RegExp _chartRe = RegExp(r'^chart[A-Z].*$');
final RegExp _prefixRe = RegExp(
    r'^(icon|space|gap|pad|radius|dur|ink[A-Z][A-Za-z]*Alpha|curve|size|stroke|elev|tapTarget|dialogMaxWidth|fontScaleMax|rhythmScale|tabularFigures|chart)');
final RegExp _forbiddenValueNameRe = RegExp(r'(^|[a-z])(blue|red|green|yellow|white|black|grey|gray|pink|purple|orange|teal|cyan|indigo)(\d+|[A-Z]|$)', caseSensitive: false);
final Set<String> _textStyleWhitelist = <String>{
  'ringClock', 'pageTitle', 'bigNumber', 'dialogTitle', 'sectionTitle', 'cellDate',
  'cellDateSm', 'cellShift', 'titleStrong', 'labelStrong', 'rowPrimary',
  'rowSecondary', 'labelSecondary', 'microStrong', 'microLabel', 'microText',
  'tinyLabel',
};

bool namingOk(String name) {
  if (kExistingNames.contains(name)) return true;
  if (_forbiddenValueNameRe.hasMatch(name)) return false;
  if (_textStyleWhitelist.contains(name)) return true;
  if (_stateRe.hasMatch(name) || _disabledRe.hasMatch(name)) return true;
  if (_chartRe.hasMatch(name)) return true;
  if (_prefixRe.hasMatch(name)) return true;
  if (_colorRoleRe.hasMatch(name) && !name.endsWith('2')) return true;
  return false;
}

/// 用途注释豁免（具名可查）：位于带分组注释的区块内，或该文件分组块首已有统一说明。
const Set<String> kCommentExempt = <String>{
  // 分组注释（`// ── 排版：角色令牌 ──` 等）覆盖：组内逐个成员不再单独写注释
  'surfaceDark', 'inkLight', 'inkDark', 'chartUnscheduled', 'radiusL', 'radiusXL',
  'spaceLg', 'spaceXl', 'space2xl', 'space3xl', 'gapIconTextLg', 'bigNumber',
  'dialogTitle', 'sectionTitle', 'cellDate', 'titleStrong', 'labelStrong',
  'rowPrimary', 'rowSecondary', 'labelSecondary', 'microStrong', 'microLabel',
  'microText', 'tinyLabel', 'pillGrow', 'lensHaloInnerBlur', 'lensUnlitZeta',
};

/// 解析 `### ` 小节（标题 → 正文行）与 `## ` 大节。
Map<String, List<String>> sections(String md) {
  final out = <String, List<String>>{};
  String? cur;
  for (final line in md.split('\n')) {
    if (line.startsWith('### ')) {
      cur = line.substring(4).trim();
      out[cur] = <String>[];
    } else if (line.startsWith('## ')) {
      cur = null;
    } else if (cur != null) {
      out[cur]!.add(line);
    }
  }
  return out;
}

/// 从登记表某个 `###` 小节里抽出表格行里的令牌名（`| ... | \`name\` | ...`）。
Set<String> tableTokens(List<String> lines) {
  final out = <String>{};
  for (final line in lines) {
    if (!line.trimLeft().startsWith('|')) continue;
    final cells = line.split('|').map((e) => e.trim()).toList();
    for (final c in cells) {
      final m = RegExp(r'^`([A-Za-z_][A-Za-z0-9_]*)`$').firstMatch(c);
      if (m != null) out.add(m.group(1)!);
    }
  }
  return out;
}

/// 源码类里的公开静态成员名（const/final/getter/方法）。
Set<String> classMembers(String src, String cls) {
  final code = blankNonCode(src);
  final start = RegExp(r'\bclass\s+' + cls + r'\b[^{]*\{').firstMatch(code);
  if (start == null) return <String>{};
  var depth = 1;
  var end = start.end;
  while (end < code.length && depth > 0) {
    final c = code[end];
    if (c == '{') depth++;
    if (c == '}') depth--;
    end++;
  }
  final body = code.substring(start.end, end);
  final names = <String>{};
  for (final m in RegExp(r'\bstatic\s+(?:const|final)\s+[\w<>?,\s\.\(\)]+?\s+(\w+)\s*=(?!=)').allMatches(body)) {
    names.add(m.group(1)!);
  }
  for (final m in RegExp(r'\bstatic\s+[\w<>?,\s\.\(\)]+?\s+get\s+(\w+)\s*(?:=>|\{)').allMatches(body)) {
    names.add(m.group(1)!);
  }
  for (final m in RegExp(r'\bstatic\s+[\w<>?,\s\.\(\)]+?\s+(\w+)\s*(?:<[^>]*>)?\s*\(').allMatches(body)) {
    names.add(m.group(1)!);
  }
  names.removeWhere((n) => n.startsWith('_') || n == 'const' || n == 'factory');
  return names;
}

/// 源码里出现过的公开成员名（用于 removedTokens「已删」核查）。
Set<String> allSourceNames() {
  final out = <String>{};
  for (final f in <String>[
    'lib/core/design_tokens.dart', 'lib/core/app_motion.dart', 'lib/core/app_sizes.dart',
    'lib/core/app_icons.dart', 'lib/core/nav_tokens.dart', 'lib/core/capsule_edge_tokens.dart',
    'lib/core/theme/app_colors.dart',
  ]) {
    final src = File(f).readAsStringSync();
    final cls = f.split('/').last.split('.').first;
    final clsName = cls == 'design_tokens' ? 'AppTokens'
        : cls == 'app_motion' ? 'AppMotion'
        : cls == 'app_sizes' ? 'AppSizes'
        : cls == 'app_icons' ? 'AppIcons'
        : cls == 'nav_tokens' ? 'NavTokens'
        : cls == 'capsule_edge_tokens' ? 'CapsuleEdgeTokens'
        : 'AppColors';
    out.addAll(classMembers(src, clsName));
  }
  return out;
}

void main() {
  test('自证：命名白名单——既有名放行、规则内新名放行、禁值名/无规则名违规', () {
    expect(namingOk('onDanger'), isTrue);
    expect(namingOk('warningContainer'), isTrue);
    expect(namingOk('curveStandard'), isTrue);
    expect(namingOk('chartOvertime'), isTrue);
    expect(namingOk('stateHover'), isTrue);
    expect(namingOk('disabledContent'), isTrue);
    expect(namingOk('spaceXs'), isTrue);
    expect(namingOk('blue500'), isFalse);
    expect(namingOk('background2'), isFalse);
    expect(namingOk('red'), isFalse);
    expect(namingOk('white'), isFalse);
  });

  test('自证：双向核对——源码多/表里多都能报出名字', () {
    // 源码有、表里没有
    final missing = <String>['newTokenX'];
    expect(missing.where((n) => !'`bgLight` `onDanger`'.contains('`$n`')).toList(), ['newTokenX']);
    // 表里有、源码没有
    final stale = tableTokens(<String>['| x | `bgLight` | Color |', '| y | `ghostToken` | Color |']);
    expect(stale.contains('bgLight'), isTrue);
    expect(stale.contains('ghostToken'), isTrue);
    expect(allSourceNames().contains('ghostToken'), isFalse);
  });

  test('源码公开成员 ↔ 登记表双向核对（缺失名单给出）', () {
    final md = File(_registryPath).readAsStringSync();
    final src = <String, Set<String>>{
      'AppTokens': classMembers(File('lib/core/design_tokens.dart').readAsStringSync(), 'AppTokens'),
      'AppMotion': classMembers(File('lib/core/app_motion.dart').readAsStringSync(), 'AppMotion'),
      'AppSizes': classMembers(File('lib/core/app_sizes.dart').readAsStringSync(), 'AppSizes'),
      'AppIcons': classMembers(File('lib/core/app_icons.dart').readAsStringSync(), 'AppIcons'),
      'NavTokens': classMembers(File('lib/core/nav_tokens.dart').readAsStringSync(), 'NavTokens'),
      'CapsuleEdgeTokens': classMembers(File('lib/core/capsule_edge_tokens.dart').readAsStringSync(), 'CapsuleEdgeTokens'),
      'AppColors': classMembers(File('lib/core/theme/app_colors.dart').readAsStringSync(), 'AppColors'),
    };
    final missing = <String>[];
    for (final e in src.entries) {
      for (final n in e.value) {
        if (!md.contains('`$n`')) missing.add('${e.key}.$n');
      }
    }
    // 其它令牌类的顶层函数 / 常量
    final seasonal = blankNonCode(File('lib/core/seasonal_tokens.dart').readAsStringSync());
    final shift = blankNonCode(File('lib/core/shift_palette.dart').readAsStringSync());
    final layout = blankNonCode(File('lib/core/layout.dart').readAsStringSync());
    final extras = <String>{
      ...RegExp(r'\bconst\s+ChristmasPalette\s+(\w+)\s*=').allMatches(seasonal).map((m) => m.group(1)!),
      ...RegExp(r'^(?:ChristmasPalette\?|bool)\s+(\w+)\s*\(', multiLine: true).allMatches(seasonal).map((m) => m.group(1)!),
      ...RegExp(r'\bconst\s+(?:List<int>|double|int)\s+(\w+)\s*=').allMatches(shift).map((m) => m.group(1)!),
      ...RegExp(r'^(?:int|double)\s+(\w+)\s*\(', multiLine: true).allMatches(shift).map((m) => m.group(1)!),
      ...RegExp(r'^const\s+double\s+(\w+)\s*=', multiLine: true).allMatches(layout).map((m) => m.group(1)!),
      ...RegExp(r'^MediaQueryData\s+(\w+)\s*\(', multiLine: true).allMatches(layout).map((m) => m.group(1)!),
    };
    for (final n in extras) {
      if (n.startsWith('_')) continue;
      if (!md.contains('`$n`')) missing.add('extra.$n');
    }
    expect(missing, isEmpty, reason: '源码有、登记表缺（逐条补进 ui-tokens-registry.md）：\n${missing.join('\n')}');

    // 反向：登记表各小节表格里的令牌名必须在该小节对应源文件里存在
    final secs = sections(md);
    final stale = <String>[];
    for (final e in _sectionSources.entries) {
      final hit = secs.entries.where((x) => x.key.startsWith(e.key)).toList();
      expect(hit, isNotEmpty, reason: '登记表缺少小节：${e.key}');
      final lines = hit.first.value;
      final srcText = blankNonCode(File(e.value).readAsStringSync());
      final names = tableTokens(lines);
      expect(names, isNotEmpty, reason: '小节 ${e.key} 没有抽到令牌名');
      for (final n in names) {
        if (!RegExp(r'\b' + RegExp.escape(n) + r'\b').hasMatch(srcText)) {
          stale.add('${e.key} 的 `$n` 不在 ${e.value}');
        }
      }
    }
    expect(stale, isEmpty, reason: '登记表有、源码没有：\n${stale.join('\n')}');
  });

  test('命名白名单：当前全量名字 0 违规', () {
    final bad = <String>[];
    for (final n in <String>[
      ...allSourceNames(),
      ...kExistingNames,
    ]) {
      if (!namingOk(n)) bad.add(n);
    }
    expect(bad.toSet(), isEmpty, reason: '命名白名单外/违规：${bad.toSet().join(', ')}');
  });

  test('removedTokens：已删不在源码、保留仍在且登记表有记录', () {
    final md = File(_registryPath).readAsStringSync();
    final src = allSourceNames();
    final sec5 = RegExp(r'## 5\.[^\n]*\n([\s\S]*)$').firstMatch(md)!.group(1)!;
    final rows = sec5.split('\n').where((l) => l.trimLeft().startsWith('|') && !l.contains('---'));
    final checked = <String>[];
    for (final row in rows) {
      final cells = row.split('|').map((e) => e.trim()).toList();
      if (cells.length < 4) continue;
      final oldCell = cells[1];
      final status = cells[3];
      final oldNames = RegExp(r'`([^`]+)`').allMatches(oldCell).map((m) => m.group(1)!).toList();
      for (final raw in oldNames) {
        final n = raw.split('.').last;
        if (!RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$').hasMatch(n)) continue;
        checked.add(n);
        if (status.contains('已删')) {
          expect(src.contains(n), isFalse, reason: 'removedTokens 已删的 `$n` 仍在源码令牌类中');
        } else if (status.contains('保留') || status.contains('已别名')) {
          expect(src.contains(n) || n.startsWith('_'), isTrue, reason: 'removedTokens 保留的 `$n` 不在源码中');
        }
      }
    }
    expect(checked, isNotEmpty, reason: 'removedTokens 表没有解析到任何旧名');
    expect(checked.contains('inkMutedLight'), isTrue);
    expect(checked.contains('glassShadow'), isTrue);
  });

  test('用途注释：AppTokens / AppSizes / AppMotion 公开 static const 必须有注释或具名豁免', () {
    final missing = <String>[];
    for (final f in <String>['lib/core/design_tokens.dart', 'lib/core/app_sizes.dart', 'lib/core/app_motion.dart']) {
      final raw = File(f).readAsStringSync().split('\n');
      for (var i = 0; i < raw.length; i++) {
        final m = RegExp(r'^\s*static\s+const\s+.*?\b([A-Za-z_]\w*)\s*=(?!=)').firstMatch(raw[i]);
        if (m == null) continue;
        final n = m.group(1)!;
        if (n.startsWith('_') || kCommentExempt.contains(n)) continue;
        final win = raw.sublist(i >= 3 ? i - 3 : 0, i + 1);
        if (win.any((w) => w.contains('//'))) continue;
        missing.add('$f:${i + 1} $n');
      }
    }
    expect(missing, isEmpty, reason: '公开 static const 缺用途注释（补注释或进 kCommentExempt）：\n${missing.join('\n')}');
  });
}
