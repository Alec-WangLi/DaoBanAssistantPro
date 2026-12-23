// app/tool/visual/golden_screens_test.dart
//
// **像素金样：Linux CI 是唯一基准平台。**
//
// 为什么不在 Windows 本机比、不提交「本机生成」的金样：图是字体光栅化画出来的，
// 不同操作系统 / 字体栈 / Skia 构建之间会有亚像素级差异；拿 Windows 生成的基准
// 去卡 Linux runner（或反过来）只会制造假红。金样只在 `ubuntu-latest` 上生成与
// 比对，基准文件入库前**不伪造**（未生成的路径会让对比 job 红 —— 这是如实信号）。
//
// 字体策略：沿用仓库内三份字体字节（`test/fonts/`：Roboto / MaterialIcons /
// NotoSansSC，`ensureVisualFonts()` 加载），不用 Ahem（Ahem 没有 CJK 字形，
// 量不出中文排版差异）。同一 Linux runner 镜像上字节一致。
//
// 运行条件（两道闸，缺一即跳过并保留确定性自检）：
//   1) `Platform.isLinux` —— Windows / macOS 不比对像素金样；
//   2) 环境变量 `VISUAL_GOLDEN=1` —— 让每日全量 `flutter test tool/visual/`
//      默认跳过像素比对（Linux 金样比对只由 `.github/workflows/visual.yml` 的
//      golden job 显式打开；基准 9 张已入库 `app/tool/visual/goldens/`）。
//
// 本地验证（Windows 也能跑）：
//   bash tools/flutter-test.sh --no-pub tool/visual/golden_screens_test.dart
//   → 确定性自检始终执行（同屏两次渲染 PNG 字节必须一致、尺寸 = 逻辑 dp × 2）；
//     Linux 金样用例按上面两道闸跳过。
// 本机诊断（任意平台跑同一采集 + 比对路径，产物落 gitignored 的
// `app/build/visual/goldens_diag/`，不碰正式 `goldens/`；目录缺失时按需创建，
// 不依赖 `app/build/visual/` 事先存在）：
//   VISUAL_GOLDEN_DIAG=1 bash tools/flutter-test.sh --no-pub --update-goldens \
//     tool/visual/golden_screens_test.dart   # 先写入诊断金样
//   VISUAL_GOLDEN_DIAG=1 bash tools/flutter-test.sh --no-pub \
//     tool/visual/golden_screens_test.dart   # 再逐像素比对
// Linux CI：
//   VISUAL_GOLDEN=1 flutter test tool/visual/golden_screens_test.dart
//   VISUAL_GOLDEN=1 flutter test --update-goldens tool/visual/golden_screens_test.dart
//   （生成后由人下载 artifact / 提交 `app/tool/visual/goldens/*.png`；不自动提交）

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shiftassistantpro/data/app_repository.dart';

import '../../test/support/fixed_clock.dart';
import 'visual_harness.dart';
import 'visual_screens.dart';

/// 金样用例清单（精选核心屏，覆盖新增主流宽度 393×873 / 工作机横屏 / 浅深 / 英）。
const List<
    ({
      String name,
      String slug,
      String deviceId,
      Brightness brightness,
      String language,
    })> kGoldenCases = <({
  String name,
  String slug,
  String deviceId,
  Brightness brightness,
  String language,
})>[
  (
    name: '00_home_shell_phone393_light',
    slug: '00_home_shell',
    deviceId: 'phone_393',
    brightness: Brightness.light,
    language: 'zh',
  ),
  (
    name: '00_home_shell_phone393_dark',
    slug: '00_home_shell',
    deviceId: 'phone_393',
    brightness: Brightness.dark,
    language: 'zh',
  ),
  (
    name: '01_calendar_phone393_light',
    slug: '01_calendar',
    deviceId: 'phone_393',
    brightness: Brightness.light,
    language: 'zh',
  ),
  (
    name: '01_calendar_phone393_dark',
    slug: '01_calendar',
    deviceId: 'phone_393',
    brightness: Brightness.dark,
    language: 'zh',
  ),
  (
    name: '02_editor_phone393_light',
    slug: '02_editor',
    deviceId: 'phone_393',
    brightness: Brightness.light,
    language: 'zh',
  ),
  (
    name: '05_todos_phone393_light',
    slug: '05_todos',
    deviceId: 'phone_393',
    brightness: Brightness.light,
    language: 'zh',
  ),
  (
    name: '06_alarm_phone393_dark',
    slug: '06_alarm',
    deviceId: 'phone_393',
    brightness: Brightness.dark,
    language: 'zh',
  ),
  (
    name: '07_profile_phone393_en_light',
    slug: '07_profile',
    deviceId: 'phone_393',
    brightness: Brightness.light,
    language: 'en',
  ),
  (
    name: '06_alarm_work_landscape_light',
    slug: '06_alarm',
    deviceId: 'work_landscape',
    brightness: Brightness.light,
    language: 'zh',
  ),
];

