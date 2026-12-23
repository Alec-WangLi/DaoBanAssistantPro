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
// ②③④ 的**既有存量问题**登记在 `known_defects.json`（schema 2，规则实现在
// `invariant_baseline.dart`）。两类发现分开记账：
//   - 平台无关（overflow / text）：精确签名（截断方式 / 框高差等量级）+ 单配置
//     最大出现次数；Windows 与 Linux 实测签名集合一致。
//   - 平台敏感（tap / contrast）：**稳定身份**（屏 × 类别 × 主体 × 阈值/字号，
//     不含随字体光栅化、布局亚像素、玻璃模糊漂移的实测值）+ 按平台
//     （`Platform.operatingSystem`）分片存储 / 比较的量级：
//       · tap：实测尺寸 token（WxH）。实证 Windows/Linux 差 0.1~1dp（123.1 vs
//         123、行高 41 vs 42），且个别身份一侧少一个量级（07_profile `Enable`
//         的 66.3x36 只在一侧出现）。
//       · contrast：0.1 对比度桶（<=x.x）。实证同键跨平台比值差最大 2.6（工具
//         提示行 3.7 vs 1.1），桶集合形态不同（1 个 vs 4 个），边界键会在一侧
//         整体通过（如 en "Today"）——任何统一容差都压不住，只能按平台校准。
// 判据（同一份基线、同一套比较规则；两个平台各自与本平台切片比）：
//   - 新身份 / 新量级（新增缺陷，或尺寸、对比度恶化到新量级）→ 红；
//   - 同一量级在某配置里出现次数超过基线 → 红；
//   - 本平台切片里的量级在整套矩阵里一次都没再出现 → 红（提示已修复，去更新基线）。
// 已知局限（如实）：计数是「单配置最大出现次数」——同一签名/量级若开始出现在
// 另一个配置，只要单配置内次数不增、量级不变，不会触发红（JSON 体积控制）；
// 新身份 / 新量级 / 次数激增 / 消失仍会红。见 `docs/decisions/ui-rules.md`。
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
// 更新模式带完整性守卫：本轮未成功跑满预期矩阵（用例失败 / 过滤 / 中途退出）时
// **拒绝覆盖基线**并直接失败（`baselineUpdateIncompleteReason`）。
// 更新只替换**当前平台**的 tap / contrast 切片（保留另一平台切片）；Linux CI 刷新走
// `.github/workflows/visual.yml` 的 `update_baseline=true`（上传 artifact，不自动提交）。
// 诊断：`VISUAL_PLATFORM_OVERRIDE=linux` 可拿本机实际结果去比另一个平台的切片
// （只影响比较，不影响更新写入；用来核对 Linux 切片是否与本机结果等价）。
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
import 'invariant_baseline.dart';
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

/// 受测语言（浅色 / 深色共用）。
const List<String> kInvariantLanguages = <String>['zh', 'en'];

/// 深色只跑标准 / 特大两档（理由见文件头）。
const List<AppFontSize> kInvariantDarkFontSizes = <AppFontSize>[
  AppFontSize.standard,
  AppFontSize.extraLarge,
];

