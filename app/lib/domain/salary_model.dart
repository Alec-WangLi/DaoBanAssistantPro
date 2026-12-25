// app/lib/domain/salary_model.dart
//
// 工资计算的值类型：日期性质、明细行、逐日事实与结果。纯 Dart、不依赖 Flutter。
//
// 拆出来是因为 `salary_calc.dart`（编排）与 `salary_tax.dart`（社保 / 个税 / 收尾）
// 要共用同一组类型；三份文件各自守在 800 行以内（E14）。

import 'dart:convert' show jsonDecode, jsonEncode;

import 'piece_work.dart';
import 'salary_config.dart';

/// 四舍五入的整数除法（半进位）。分母为 0 返回 0。
int salaryRoundDiv(int a, int b) {
  if (b == 0) return 0;
  final sign = (a < 0) != (b < 0) ? -1 : 1;
  final aa = a.abs(), bb = b.abs();
  return sign * ((aa * 2 + bb) ~/ (bb * 2));
}

/// 某一天的「日期性质」（决定加班倍率）。
enum SalaryDayKind { workday, restday, statutoryHoliday }

/// 结果明细的一行：标签 + 金额（分）+ 说明（公式 / 备注，可空）。
class SalaryLine {
  const SalaryLine({
    required this.label,
    required this.amountCents,
    this.detail,
    this.isDeduction = false,
    this.itemId,
  });

  final String label;
  final int amountCents;
  final String? detail;

  /// 是否减项（界面用它决定符号与颜色）。
  final bool isDeduction;

  /// 归属的工资条勾项 id（`kSalaryItemIds` 里的一项）；null = 不受勾项控制
  /// （基本工资 / 时薪日薪主行 / 计件工序 / 年终奖收入 / 其他加项扣项 / 工时行）。
  /// 只给工资页按 `shownItems` 过滤显示用，金额与合计不读它。
  final String? itemId;

  @override
  bool operator ==(Object other) =>
      other is SalaryLine &&
      other.label == label &&
      other.amountCents == amountCents &&
      other.detail == detail &&
      other.isDeduction == isDeduction &&
      other.itemId == itemId;

  @override
  int get hashCode => Object.hash(label, amountCents, detail, isDeduction, itemId);

  @override
  String toString() => 'SalaryLine($label, $amountCents)';
}

/// 按勾项过滤工资页要显示的明细行：只影响显示，不改金额、应发 / 到手合计。
/// `shownItems` 为空（旧配置 / 未设勾项）= 全部显示；`itemId == null` 的行始终显示。
List<SalaryLine> visibleSalaryLines(
    List<SalaryLine> lines, List<String> shownItems) {
  if (shownItems.isEmpty) return lines;
  return <SalaryLine>[
    for (final l in lines)
      if (l.itemId == null || shownItems.contains(l.itemId)) l,
  ];
}

/// 该勾项在当前配置下是否显示（`shownItems` 空 = 旧配置全部显示）。
bool salaryItemShown(List<String> shownItems, String id) =>
    shownItems.isEmpty || shownItems.contains(id);

/// 按天覆盖：用户手动指定某天的日期性质（键 = `dayNumber`）。
typedef SalaryDayOverrides = Map<int, SalaryDayKind>;

/// 解析 prefs 里的逐日覆盖 JSON（`{"<dayNumber>": "<kind.name>"}`）。
/// 脏数据逐条丢弃，绝不因为一条读不懂的记录让工资页打不开。
SalaryDayOverrides salaryDayOverridesFromJson(String? raw) {
  if (raw == null || raw.isEmpty) return const <int, SalaryDayKind>{};
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! Map) return const <int, SalaryDayKind>{};
    final out = <int, SalaryDayKind>{};
    for (final e in decoded.entries) {
      final day = int.tryParse('${e.key}');
      if (day == null) continue;
      final name = e.value;
      if (name is! String) continue;
      for (final k in SalaryDayKind.values) {
        if (k.name == name) {
          out[day] = k;
          break;
        }
      }
    }
    return out;
  } catch (_) {
    return const <int, SalaryDayKind>{};
  }
}

/// 逐日覆盖 → JSON（键按天数升序，落盘稳定、方便对比）。
String salaryDayOverridesToJson(SalaryDayOverrides overrides) {
  final keys = overrides.keys.toList()..sort();
  return jsonEncode(<String, String>{
    for (final k in keys) '$k': overrides[k]!.name,
  });
}

/// 逐日扫描出来的一天事实（月薪 / 时薪 / 日薪三种排班驱动模式共用）。
///
/// 跨午夜的夜班整段归上班开始那天（与统计页同口径）；`workedMinutes` 已扣
/// 每班休息时长与当轨请假；没有排班时 `extraOvertimeMinutes` 就是手动补记的
/// 时长（时薪 / 日薪的记录驱动用法）。
class SalaryDayFact {
  const SalaryDayFact({
    required this.day,
    required this.date,
    required this.kind,
    this.workedMinutes = 0,
    this.extraOvertimeMinutes = 0,
    this.leaveMinutes = 0,
    this.leavePercent = 0,
    this.leaveKind,
    this.compLeaveMinutes = 0,
    this.nightMinutes = 0,
    this.nightShift = false,
    this.hasWorkingShift = false,
    this.missingTime = false,
    this.unscheduled = false,
    this.blank = false,
    this.payCents = 0,
  });

