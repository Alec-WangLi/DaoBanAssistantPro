// app/test/salary_e2e_flow_test.dart
//
// 工资模块组件级黄金链路（2026-12-24，减少真机依赖 · 批次 2，缺口 6）：
// 真 ProviderScope + 内存 Drift + Mock SharedPreferences + 导出通道 mock：
//   空态（未配置）→ 向导 3 步保存 → 工资页应发 / 到手数字与明细 → 点导出走
//   mock 校验 CSV 落盘内容 → 拆掉整棵 ProviderScope 重 pump（界面冷启动）
//   → 配置仍在、数字不变。
// 边界：重 pump 代表「界面冷启动」，不是进程被杀后的平台层重启；系统保存面板、
// 真实 IME、OEM 字体 / 权限弹窗仍不在 widget 测试覆盖范围。
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/domain/salary_config.dart';
import 'package:shiftassistantpro/features/salary/salary_template_wizard.dart';
import 'package:shiftassistantpro/state/app_settings.dart';

import 'support/salary_test_support.dart';

void main() {
  salaryWidgetTestSetUp();

  testWidgets('黄金链路：空态 → 向导保存 → 工资页出数 → 导出 mock → 重建仍一致',
      (tester) async {
    addTearDown(clearExportMocks);
    final db = await seededDb();
    await pumpSalary(tester, db);

    // 1) 空态：未配置显示引导卡，从模板入口进向导（默认模板 = 标准月薪）。
    expect(find.byKey(const Key('salary-gross')), findsNothing);
    await tapSalary(tester, find.byKey(const Key('salary-template-start')));
    expect(find.byType(SalaryTemplateWizardScreen), findsOneWidget);
    await tapSalary(
        tester, find.byKey(const Key('salary-wizard-template-standard')));
    await tapSalary(tester, find.byKey(const Key('salary-wizard-next')));
    await enterSalary(tester, const Key('salary-wizard-basic'), '5000');
    await tapSalary(tester, find.byKey(const Key('salary-wizard-next')));

    // 2) 第 3 步预览：记下应发 / 到手文本。
    final previewGross = tester
        .widget<Text>(find.byKey(const Key('salary-wizard-preview-gross')))
        .data!;
    final previewNet = tester
        .widget<Text>(find.byKey(const Key('salary-wizard-preview-net')))
        .data!;
    expect(previewGross, contains('¥'));
    expect(previewNet, contains('¥'));
    await tapSalary(tester, find.byKey(const Key('salary-wizard-save')));
    expect(find.byType(SalaryTemplateWizardScreen), findsNothing);

    // 3) 回到工资页：数字与向导预览一致，明细有基本工资行。
    expect(tester.widget<Text>(find.byKey(const Key('salary-gross'))).data,
        previewGross);
    expect(tester.widget<Text>(find.byKey(const Key('salary-net'))).data,
        previewNet);
    expect(inSalaryLines(L10n.salaryLineBasic), findsOneWidget);

    // 4) 导出 CSV：走 mock 的两个通道，校验内容后返回 uri。
    final tmp =
        (await tester.runAsync(() => Directory.systemTemp.createTemp('salary_e2e_')))!;
    addTearDown(() {
      if (tmp.existsSync()) tmp.deleteSync(recursive: true);
    });
    mockTempDirectory(tmp);
    final calls = <MethodCall>[];
    String? sourcePath;
    List<int>? rawBytes;
    String? content;
    var existedWhenCalled = false;
    mockSaveBackupFile((call) async {
      calls.add(call);
      final args = (call.arguments as Map).cast<String, Object?>();
      final path = args['sourcePath'] as String;
      sourcePath = path;
      existedWhenCalled = File(path).existsSync();
      if (existedWhenCalled) {
        rawBytes = File(path).readAsBytesSync();
        content = utf8.decode(rawBytes!);
      }
      return <String, Object>{'uri': 'content://saved/salary.csv'};
    });
    await tester.tap(find.byKey(const Key('salary-export-button')));
    await settleExport(tester, find.textContaining(L10n.exportDone));
    expect(calls.length, 1);
    expect(calls.single.method, 'saveBackupFile');
    expect((calls.single.arguments as Map)['name'],
        'salary-2026-10-01_2026-10-31.csv');
    expect(find.textContaining(L10n.exportDone), findsOneWidget,
        reason: '导出成功提示应出现（不是导出失败）');
    expect(existedWhenCalled, isTrue);
    // Dart 的 utf8.decode 会吞掉开头 BOM，所以 BOM 直接看原始字节。
    expect(rawBytes!.take(3).toList(), [0xEF, 0xBB, 0xBF]);
    expect(content, contains('项目,金额（元）,说明'), reason: content);
    expect(content, contains('基本工资,5000.00'), reason: content);
    expect(content, contains('应发合计,'), reason: content);
    expect(File(sourcePath!).existsSync(), isFalse);
    expect(tmp.listSync(), isEmpty);

    // 5) 拆树重 pump（新 ProviderScope 重新从 prefs 读配置）：配置与数字不变。
    await disposeSalary(tester);
    final sp = await SharedPreferences.getInstance();
    final saved = parseSalaryConfig(sp.getString(kSalaryConfigKey));
    expect(saved.templateId, 'standard');
    expect(saved.basicCents, 500000);
    expect(saved.socialEnabled, isTrue);
    expect(saved.taxEnabled, isTrue);

    await pumpSalary(tester, db);
    expect(tester.widget<Text>(find.byKey(const Key('salary-gross'))).data,
        previewGross);
    expect(tester.widget<Text>(find.byKey(const Key('salary-net'))).data,
        previewNet);
    expect(inSalaryLines(L10n.salaryLineBasic), findsOneWidget);
    await disposeSalary(tester);
  });
}