Future<Uint8List> _capturePng(WidgetTester tester, GlobalKey boundaryKey) async {
  final boundary = boundaryKey.currentContext!.findRenderObject()!
      as RenderRepaintBoundary;
  late Uint8List bytes;
  await tester.runAsync(() async {
    final ui.Image image = await boundary.toImage(pixelRatio: kVisualDpr);
    final ByteData? data =
        await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    bytes = data!.buffer.asUint8List();
  });
  return bytes;
}

Future<Uint8List> _renderOne(
  WidgetTester tester, {
  required String slug,
  required String deviceId,
  required Brightness brightness,
  required String language,
}) async {
  final screen = visualScreens.firstWhere((s) => s.slug == slug,
      orElse: () => throw StateError('屏单里没有 $slug —— 屏改名了？'));
  useStandardGlassTier();
  final db = await makeVisualDatabase();
  final extraPrefs = <String, Object>{
    ...(screen.needsOnboardingPrefs ? onboardingPrefs : const {}),
    ...screenExtraPrefs(screen.slug),
  };
  if (extraPrefs['liquidGlass'] == true) useLiquidGlassTier();
  try {
    final key = await pumpScreen(
      tester,
      home: await screen.build(db),
      overrides: <Override>[databaseProvider.overrideWithValue(db)],
      device: deviceProfile(deviceId),
      brightness: brightness,
      language: language,
      extraPrefs: extraPrefs,
    );
    return await _capturePng(tester, key);
  } finally {
    await teardownVisual(tester);
    await db.close();
  }
}

/// 诊断金样目录（相对测试文件所在目录 tool/visual/ → gitignored 的
/// app/build/visual/goldens_diag）。
const String kGoldenDiagDir = '../../build/visual/goldens_diag';

/// 金样 uri 的解析基准目录（与 `matchesGoldenFile` 内部 comparator 同源：
/// LocalFileComparator.basedir = 测试文件所在目录）。
Uri _goldenBaseDir() {
  final comparator = goldenFileComparator;
  if (comparator is LocalFileComparator) return comparator.basedir;
  return Uri.directory('${Directory.current.path}${Platform.pathSeparator}');
}

/// 诊断模式先按需创建金样目录（含缺失的父目录）。
/// `matchesGoldenFile` 比对模式只读、不建目录 —— 干净构建（app/build/visual
/// 不存在）下诊断比对会报 non-existent file；这里提前建好，不再依赖出图步骤
/// 先碰过 build/visual。`diag=false` 时什么都不做（正式 goldens/ 已入库）。
void ensureDiagnosticGoldenDir(
  String goldenDir, {
  required bool diag,
  required Uri Function() baseDir,
}) {
  if (!diag) return;
  Directory.fromUri(baseDir().resolve(goldenDir)).createSync(recursive: true);
}