/// 基线文件路径（相对 `app/`，与 flutter test 的工作目录一致）。
const String kKnownDefectsPath = 'tool/visual/known_defects.json';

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
  test('自证：点击目标解析为「稳定身份 + 实测尺寸」', () {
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
    expect(issues[0].identity, 'tap|上个月|min=48x48');
    expect(issues[0].measure, '40x40');
    expect(issues[1].identity, 'tap|确定|min=48x48');
    expect(issues[1].measure, '36x32');
    // 尺寸恶化只改量级，不换身份（身份跨平台稳定）。
    final worse = parseTapFailures(reason.replaceFirst(
        'found Size(40.0, 40.0)', 'found Size(38.0, 38.0)'));
    expect(worse.first.identity, issues.first.identity);
    expect(worse.first.measure, isNot(issues.first.measure));
  });

  test('自证：对比度解析为「稳定身份 + 0.1 桶量级」', () {
    const reason = 'SemanticsNode#18(Rect.fromLTRB(224.9, 6.0, 271.8, 21.0), '
        'label: "2 项待办", textDirection: ltr):\n'
        'Expected contrast ratio of at least 4.5 but found 4.37 for a font size of 12.0.\n'
        'The computed colors was:\n'
        'light - Color(alpha: 1.0000, red: 0.8510, green: 0.8588, blue: 0.9451), '
        'dark - Color(alpha: 1.0000, red: 0.2863, green: 0.3294, blue: 0.8353)\n'
        'See also: https://www.w3.org/TR/UNDERSTANDING-WCAG20/\n';
    final issues = parseContrastFailures(reason);
    expect(issues, hasLength(1));
    expect(issues.single.identity, 'contrast|2 项待办|min=4.5|font=12');
    expect(issues.single.measure, '<=4.3');
    // 4.37 → 4.29 跨桶 → 量级变差；4.38 同桶（不因噪声假红）。
    final worse = parseContrastFailures(reason.replaceFirst('found 4.37', 'found 4.29'));
    expect(worse.single.identity, issues.single.identity);
    expect(worse.single.measure, '<=4.2');
    final same = parseContrastFailures(reason.replaceFirst('found 4.37', 'found 4.38'));
    expect(same.single.measure, issues.single.measure);
  });

  test('自证：布局溢出签名带像素量级', () {
    final six = normalizeOverflow('A RenderFlex overflowed by 6.0 pixels on the bottom.');
    expect(six.signature, 'overflow|RenderFlex|6px|bottom');
    final worse = normalizeOverflow('A RenderFlex overflowed by 8.5 pixels on the bottom.');
    expect(worse.signature, 'overflow|RenderFlex|8.5px|bottom');
    expect(worse.signature, isNot(six.signature));
  });

  test('自证：平台无关类（text）新缺陷 / 加剧 / 修复都能判', () {
    final hits = normalizeTextHits(const <String>[
      '方式 1（段落自己截）▸ 「保存并重排闹钟」',
      '方式 2（容器裁短）▸ 「很长的副标题」（本来需要 30.0，只拿到 20.0）',
      '最宽一行 760.0 > 720 ▸ 「一行太长的说明」',
    ]);
    expect(hits[0].signature, 'text|maxlines|保存并重排闹钟');
    expect(hits[1].signature, 'text|container|很长的副标题|over>=10dp');
    expect(hits[2].signature, 'text|overlong|一行太长的说明|over>=40dp');

    final baseline = InvariantBaseline(
      neutral: <String, Map<String, Map<String, int>>>{
        '01_calendar': <String, Map<String, int>>{
          'text': <String, int>{hits[0].signature: 1},
        },
      },
    );
    final textMap = <String, int>{hits[0].signature: 1};
    final actual = InvariantActual(
      neutral: <String, Map<String, Map<String, int>>>{
        '01_calendar': <String, Map<String, int>>{'text': textMap},
      },
    );
    var diff = diffKnownDefects(actual, baseline, platform: 'linux');
    expect(diff.newOrWorse, isEmpty);
    expect(diff.fixed, isEmpty);

    // 出现新缺陷。
    textMap[hits[1].signature] = 1;
    diff = diffKnownDefects(actual, baseline, platform: 'linux');
    expect(diff.newOrWorse.single, contains('新增'));
    expect(diff.newOrWorse.single, contains('over>=10dp'));

    // 同签名次数加剧。
    textMap[hits[0].signature] = 2;
    diff = diffKnownDefects(actual, baseline, platform: 'linux');
    expect(diff.newOrWorse.any((e) => e.contains('加剧')), isTrue);

    // 基线签名消失（修复）→ 提示更新基线。
    textMap.remove(hits[0].signature);
    diff = diffKnownDefects(actual, baseline, platform: 'linux');
    expect(diff.fixed.single, contains('已消失'));
  });

  test('自证：点击目标按平台分片校准；0.1dp 漂移不假红，超差 / 新增 / 消失仍红', () {
    const id = 'tap|2026年10月|min=48x48';
    final baseline = InvariantBaseline(
      tap: <String, Map<String, Map<String, Map<String, int>>>>{
        '01_calendar': <String, Map<String, Map<String, int>>>{
          id: <String, Map<String, int>>{
            'windows': <String, int>{'123.1x40': 1, '66.3x36': 1},
            'linux': <String, int>{'123x40': 1},
          },
        },
      },
    );
    InvariantActual actualWith(String platform, Map<String, int> sizes) =>
        InvariantActual(
          tap: <String, Map<String, Map<String, int>>>{
            '01_calendar': <String, Map<String, int>>{id: sizes},
          },
        );

    // 同一份基线、两个平台各用本平台切片：0.1dp 漂移 / 一侧缺少量级都不假红。
    var diff = diffKnownDefects(actualWith('linux', {'123x40': 1}), baseline, platform: 'linux');
    expect(diff.newOrWorse, isEmpty);
    expect(diff.fixed, isEmpty);
    diff = diffKnownDefects(actualWith('windows', {'123.1x40': 1, '66.3x36': 1}), baseline,
        platform: 'windows');
    expect(diff.newOrWorse, isEmpty);
    expect(diff.fixed, isEmpty);

    // 缩小到新尺寸 → 新增 / 恶化。
    diff = diffKnownDefects(actualWith('linux', {'119x40': 1}), baseline, platform: 'linux');
    expect(diff.newOrWorse.single, contains('新增'));
    expect(diff.newOrWorse.single, contains('found=119x40'));
    expect(diff.fixed.single, contains('已消失'));

    // 同尺寸单配置次数变多 → 加剧。
    diff = diffKnownDefects(actualWith('windows', {'123.1x40': 2, '66.3x36': 1}), baseline,
        platform: 'windows');
    expect(diff.newOrWorse.single, contains('加剧'));

    // 整键消失（修复）→ 已消失。
    diff = diffKnownDefects(const InvariantActual(), baseline, platform: 'linux');
    expect(diff.fixed.single, contains('已消失'));
  });

  test('自证：对比度按平台分片校准；两平台共用一份基线各自全绿', () {
    const others = 'contrast|其他班组|min=4.5|font=12';
    const today = 'contrast|Today|min=4.5|font=12';
    final baseline = InvariantBaseline(
      contrast: <String, Map<String, Map<String, Map<String, int>>>>{
        '01_calendar': <String, Map<String, Map<String, int>>>{
          others: <String, Map<String, int>>{
            'windows': <String, int>{'<=1.5': 1, '<=2.1': 1},
            'linux': <String, int>{'<=1.1': 1, '<=1.8': 1},
          },
          today: <String, Map<String, int>>{
            // 边界键只在 Windows 观测到失败；Linux 上它整体通过。
            'windows': <String, int>{'<=2.3': 1},
          },
        },
      },
    );
    InvariantActual actualWith(String platform,
            Map<String, Map<String, int>> byIdentity) =>
        InvariantActual(
          contrast: <String, Map<String, Map<String, int>>>{
            '01_calendar': byIdentity,
          },
        );

    // Windows：用自己的切片，全绿。
    var diff = diffKnownDefects(
      actualWith('windows', <String, Map<String, int>>{
        others: <String, int>{'<=1.5': 1, '<=2.1': 1},
        today: <String, int>{'<=2.3': 1},
      }),
      baseline,
      platform: 'windows',
    );
    expect(diff.newOrWorse, isEmpty);
    expect(diff.fixed, isEmpty);

    // Linux：同一份基线、不同切片（Today 在 Linux 不出现，不算修复）。
    diff = diffKnownDefects(
      actualWith('linux', <String, Map<String, int>>{
        others: <String, int>{'<=1.1': 1, '<=1.8': 1},
      }),
      baseline,
      platform: 'linux',
    );
    expect(diff.newOrWorse, isEmpty);
    expect(diff.fixed, isEmpty);

    // Linux 上出现更差的新桶 → 新增。
    diff = diffKnownDefects(
      actualWith('linux', <String, Map<String, int>>{
        others: <String, int>{'<=1.1': 1, '<=1.0': 1},
      }),
      baseline,
      platform: 'linux',
    );
    expect(diff.newOrWorse.single, contains('<=1.0'));
    expect(diff.fixed.single, contains('<=1.8'));

    // 新身份 → 新增；同桶次数变多 → 加剧。
    diff = diffKnownDefects(
      actualWith('windows', <String, Map<String, int>>{
        others: <String, int>{'<=1.5': 2, '<=2.1': 1},
        'contrast|新文案|min=4.5|font=13': <String, int>{'<=1.0': 1},
      }),
      baseline,
      platform: 'windows',
    );
    expect(diff.newOrWorse.any((e) => e.contains('加剧')), isTrue);
    expect(diff.newOrWorse.any((e) => e.contains('新文案')), isTrue);

    // 本平台切片整键消失（修复）→ 已消失。
    diff = diffKnownDefects(
      actualWith('windows', <String, Map<String, int>>{}),
      baseline,
      platform: 'windows',
    );
    expect(diff.fixed.where((e) => e.contains('其他班组')), hasLength(2));
    expect(diff.fixed.where((e) => e.contains('Today')), hasLength(1));
  });

  test('自证：基线更新只替换当前平台切片，保留另一平台（tap 与 contrast）', () {
    const others = 'contrast|其他班组|min=4.5|font=12';
    const tapId = 'tap|上个月|min=48x48';
    final previous = InvariantBaseline(
      neutral: <String, Map<String, Map<String, int>>>{
        '01_calendar': <String, Map<String, int>>{
          'text': <String, int>{'text|maxlines|旧': 1},
        },
      },
      tap: <String, Map<String, Map<String, Map<String, int>>>>{
        '01_calendar': <String, Map<String, Map<String, int>>>{
          tapId: <String, Map<String, int>>{
            'windows': <String, int>{'41x40': 1},
            'linux': <String, int>{'42x40': 1},
          },
        },
      },
      contrast: <String, Map<String, Map<String, Map<String, int>>>>{
        '01_calendar': <String, Map<String, Map<String, int>>>{
          others: <String, Map<String, int>>{
            'windows': <String, int>{'<=1.5': 1},
            'linux': <String, int>{'<=1.1': 1},
          },
        },
      },
    );
    final updatedActual = InvariantActual(
      neutral: <String, Map<String, Map<String, int>>>{
        '01_calendar': <String, Map<String, int>>{
          'text': <String, int>{'text|maxlines|新': 1},
        },
      },
      tap: <String, Map<String, Map<String, int>>>{
        '01_calendar': <String, Map<String, int>>{
          tapId: <String, int>{'40x40': 1},
        },
      },
      contrast: <String, Map<String, Map<String, int>>>{
        '01_calendar': <String, Map<String, int>>{
          others: <String, int>{'<=2.0': 1},
        },
      },
    );
    final encoded = encodeInvariantBaseline(
      updatedActual,
      platform: 'windows',
      previous: previous,
    );
    final decoded = decodeInvariantBaseline(encoded);
    // 当前平台切片被替换；另一平台切片保留。
    expect(decoded.contrast['01_calendar']![others]!['windows'],
        <String, int>{'<=2.0': 1});
    expect(decoded.contrast['01_calendar']![others]!['linux'],
        <String, int>{'<=1.1': 1});
    // note 写明计数口径的已知局限（单配置最大出现次数、跨配置同签名不合并）。
    final note = '${encoded['note']}';
    expect(note, contains('已知局限'));
    expect(note, contains('跨配置同签名不合并'));
    expect(note, contains('单配置内同一签名/量级的最大出现次数'));
    expect(note, contains('残缺'));
    expect(decoded.tap['01_calendar']![tapId]!['windows'],
        <String, int>{'40x40': 1});
    expect(decoded.tap['01_calendar']![tapId]!['linux'],
        <String, int>{'42x40': 1});
    // 平台无关类随本次跑更新。
    expect(decoded.neutral['01_calendar']!['text'],
        <String, int>{'text|maxlines|新': 1});
    // 当前平台整键消失时，另一平台的观测仍然保留。
    final cleared = encodeInvariantBaseline(
      const InvariantActual(),
      platform: 'windows',
      previous: previous,
    );
    final clearedDecoded = decodeInvariantBaseline(cleared);
    expect(clearedDecoded.contrast['01_calendar']![others]!.containsKey('windows'),
        isFalse);
    expect(clearedDecoded.contrast['01_calendar']![others]!['linux'],
        <String, int>{'<=1.1': 1});
    expect(clearedDecoded.tap['01_calendar']![tapId]!.containsKey('windows'),
        isFalse);
    expect(clearedDecoded.tap['01_calendar']![tapId]!['linux'],
        <String, int>{'42x40': 1});
  });

  test('自证：旧版 schema 1 基线拒收并提示重新生成', () {
    expect(
      () => decodeInvariantBaseline(<String, dynamic>{
        'schema': 1,
        'kind': 'visual_invariant_known_defects',
        'screens': <String, dynamic>{},
      }),
      throwsA(isA<FormatException>()),
    );
  });

  test('自证：更新模式必须跑满预期矩阵才允许覆盖基线', () {
    // 完整跑完 → 放行（正常更新流程不被误伤）。
    expect(
        baselineUpdateIncompleteReason(completedConfigs: 1312, expectedConfigs: 1312),
        isNull);
    // 少跑（--plain-name 过滤 / 中途失败 / 提前退出）→ 拒绝，并写清计数与原因。
    final missing = baselineUpdateIncompleteReason(
        completedConfigs: 1311, expectedConfigs: 1312);
    expect(missing, isNotNull);
    expect(missing, contains('1311 / 1312'));
    expect(missing, contains('拒绝覆盖基线'));
    // 多出来（预期数算错 / 矩阵重复）同样不算完整 —— 必须精确相等。
    expect(
        baselineUpdateIncompleteReason(completedConfigs: 1313, expectedConfigs: 1312),
        isNotNull);
    // 空矩阵 / 非法预期数不能把 0 == 0 当完整。
    expect(baselineUpdateIncompleteReason(completedConfigs: 0, expectedConfigs: 0),
        isNotNull);
    expect(baselineUpdateIncompleteReason(completedConfigs: 0, expectedConfigs: -1),
        isNotNull);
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

  // 本次运行的实测累计：平台无关类（overflow/text）、tap（稳定身份 + 尺寸）、
  // contrast（稳定身份 + 对比度桶，当前平台）。
  final NeutralTally actualNeutral = <String, Map<String, Map<String, int>>>{};
  final MeasuredActualTally actualTap = <String, Map<String, Map<String, int>>>{};
  // slug → 稳定身份 → 对比度桶 → 单配置最大出现次数
  final MeasuredActualTally actualContrast = <String, Map<String, Map<String, int>>>{};
  // 更新模式完整性守卫用：正常跑完（runConfig 未抛错）的配置数。
  int completedConfigs = 0;
  // 本轮预期配置总数：与下方循环用同一组常量推导（改循环必须同步改这里）。
  final int expectedConfigs =
      kInvariantCoreSlugs.length *
              kDeviceMatrix.length *
              AppFontSize.values.length *
              kInvariantLanguages.length +
          kInvariantDarkSlugs.length *
              kDeviceMatrix.length *
              kInvariantDarkFontSizes.length *
              kInvariantLanguages.length;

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
      recordNeutralIssues(
          actualNeutral, slug, 'overflow', overflows.map(normalizeOverflow).toList());

      // ② 文字：截断 + 过宽行（沿用 text_fit_guard 口径）。
      recordNeutralIssues(actualNeutral, slug, 'text', normalizeTextHits(<String>[
        ...truncatedParagraphs(tester),
        ...overlongLines(tester),
      ]));

      // ③ 点击区 ≥48dp（Android 官方口径）。
      final tap = await androidTapTargetGuideline.evaluate(tester);
      recordTapFindings(actualTap, slug, parseTapFailures(tap.reason));

      // ④ 对比度（沿用 contrast_audit_test 的 textContrastGuideline 口径）。
      final contrast = await textContrastGuideline.evaluate(tester);
      recordContrastFindings(
          actualContrast, slug, parseContrastFailures(contrast.reason));
    } finally {
      FlutterError.onError = previousOnError;
      semantics.dispose();
      await teardownVisual(tester);
      await db.close();
    }
    // 只有整个 runConfig 正常走完才计数（try / finally 任一处抛错都不会到这一行）。
    completedConfigs++;
  }

  // 浅色：核心屏 × 全矩阵 × 四档 App 字号 × 中 / 英。
  for (final slug in kInvariantCoreSlugs) {
    final screen = visualScreens.firstWhere((s) => s.slug == slug);
    for (final device in kDeviceMatrix) {
      for (final fontSize in AppFontSize.values) {
        for (final language in kInvariantLanguages) {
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
      for (final fontSize in kInvariantDarkFontSizes) {
        for (final language in kInvariantLanguages) {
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
    final actual = InvariantActual(
      neutral: actualNeutral,
      tap: actualTap,
      contrast: actualContrast,
    );
    final platform = Platform.operatingSystem;
    if (update) {
      // 完整性守卫：本轮未成功跑满预期矩阵时拒绝覆盖基线（文件保持原样）。
      final incomplete = baselineUpdateIncompleteReason(
        completedConfigs: completedConfigs,
        expectedConfigs: expectedConfigs,
      );
      if (incomplete != null) fail('[visual-invariant] $incomplete');
      InvariantBaseline? previous;
      if (file.existsSync()) {
        try {
          previous = decodeInvariantBaseline(
              jsonDecode(file.readAsStringSync()) as Map<String, dynamic>);
        } on FormatException catch (e) {
          stdout.writeln('[visual-invariant] 旧基线无法用于合并、忽略：$e');
        }
      }
      final encoded = encodeInvariantBaseline(
        actual,
        platform: platform,
        previous: previous,
      );
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(
          '${const JsonEncoder.withIndent('  ').convert(encoded)}\n',
          flush: true);
      final neutralCount = actualNeutral.values
          .expand((k) => k.values)
          .expand((m) => m.keys)
          .length;
      final tapCount = actualTap.values
          .expand((k) => k.values)
          .expand((m) => m.keys)
          .length;
      final contrastCount = actualContrast.values
          .expand((k) => k.values)
          .expand((m) => m.keys)
          .length;
      stdout.writeln('[visual-invariant] 基线已写入 ${file.path}'
          '（平台 $platform，跑满 $completedConfigs / $expectedConfigs 配置：'
          'overflow/text $neutralCount 签名，tap $tapCount 量级，'
          'contrast $contrastCount 量级；其它平台 tap/contrast 切片原样保留）');
      return;
    }
    if (!file.existsSync()) {
      fail('缺少基线文件 $kKnownDefectsPath —— 先在干净完整运行后生成：\n'
          '  VISUAL_BASELINE_UPDATE=1 bash tools/flutter-test.sh --no-pub '
          'tool/visual/visual_invariant_test.dart');
    }
    final decoded = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    final baseline = decodeInvariantBaseline(decoded);
    final comparePlatform = currentVisualPlatform();
    final diff = diffKnownDefects(actual, baseline, platform: comparePlatform);
    if (diff.newOrWorse.isEmpty && diff.fixed.isEmpty) return;
    final buf = StringBuffer();
    buf.writeln('比较平台：$comparePlatform'
        '${comparePlatform != platform ? '（仅比较；更新仍写 $platform 切片）' : ''}');
    if (diff.newOrWorse.isNotEmpty) {
      buf.writeln('新增 / 恶化的不变量缺陷（${diff.newOrWorse.length} 条）：');
      for (final l in diff.newOrWorse) {
        buf.writeln('  $l');
      }
      buf.writeln('→ 不允许放宽断言或改生产 UI 来绕过：先区分测试错误 vs 真实缺陷；'
          '真实既有缺陷登记进 $kKnownDefectsPath，并在 '
          'work/notes/visual-matrix/report.md 留明细。');
    }
    if (diff.fixed.isNotEmpty) {
      buf.writeln('基线里已消失的缺陷（${diff.fixed.length} 条，已修复请更新基线）：');
      for (final l in diff.fixed) {
        buf.writeln('  $l');
      }
      buf.writeln('→ 在对应平台复跑 VISUAL_BASELINE_UPDATE=1 重新生成并人审 diff'
          '（Linux 用 visual.yml 的 update_baseline=true 取 artifact）。');
    }
    fail(buf.toString());
  });
}