  final int day;
  final DateTime date;
  final SalaryDayKind kind;

  /// 排班得到的工时（已扣休息与请假）。
  final int workedMinutes;

  /// 当天另外记录的加班分钟（「调整班次 → 加班」）。
  final int extraOvertimeMinutes;

  final int leaveMinutes;

  /// 当天请假按类型对应的扣款比例（百分数）。
  final int leavePercent;

  /// 当天请假的类型键（年假 `annual` / 事假等；没填为 null）。明细行据此
  /// 把年假显示成天数。
  final String? leaveKind;

  /// 其中「调休」类型的请假分钟 —— 用来抵扣加班时长（法定节假日不可抵扣）。
  final int compLeaveMinutes;

  final int nightMinutes;
  final bool nightShift;
  final bool hasWorkingShift;
  final bool missingTime;
  final bool unscheduled;
  final bool blank;

  /// 这一天的计薪金额（时薪 / 日薪的「计薪记录」逐条显示用；月薪制为 0）。
  final int payCents;

  /// 拷贝并改 [payCents]（时薪 / 日薪在算完当天工资后填进去）。
  SalaryDayFact withPay(int cents) => SalaryDayFact(
        day: day,
        date: date,
        kind: kind,
        workedMinutes: workedMinutes,
        extraOvertimeMinutes: extraOvertimeMinutes,
        leaveMinutes: leaveMinutes,
        leavePercent: leavePercent,
        leaveKind: leaveKind,
        compLeaveMinutes: compLeaveMinutes,
        nightMinutes: nightMinutes,
        nightShift: nightShift,
        hasWorkingShift: hasWorkingShift,
        missingTime: missingTime,
        unscheduled: unscheduled,
        blank: blank,
        payCents: cents,
      );

  /// 当天总计的工时分钟（有排班时另记的加班叠加上去）。
  int get totalWorkedMinutes => workedMinutes + extraOvertimeMinutes;

  /// 当天是否有出勤。
  bool get attended => totalWorkedMinutes > 0;
}

/// 某个期间的工资计算结果。
class SalaryResult {
  const SalaryResult({
    required this.fromDay,
    required this.toDay,
    this.mode = SalaryPayMode.monthly,
    this.baseCents = 0,
    this.fixedCents = 0,
    this.bonusCents = 0,
    this.allowanceCents = 0,
    this.overtimeCents = 0,
    this.otherAddCents = 0,
    this.leaveDeductCents = 0,
    this.socialCents = 0,
    this.housingFundCents = 0,
    this.annuityCents = 0,
    this.taxCents = 0,
    this.adjustCents = 0,
    this.otherDeductCents = 0,
    this.grossBeforeTaxCents = 0,
    this.comprehensiveIncomeCents = 0,
    this.yearEndTaxCents = 0,
    this.netCents = 0,
    this.lines = const <SalaryLine>[],
    this.hoursLines = const <SalaryLine>[],
    this.days = const <SalaryDayFact>[],
    this.workDays = 0,
    this.workMinutes = 0,
    this.normalWorkedMinutes = 0,
    this.overtimeWorkdayMinutes = 0,
    this.overtimeRestMinutes = 0,
    this.overtimeHolidayMinutes = 0,
    this.nightShifts = 0,
    this.nightMinutes = 0,
    this.statutoryDaysWorked = 0,
    this.leaveMinutes = 0,
    this.missingTimeDays = 0,
    this.unscheduledDays = 0,
    this.blankDays = 0,
    this.compOffsetWorkdayMinutes = 0,
    this.compOffsetRestMinutes = 0,
    this.uncoveredCompMinutes = 0,
    this.pieceEntries = const <PieceEntry>[],
    this.warnings = const <String>[],
  });

  final int fromDay;
  final int toDay;
  final SalaryPayMode mode;

  /// 基本工资（月薪制）/ 日薪合计（日薪制）/ 0（时薪、计件）。
  final int baseCents;
  final int fixedCents;

  /// 月度奖金（配置里的每月固定奖金）。
  final int bonusCents;

  /// 津贴合计（夜班 + 其他月度补贴）。
  final int allowanceCents;

  /// 加班费合计（月薪）/ 工时费合计（时薪）/ 计件合计 + 日薪加班（日薪）。
  final int overtimeCents;
  final int otherAddCents;
  final int leaveDeductCents;
  final int socialCents;
  final int housingFundCents;

  /// 企业年金（个人部分）：从应发里扣，也进个税「其他扣除」。
  final int annuityCents;
  final int taxCents;
  final int otherDeductCents;

  /// 本期补发（正）/ 补扣（负），来自 `SalaryConfig.monthAdjustments`。
  final int adjustCents;

  /// 税前应发合计（个税累计预扣的「累计收入」用这个）。
  final int grossBeforeTaxCents;