void main() {
  // 固定时钟：2026-10-15（kAnchor，5 行月）—— 视觉截图 / 基线 / 金样不随墙钟漂移。
  useFixedNow();
  // 本机诊断开关：任意平台走同一采集 + 比对路径，金样路径改到 gitignored 的
  // build/visual/goldens_diag/，不污染正式 goldens/。仅用于复现 / 验证采集与
  // matchesGoldenFile 路径；正式像素基准仍只认 Linux CI。
  final bool goldenDiag = Platform.environment['VISUAL_GOLDEN_DIAG'] == '1';
  setUpAll(() async {
    await initializeDateFormatting('zh');
    await initializeDateFormatting('en');
    await ensureVisualFonts();
    ensureDiagnosticGoldenDir(kGoldenDiagDir, diag: goldenDiag, baseDir: _goldenBaseDir);
  });
  setUp(setUpVisualPrefs);

  // 确定性自检：跨平台都跑（不需要金样文件）——同一屏两次渲染，PNG 字节必须
  // 逐字节一致；PNG IHDR 尺寸 = 逻辑 dp × kVisualDpr（786×1746 for 393×873）。
  testWidgets('矩阵出图确定性：同屏两次渲染 PNG 字节一致且尺寸正确', (tester) async {
    failOnOverflow(tester);
    final first = await _renderOne(
      tester,
      slug: '00_home_shell',
      deviceId: 'phone_393',
      brightness: Brightness.light,
      language: 'zh',
    );
    final second = await _renderOne(
      tester,
      slug: '00_home_shell',
      deviceId: 'phone_393',
      brightness: Brightness.light,
      language: 'zh',
    );
    expect(first, orderedEquals(second),
        reason: '同一屏同一档两次渲染的 PNG 字节必须一致（工装确定性）');
    // PNG 签名 + IHDR：bytes 0..8 = \x89PNG\r\n\x1a\n；宽高在 16..24 大端。
    expect(first.sublist(0, 8), <int>[137, 80, 78, 71, 13, 10, 26, 10]);
    final bd = ByteData.sublistView(first);
    final w = bd.getUint32(16);
    final h = bd.getUint32(20);
    expect(w, (kPhone393Size.width * kVisualDpr).round(), reason: 'PNG 宽');
    expect(h, (kPhone393Size.height * kVisualDpr).round(), reason: 'PNG 高');
  });

  test('自证：诊断金样目录缺失时按需创建（不依赖 app/build/visual 预先存在）', () {
    final tmp = Directory.systemTemp.createTempSync('visual-golden-diag-');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final base = tmp.uri.resolve('tool/visual/');
    final target = Directory.fromUri(base.resolve(kGoldenDiagDir));
    // 未开诊断：不创建（正式流程不碰 goldens_diag）。
    ensureDiagnosticGoldenDir(kGoldenDiagDir, diag: false, baseDir: () => base);
    expect(target.existsSync(), isFalse);
    // 开诊断：父目录 build/visual 整个缺失也一次建好。
    ensureDiagnosticGoldenDir(kGoldenDiagDir, diag: true, baseDir: () => base);
    expect(target.existsSync(), isTrue);
  });

  final bool goldenEnabled =
      Platform.isLinux && Platform.environment['VISUAL_GOLDEN'] == '1';
  final bool runGolden = goldenEnabled || goldenDiag;
  // 相对 test 文件目录（app/tool/visual/）→ app/build/visual/goldens_diag（gitignored）。
  final String goldenDir = goldenDiag ? kGoldenDiagDir : 'goldens';

  for (final c in kGoldenCases) {
    testWidgets(
      '金样（Linux CI）· ${c.name}',
      (tester) async {
        failOnOverflow(tester);
        final bytes = await _renderOne(
          tester,
          slug: c.slug,
          deviceId: c.deviceId,
          brightness: c.brightness,
          language: c.language,
        );
        // 与 Linux 基准逐像素比对（字节级）；`--update-goldens` 时由框架写入
        // `app/tool/visual/goldens/<name>.png`（诊断模式下写 build/visual/goldens_diag/）。
        //
        // ⚠️ 必须包在 `tester.runAsync` 里：`matchesGoldenFile` 收到 `List<int>`
        // 字节时**不会**自己进 `binding.runAsync`（只有 Finder / ui.Image 分支才
        // 进），而是直接在 widget 测试的 fake async 区里调 `LocalFileComparator`
        // 的 `File.readAsBytes / writeAsBytes`——真实 I/O 的 future 在那里永不
        // 完成，Linux CI 上第一张金样就挂满 10 分钟被 job 取消（2026-12-23 实证；
        // `VISUAL_GOLDEN_DIAG=1` 本机同样复现）。包进来后读写与逐像素比对都在
        // 真实异步区执行。
        await tester.runAsync(() async {
          await expectLater(
            bytes,
            matchesGoldenFile('$goldenDir/${c.name}.png'),
          );
        });
      },
      skip: !runGolden, // 像素金样只认 Linux CI（VISUAL_GOLDEN=1）；本机诊断用 VISUAL_GOLDEN_DIAG=1
    );
  }
}
