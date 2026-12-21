// app/test/salary_export_test.dart
//
// 工资 CSV 导出：BOM + CRLF、表头语言跟 locale、月薪「项目 / 金额 / 说明」、
// 时薪与日薪逐日行、计件逐条记录、负号只给扣款项、引号与逗号转义。
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftassistantpro/core/l10n.dart';
import 'package:shiftassistantpro/domain/piece_work.dart';
import 'package:shiftassistantpro/domain/salary_calc.dart';
import 'package:shiftassistantpro/domain/salary_config.dart';
import 'package:shiftassistantpro/domain/salary_export.dart';
import 'package:shiftassistantpro/domain/schedule_chain.dart';
import 'package:shiftassistantpro/domain/shift_rotation.dart';

const SalaryConfig _monthly = SalaryConfig(
  basicCents: 435000,
  fixedCents: 50000,
  otherAddCents: 20000,
  name: '张三',
  mode: SalaryPayMode.monthly,
);

ShiftClass _work8() => ShiftClass(
    name: '白', abbr: '白', startMinute: 8 * 60, endMinute: 16 * 60);

ShiftSchedule _always(ShiftClass c) => ShiftSchedule(
      name: 't',
      anchorDate: DateTime.utc(1970, 1, 1),
      classes: [c],
      cycle: const [0],
      teamCount: 1,
      teamNames: const ['一班'],
      ourTeamIndex: 0,
      teamOffsets: const [0],
    );

void main() {
  setUp(() => L10n.locale = 'zh');
  tearDown(() => L10n.locale = 'zh');

  test('月薪 CSV：BOM + CRLF、姓名与期间、明细与合计、扣款项带负号', () {
    final r = salaryFor(
      config: _monthly,
      from: DateTime.utc(2026, 11, 1),
      to: DateTime.utc(2026, 11, 30),
      chain: ScheduleChain(fallback: _always(_work8()), fallbackId: 1),
      isStatutory: (_) => false,
      isMakeup: (_) => false,
    );
    final csvCfg = _monthly.copyWith(
        socialEnabled: true, taxEnabled: true, otherDeductCents: 10000);
    final rNet = salaryFor(
      config: csvCfg,
      from: DateTime.utc(2026, 11, 1),
      to: DateTime.utc(2026, 11, 30),
      chain: ScheduleChain(fallback: _always(_work8()), fallbackId: 1),
      isStatutory: (_) => false,
      isMakeup: (_) => false,
    );
    final csv = buildSalaryCsv(
      config: csvCfg,
      result: rNet,
      from: DateTime.utc(2026, 11, 1),
      to: DateTime.utc(2026, 11, 30),
    );
    expect(csv.fileName, 'salary-2026-11-01_2026-11-30.csv');
    expect(csv.csv.startsWith('\uFEFF'), isTrue, reason: 'Excel 认 BOM');
    expect(csv.csv.endsWith('\r\n'), isTrue);
    expect(csv.csv.contains('\r\n'), isTrue);
    final lines = csv.csv.substring(1).trimRight().split('\r\n');
    expect(lines.first, '项目,金额（元）,说明');
    expect(lines[1], '姓名,张三');
    expect(lines[2], '期间,2026-11-01 – 2026-11-30');
    // 基本工资 / 固定津贴 / 其他补贴
    expect(lines.any((l) => l.startsWith('基本工资,4350.00')), isTrue);
    expect(lines.any((l) => l.startsWith('固定补贴,500.00')), isTrue);
    // 扣款项带负号。
    expect(lines.any((l) => RegExp(r',-\d').hasMatch(l)), isTrue,
        reason: '扣款项写成负数，Excel 求和才不会被加回去');
    expect(lines[lines.length - 2], startsWith('应发合计,'));
    expect(lines[lines.length - 1], startsWith('预计到手,'));
    expect(csv.rowCount, rNet.lines.length);

    // 英文表头。
    L10n.locale = 'en';
    final en = buildSalaryCsv(
      config: _monthly,
      result: r,
      from: DateTime.utc(2026, 11, 1),
      to: DateTime.utc(2026, 11, 30),
    );
    expect(en.csv.contains('Item,Amount (CNY),Note'), isTrue);
    expect(en.csv.contains('Gross,'), isTrue);
  });

  test('时薪与日薪 CSV：逐日行、休息日不计 0 值行、数量按小时或天', () {
    final chain = ScheduleChain(fallback: _always(_work8()), fallbackId: 1);
    final from = DateTime.utc(2026, 11, 2);
    final to = DateTime.utc(2026, 11, 3);
    final hourlyCfg = const SalaryConfig(
        mode: SalaryPayMode.hourly, hourlyRateCents: 3000);
    final hourly = salaryFor(
      config: hourlyCfg,
      from: from,
      to: to,
      chain: chain,
      isStatutory: (_) => false,
      isMakeup: (_) => false,
    );
    final hCsv = buildSalaryCsv(
        config: hourlyCfg, result: hourly, from: from, to: to);
    expect(hCsv.csv.contains('日期,类型,数量,单价,金额（元）,说明'), isTrue);
    final hLines = hCsv.csv.substring(1).trimRight().split('\r\n');
    expect(hLines[1], '2026-11-02,工作日,8h,30.00,240.00,小时');
    expect(hLines[2], '2026-11-03,工作日,8h,30.00,240.00,小时');
    expect(hLines[hLines.length - 1], startsWith('预计到手,'));
    expect(hCsv.rowCount, 2);

    final dailyCfg = const SalaryConfig(
        mode: SalaryPayMode.daily, dailyRateCents: 20000);
    final daily = salaryFor(
      config: dailyCfg,
      from: from,
      to: to,
      chain: chain,
      isStatutory: (_) => false,
      isMakeup: (_) => false,
    );
    final dCsv = buildSalaryCsv(
        config: dailyCfg, result: daily, from: from, to: to);
    final dLines = dCsv.csv.substring(1).trimRight().split('\r\n');
    expect(dLines[1], '2026-11-02,工作日,1天,200.00,200.00,天');
    expect(dCsv.rowCount, 2);
  });

  test('计件 CSV：逐条记录 + 引号逗号转义', () {
    final cfg = const SalaryConfig(mode: SalaryPayMode.piece);
    final day = DateTime.utc(2026, 11, 5).millisecondsSinceEpoch ~/
        Duration.millisecondsPerDay;
    final entries = [
      PieceEntry(
          day: day,
          processId: 1,
          processName: '车缝, 上袖',
          unitPriceCents: 250,
          count: 40,
          note: '含"返工" 2 件'),
      PieceEntry(
          day: day, processId: 2, processName: '包装', unitPriceCents: 100, count: 10),
    ];
    final r = salaryFor(
      config: cfg,
      from: DateTime.utc(2026, 11, 1),
      to: DateTime.utc(2026, 11, 30),
      pieceEntries: entries,
    );
    final csv = buildSalaryCsv(
        config: cfg,
        result: r,
        from: DateTime.utc(2026, 11, 1),
        to: DateTime.utc(2026, 11, 30));
    expect(csv.rowCount, 2);
    expect(csv.csv.contains('"车缝, 上袖",40 件,2.50,100.00,"含""返工"" 2 件"'),
        isTrue);
    expect(csv.csv.contains('包装,10 件,1.00,10.00,'), isTrue);
    expect(csv.csv.contains('应发合计,110.00'), isTrue);
    expect(csv.csv.contains('预计到手,110.00'), isTrue);
  });
}