  /// 综合所得口径的收入（分）：`grossBeforeTaxCents` 减去「单独计税的年终奖」。
  /// `combined`（默认）时与应发相等；跨月累计预扣用这个数（不重复计税年终奖）。
  final int comprehensiveIncomeCents;

  /// 单独计税的年终奖税额（分）：`taxCents` 的一部分，跨月累计已预扣时剔除
  /// （它不参与综合所得累计预扣，否则会把后续月份工资个税抵掉）。
  final int yearEndTaxCents;

  /// 税后到手。
  final int netCents;

  final List<SalaryLine> lines;
  final List<SalaryLine> hoursLines;

  /// 逐日事实（计件制为空）。
  final List<SalaryDayFact> days;

  final int workDays;
  final int workMinutes;

  /// 正常工时（月薪：日标准内的工时；时薪：100% 那一档的分钟）。
  final int normalWorkedMinutes;
  final int overtimeWorkdayMinutes;
  final int overtimeRestMinutes;
  final int overtimeHolidayMinutes;
  final int nightShifts;
  final int nightMinutes;
  final int statutoryDaysWorked;
  final int leaveMinutes;
  final int missingTimeDays;
  final int unscheduledDays;
  final int blankDays;

  /// 调休抵扣掉的加班分钟（工作日 / 休息日两档；法定节假日不抵）。
  final int compOffsetWorkdayMinutes;
  final int compOffsetRestMinutes;

  /// 调休超出加班余额、没有抵掉的部分。
  final int uncoveredCompMinutes;

  /// 计件制的记录（按天、工序排序）。
  final List<PieceEntry> pieceEntries;

  /// 需要用户留意的提示（缺时长、缺时薪等），界面原样显示。
  final List<String> warnings;

  /// 是否有社保 / 公积金 / 个税 / 其他扣项（决定要不要显示「预计到手」）。
  bool get hasDeductions =>
      socialCents > 0 ||
      housingFundCents > 0 ||
      annuityCents > 0 ||
      taxCents > 0 ||
      otherDeductCents > 0;

  int get totalMinutes =>
      workMinutes +
      overtimeWorkdayMinutes +
      overtimeRestMinutes +
      overtimeHolidayMinutes;

  bool get isEmpty =>
      workDays == 0 &&
      grossBeforeTaxCents == 0 &&
      pieceEntries.isEmpty &&
      workMinutes == 0;
}

/// `finishSalary` 的输入草稿：各模式把自己的数字填进来，收尾统一算社保个税。
class SalaryDraft {
  SalaryDraft({
    required this.fromDay,
    required this.toDay,
    List<SalaryLine>? lines,
    List<SalaryLine>? hoursLines,
    List<SalaryDayFact>? days,
    List<PieceEntry>? pieceEntries,
    List<String>? warnings,
  })  : lines = lines ?? <SalaryLine>[],
        hoursLines = hoursLines ?? <SalaryLine>[],
        days = days ?? <SalaryDayFact>[],
        pieceEntries = pieceEntries ?? <PieceEntry>[],
        warnings = warnings ?? <String>[];

  final int fromDay;
  final int toDay;
  final List<SalaryLine> lines;
  final List<SalaryLine> hoursLines;
  final List<SalaryDayFact> days;
  final List<PieceEntry> pieceEntries;
  final List<String> warnings;

  int baseCents = 0;
  int fixedCents = 0;
  int bonusCents = 0;
  int allowanceCents = 0;
  int variableCents = 0;
  int leaveDeductCents = 0;
  int workDays = 0;
  int workMinutes = 0;
  int normalWorkedMinutes = 0;
  int otWorkday = 0;
  int otRest = 0;
  int otHoliday = 0;
  int nightShifts = 0;
  int nightMinutes = 0;
  int statutoryDaysWorked = 0;
  int leaveMinutes = 0;
  int missingTimeDays = 0;
  int unscheduledDays = 0;
  int blankDays = 0;
  int compOffsetWorkdayMinutes = 0;
  int compOffsetRestMinutes = 0;
  int uncoveredCompMinutes = 0;
}

/// 给设置页 / 校验用：把用户输入的「元」解析成「分」。非法返回 null。
int? parseYuanToCents(String text) {
  final t = text.trim().replaceAll(',', '').replaceAll('¥', '');
  if (t.isEmpty) return 0;
  final v = double.tryParse(t);
  if (v == null || v.isNaN || v.isInfinite) return null;
  if (v < 0 || v > 99999999) return null;
  return (v * 100 + 0.5).floor();
}

/// 分 → 显示文本（带千分位，最多两位小数）。界面与导出共用。
String formatYuan(int cents, {bool withSymbol = true}) {
  final neg = cents < 0;
  final a = cents.abs();
  final whole = a ~/ 100;
  final frac = a % 100;
  final s = whole
      .toString()
      .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',');
  final out = frac == 0 ? s : '$s.${frac.toString().padLeft(2, '0')}';
  return '${neg ? '-' : ''}${withSymbol ? '¥' : ''}$out';
}

/// 分 → 不带符号、不带千分位的两位小数（CSV 单元格用，方便直接求和）。
String formatYuanPlain(int cents) => (cents / 100).toStringAsFixed(2);
