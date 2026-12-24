// app/test/support/salary_test_support.dart
//
// 工资域 widget 测试共用夹具（2026-12-24，减少真机依赖·批次 2）：
//   · 内存 Drift 库：emptyDb / blankDb / seededDb；
//   · pumpSalary / pumpSettings（ProviderScope + 固定时钟 + 视图尺寸 / viewInsets）；
//   · tapSalary / enterSalary / disposeSalary（可滚动列表里点 / 填 / 拆树）；
//   · templateConfig / salaryPageConfig / inSalaryLines（虚构模板配置与明细卡定位）；
//   · 导出链路的两个 MethodChannel mock（path_provider 临时目录 + settings.saveBackupFile）
//     与 settleExport（让真实 dart:io 在假时钟里跑完再 pump）。
//
// 原先这些 helper 长在 `salary_template_ui_test.dart` 里；批次 2 新增导出 /
// 键盘 / 黄金链路三份用例都要用，抽到这里一份实现，避免各抄一套走偏。
// E16：被 ≥3 个测试文件复用才进 support/。
import 'dart:io';

import 'package:drift/drift.dart' as drift show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/data/app_repository.dart';
import 'package:shiftassistantpro/domain/salary_config.dart';
import 'package:shiftassistantpro/domain/salary_items.dart';
import 'package:shiftassistantpro/domain/salary_templates.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';
import 'package:shiftassistantpro/features/profile/supporter_store.dart';
import 'package:shiftassistantpro/features/salary/salary_cards.dart';
import 'package:shiftassistantpro/features/salary/salary_screen.dart';
import 'package:shiftassistantpro/features/salary/salary_settings_screen.dart';
import 'package:shiftassistantpro/state/app_settings.dart';

import 'fixed_clock.dart';
import 'plugin_channels.dart';

/// 每个工资 widget 测试文件在 `main()` 顶部调一次：固定时钟（E5）、初始化
/// 日期格式、每个用例重置 locale 与支持者 / 工资开关 prefs。
void salaryWidgetTestSetUp() {
  useFixedNow();
  setUpAll(() async {
    await initializeDateFormatting('zh');
    drift.driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });
  setUp(() {
    L10n.locale = 'zh';
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
    });
  });
}

Future<AppDatabase> emptyDb() async {
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  addTearDown(db.close);
  return db;
}

/// 只有一张空白班表（跟随法定节假日 / 没排过班）。
Future<AppDatabase> blankDb() async {
  final db = await emptyDb();
  await AppRepository(db).saveSchedule(
    name: '空白班表',
    anchorDate: DateTime.utc(2026, 10, 1),
    classes: const [],
    cycle: const [],
    makeCurrent: true,
    teamCount: 1,
    teamNames: const ['我'],
    teamOffsets: const [0],
  );
  return db;
}

/// 2026-10-01 起「白班 12h、休」两天循环的已排班库。
Future<AppDatabase> seededDb() async {
  final db = await emptyDb();
  await AppRepository(db).saveSchedule(
    name: '两班循环',
    anchorDate: DateTime.utc(2026, 10, 1),
    classes: const [
      ShiftClass(name: '白班', abbr: '白', startMinute: 8 * 60, endMinute: 20 * 60),
      ShiftClass(name: '休息', abbr: '休', isRest: true),
    ],
    cycle: const [0, 1],
    makeCurrent: true,
    teamCount: 1,
    teamNames: const ['我'],
    teamOffsets: const [0],
  );
  return db;
}

/// 把工资页挂进真 ProviderScope。`viewInsetsBottom` 单位是逻辑 dp（DPR 固定 1.0）。
Future<void> pumpSalary(
  WidgetTester tester,
  AppDatabase db, {
  Size size = const Size(420, 2400),
  double viewInsetsBottom = 0,
}) async {
  stubPluginChannels();
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetViewInsets);
  if (viewInsetsBottom > 0) {
    tester.view.viewInsets = FakeViewPadding(bottom: viewInsetsBottom);
  }
  await tester.pumpWidget(ProviderScope(
    key: ValueKey(db),
    overrides: [databaseProvider.overrideWithValue(db)],
    child: const MaterialApp(home: SalaryScreen()),
  ));
  await tester.pumpAndSettle();
}

