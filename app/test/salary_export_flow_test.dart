// app/test/salary_export_flow_test.dart
//
// 工资 CSV 导出端到端（2026-12-24，减少真机依赖 · 批次 2，缺口 1）：
// 不碰真系统「保存到」面板 —— mock `plugins.flutter.io/path_provider`
// （getTemporaryDirectory）与 `com.daoban.shiftassistantpro/settings` 的
// `saveBackupFile`，断言：
//   · 通道入参 method / mime / name 与 sourcePath 此刻存在且内容为带 BOM 的 CSV；
//   · 返回 uri → 「已生成 CSV · 行数」提示；返回 null → 取消；抛异常 → 失败；
//   · 三种结局下临时文件都被 BackupIo 的 finally 删掉。
// 真实系统保存面板 / SAF 文档选择器不在此覆盖范围（见 docs/decisions/salary.md）。
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/features/profile/supporter_store.dart';
import 'package:shiftassistantpro/state/app_settings.dart';

import 'support/salary_test_support.dart';

/// 2026-10（kAnchor 2026-10-15）月薪模板配置导出的预期文件名。
const String _expectedCsvName = 'salary-2026-10-01_2026-10-31.csv';

Map<String, Object?> _argsOf(MethodCall call) =>
    (call.arguments as Map).cast<String, Object?>();

void main() {
  salaryWidgetTestSetUp();

  Future<Directory> setUpSalary(WidgetTester tester) async {
    addTearDown(clearExportMocks);
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSupporterUnlockedKey: true,
      kSalaryEnabledKey: true,
      kSalaryConfigKey: jsonEncode(templateConfig('standard').toJson()),
    });
    final db = await seededDb();
    await pumpSalary(tester, db);
    final tmp =
        (await tester.runAsync(() => Directory.systemTemp.createTemp('salary_export_')))!;
    addTearDown(() {
      if (tmp.existsSync()) tmp.deleteSync(recursive: true);
    });
    mockTempDirectory(tmp);
    return tmp;
  }

  testWidgets('导出成功：通道入参完整、源文件为 BOM+表头 CSV，提示「已生成 CSV · 行数」并删临时文件',
      (tester) async {
    final tmp = await setUpSalary(tester);
    final calls = <MethodCall>[];
    String? sourcePath;
    String? content;
    List<int>? rawBytes;
    var existedWhenCalled = false;
    mockSaveBackupFile((call) async {
      calls.add(call);
      final args = _argsOf(call);
      final path = args['sourcePath'] as String;
      sourcePath = path;
      // 原生侧是在返回前把源文件复制走：此刻源文件必须存在且内容完整。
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
    final call = calls.single;
    expect(call.method, 'saveBackupFile');
    final args = _argsOf(call);
    expect(args['mime'], 'text/csv');
    expect(args['name'], _expectedCsvName);
    expect(args['sourcePath'], startsWith(tmp.path));
    expect(sourcePath, isNotNull);
    expect(File(sourcePath!).existsSync(), isFalse,
        reason: 'BackupIo.saveTempFile 在 finally 里删掉临时文件');
    expect(tmp.listSync(), isEmpty);
    expect(existedWhenCalled, isTrue, reason: '原生复制阶段源文件还不能被删');
    expect(content, isNotNull);
    // Dart 的 utf8.decode 会吞掉开头 BOM，所以 BOM 直接看原始字节（EF BB BF）。
    expect(rawBytes!.take(3).toList(), [0xEF, 0xBB, 0xBF],
        reason: 'Excel 认 UTF-8 BOM');
    expect(content, contains('项目,金额（元）,说明'), reason: content);
    expect(content, contains('姓名,张三'));
    expect(content, contains('基本工资,4500.00'));
    expect(content, contains('应发合计,'));
    final snackText = tester
        .widgetList<Text>(find.descendant(
            of: find.byType(SnackBar), matching: find.byType(Text)))
        .map((t) => t.data)
        .toList();
    expect(snackText.length, 1);
    expect(snackText.single, startsWith('${L10n.exportDone} · '));
    expect(RegExp(r' · [0-9]+$').hasMatch(snackText.single!), isTrue,
        reason: '提示应带本次行数：${snackText.single}');
    await disposeSalary(tester);
  });

  testWidgets('导出取消：原生返回 null → 提示已取消导出，临时文件同样删掉',
      (tester) async {
    final tmp = await setUpSalary(tester);
    String? sourcePath;
    var existedWhenCalled = false;
    mockSaveBackupFile((call) async {
      sourcePath = _argsOf(call)['sourcePath'] as String;
      // 不在 handler 里 expect：_openExport 的 catch 会把 TestFailure 吞成「导出失败」。
      existedWhenCalled = File(sourcePath!).existsSync();
      return null;
    });

    await tester.tap(find.byKey(const Key('salary-export-button')));
    await settleExport(tester, find.text(L10n.exportCancelled));

    expect(sourcePath, isNotNull);
    expect(existedWhenCalled, isTrue, reason: '原生复制阶段源文件还不能被删');
    expect(File(sourcePath!).existsSync(), isFalse);
    expect(tmp.listSync(), isEmpty);
    expect(find.text(L10n.exportCancelled), findsOneWidget);
    expect(find.textContaining(L10n.exportDone), findsNothing);
    await disposeSalary(tester);
  });

  testWidgets('导出失败：原生抛 PlatformException → 提示导出失败，临时文件仍删掉',
      (tester) async {
    final tmp = await setUpSalary(tester);
    String? sourcePath;
    var existedWhenCalled = false;
    mockSaveBackupFile((call) async {
      sourcePath = _argsOf(call)['sourcePath'] as String;
      // 不在 handler 里 expect：_openExport 的 catch 会把 TestFailure 吞成「导出失败」。
      existedWhenCalled = File(sourcePath!).existsSync();
      throw PlatformException(code: 'SAVE_BACKUP_FAILED');
    });

    await tester.tap(find.byKey(const Key('salary-export-button')));
    await settleExport(tester, find.text(L10n.exportFailed));

    expect(tester.takeException(), isNull,
        reason: '_openExport 自己 catch 掉并转成失败提示');
    expect(sourcePath, isNotNull);
    expect(existedWhenCalled, isTrue, reason: '原生复制阶段源文件还不能被删');
    expect(File(sourcePath!).existsSync(), isFalse);
    expect(tmp.listSync(), isEmpty);
    expect(find.text(L10n.exportFailed), findsOneWidget);
    await disposeSalary(tester);
  });
}