/// 挂一个带 open-settings 按钮的壳，点一下进入工资设置页。
Future<void> pumpSettings(
  WidgetTester tester,
  AppDatabase db, {
  Size size = const Size(420, 4000),
}) async {
  stubPluginChannels();
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(ProviderScope(
    key: ValueKey(db),
    overrides: [databaseProvider.overrideWithValue(db)],
    child: MaterialApp(
      home: Consumer(
        builder: (context, ref, _) {
          ref.watch(appSettingsProvider);
          return Scaffold(
            body: Center(
              child: Builder(
                builder: (context) => TextButton(
                  key: const Key('open-settings'),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => const SalarySettingsScreen()),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          );
        },
      ),
    ),
  ));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('open-settings')));
  await tester.pumpAndSettle();
}

Future<void> disposeSalary(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 20));
}

Future<void> tapSalary(WidgetTester tester, Finder f) async {
  if (f.evaluate().isEmpty) {
    await tester.scrollUntilVisible(f, 200,
        scrollable: find.byType(Scrollable).last);
    await tester.pumpAndSettle();
  } else {
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
  }
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Future<void> enterSalary(WidgetTester tester, Key key, String text) async {
  final f = find.byKey(key);
  if (f.evaluate().isEmpty) {
    await tester.scrollUntilVisible(f, 200,
        scrollable: find.byType(Scrollable).last);
  }
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.enterText(f, text);
  await tester.pump();
}

/// 指定模板的虚构配置（金额全是虚构数字）。
SalaryConfig templateConfig(
  String id, {
  SalaryEmploymentType employment = SalaryEmploymentType.none,
  SalaryConfig base = const SalaryConfig(),
}) {
  final c = applySalaryTemplate(base, id, employment: employment);
  return c.copyWith(
    name: '张三',
    basicCents: 450000,
    fixedCents: 30000,
    bonusCents: 50000,
    nightAllowanceCents: 2000,
    socialEnabled: true,
    taxEnabled: true,
  );
}

/// 工资页勾项显隐用的配置（金额全为虚构）：含 12 个勾项里的多数明细行 +
/// 不受勾项控制的核心行（基本工资 / 年终奖收入 / 其他加项扣项）。
SalaryConfig salaryPageConfig(List<String> shownItems) =>
    templateConfig('standard').copyWith(
      otherAllowanceCents: 10000,
      otherAddCents: 5000,
      otherDeductCents: 4000,
      annuityCents: 5000,
      monthAdjustments: const {202610: 20000},
      yearEndBonuses: const {202610: 12000},
      customAddItems: const [
        SalaryCustomItem(id: 'c1', label: '岗位工资', amountCents: 60000),
      ],
      customDeductItems: const [
        SalaryCustomItem(id: 'c1', label: '住宿费', amountCents: 15000),
      ],
      shownItems: shownItems,
    );

/// 只在「工资明细」卡里找文本（避免和同名卡片行如「年终奖」混淆）。
Finder inSalaryLines(String text) => find.descendant(
    of: find.byType(SalaryLinesCard), matching: find.text(text));

// ── 导出链路 mock（不碰真实系统保存面板 / 缓存目录）──────────────────────

const String kPathProviderChannel = 'plugins.flutter.io/path_provider';
const String kSettingsChannel = 'com.daoban.shiftassistantpro/settings';

/// 把 `getTemporaryDirectory()` 指到测试自建目录（DPR / 真实缓存目录都不碰）。
void mockTempDirectory(Directory dir) {
  stubPluginChannel(kPathProviderChannel, (call) async {
    if (call.method == 'getTemporaryDirectory') return dir.path;
    return null;
  });
}

/// 接管 settings 通道的 `saveBackupFile`：MethodCall 原样交回给断言。
void mockSaveBackupFile(PluginChannelHandler handler) {
  stubPluginChannel(kSettingsChannel, (call) async {
    if (call.method == 'saveBackupFile') return handler(call);
    return null;
  });
}

/// 撤销导出用到的两个通道 mock，避免 handler 泄漏到下一个用例。
void clearExportMocks() {
  stubPluginChannel(kPathProviderChannel, null);
  stubPluginChannel(kSettingsChannel, null);
}

/// `_openExport` 里的临时文件读写是真实 dart:io：在 testWidgets 的假时钟里
/// 交替让真实事件循环跑一小段并 pump 一帧，直到 [until] 出现（最多 20 轮）。
Future<void> settleExport(WidgetTester tester, Finder until) async {
  for (var i = 0; i < 20; i++) {
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump();
    if (until.evaluate().isNotEmpty) break;
  }
  await tester.pumpAndSettle();
}
