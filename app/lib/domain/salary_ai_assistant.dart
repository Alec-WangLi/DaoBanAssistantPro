// app/lib/domain/salary_ai_assistant.dart
//
// 「AI 填写助手」的纯逻辑（v0.15.7 起，v0.15.8 增强）：拼提示词、把 AI 的
// 回答解析回 SalaryConfig，并支持按字段勾选应用、区分说明 / 无效行。
//
// 设计约束：
//   · 纯 Dart、不联网、不读 prefs —— App 只负责把提示词放到剪贴板、把用户粘回来
//     的文字解析成配置；真正的「把工资条发给 AI」由用户自己完成。
//   · **只认提示词里约定的字段键**（见 `../core/l10n.dart` 的 `_salaryAiPromptZh`）。
//     认不出的英文键、非法的值进 `ignored`；AI 的说明 / 假设句子进 `notes`，
//     不再混进 `ignored`；绝不悄悄吞掉字段、也不猜。
//   · 解析结果只是「建议」：预览页逐项勾选后，用户点「应用」才写进表单，
//     保存仍由用户按「保存」完成。
//   · 与现值相同的字段也记进 `unchanged`，让用户能看到 AI 给出（但被忽略）的
//     默认值（如 comprehensive=false）。
import 'dart:convert';

import '../core/l10n.dart';
import 'salary_config.dart';
import 'salary_items.dart';
import 'salary_model.dart' show formatYuan, parseYuanToCents;

part 'salary_ai_parsing.dart';

/// 预览里的一行：哪个字段、从什么变成什么（都是已经格式化好的展示文本）。
class SalaryAiChange {
  const SalaryAiChange({
    required this.key,
    required this.label,
    required this.oldValue,
    required this.newValue,
    this.needsConfirm = false,
  });

  /// 字段键（解析器归一化后的键，用于勾选集合；`monthadjust` 为整组）。
  final String key;
  final String label;
  final String oldValue;
  final String newValue;

  /// 把已有的非零值 / 开着改成 0 / 关——预览里要请用户确认。
  final bool needsConfirm;
}

/// AI 回答的解析结果。
class SalaryAiImportResult {
  SalaryAiImportResult({
    required this.config,
    required this.changes,
    required this.unchanged,
    required this.ignored,
    required this.notes,
    required Map<String, SalaryConfig Function(SalaryConfig)> appliers,
  }) : _appliers = Map.unmodifiable(appliers);

  /// 以当前配置为底、勾选全部 [changes] 之后的新配置（旧调用方用）。
  final SalaryConfig config;

  /// 与当前配置不同的字段（顺序 = AI 回答里出现的顺序）。
  final List<SalaryAiChange> changes;

  /// AI 给出了、但与当前设置相同的字段（只展示，不应用）。
  final List<SalaryAiChange> unchanged;

  /// 没认出的英文键或非法的值（给用户看的原文片段）。
  final List<String> ignored;

  /// AI 的说明 / 假设段落（不再混进 [ignored]）。
  final List<String> notes;

  final Map<String, SalaryConfig Function(SalaryConfig)> _appliers;

  bool get hasChanges => changes.isNotEmpty;

  /// 解析出了任何可展示的东西（变更 / 未变字段 / 无效行）。
  bool get hasFields =>
      changes.isNotEmpty || unchanged.isNotEmpty || ignored.isNotEmpty;

  /// 只把 [selectedKeys] 里勾选的变更应用到 [base]；没勾选的保持 [base] 原值。
  SalaryConfig applySelected(SalaryConfig base, Set<String> selectedKeys) {
    var c = base;
    for (final ch in changes) {
      if (!selectedKeys.contains(ch.key)) continue;
      final f = _appliers[ch.key];
      if (f != null) c = f(c);
    }
    return c;
  }
}

/// 生成发给 AI 的提示词（跟随当前语言；不含任何用户数字）。
String buildSalaryAiPrompt() => L10n.salaryAiPrompt;

class _Touched {
  _Touched({
    required this.key,
    required this.label,
    required this.oldValue,
    required this.apply,
  });

  final String key;
  final String label;
  final String oldValue;
  String newValue = '';
  bool needsConfirm = false;
  SalaryConfig Function(SalaryConfig) apply;
}

/// 解析 AI 的回复。
///
/// 两种形态都认：
///   1. `key=value` / `key: value` 一行一项（提示词要求的格式；容忍 markdown
///      列表符号、反引号、代码块围栏、全角冒号）；中文说明 / 假设句子进 [notes]；
///   2. 整段 JSON 对象（AI 偶尔会把同样的键写成 JSON）。
///
/// 任何非法值只进 [SalaryAiImportResult.ignored]，不会抛异常。
SalaryAiImportResult parseSalaryAiReply(
  String text, {
  required SalaryConfig base,
}) {
  final extracted = _extractEntries(text);
  final touched = <String, _Touched>{};
  final ignored = <String>[...extracted.invalid];
  final monthAdjust = Map<int, int>.of(base.monthAdjustments);
  var monthAdjustSeen = false;
  // 按月奖金覆盖（0 是有效覆盖值）与年终奖（0 = 删除该月）各自作为整组变更。
  final monthlyBonus = Map<int, int>.of(base.monthlyBonusOverrides);
  var monthlyBonusSeen = false;
  final yearEnd = Map<int, int>.of(base.yearEndBonuses);
  var yearEndSeen = false;
  // v0.15.17 列表键：AI 给出的列表整组替换 base（多行时合并去重 / 追加）。
  final shown = <String>[];
  var shownSeen = false;
  final customAdd = <SalaryCustomItem>[];
  var customAddSeen = false;
  final customDeduct = <SalaryCustomItem>[];
  var customDeductSeen = false;

  void track(
    String key,
    String label,
    String oldText,
    String newText,
    SalaryConfig Function(SalaryConfig) apply, {
    bool zeroing = false,
  }) {
    final t = touched.putIfAbsent(
      key,
      () => _Touched(
        key: key,
        label: label,
        oldValue: oldText,
        apply: apply,
      ),
    );
    t.newValue = newText;
    t.needsConfirm = zeroing;
    t.apply = apply;
  }

  String pctText(int pct) => _pctText(pct);
  final boolText = _boolText;

  for (final e in extracted.entries) {
    final key = e.key;
    final raw = e.value;
    final display = raw is String ? raw : '$raw';
    // bool helper 的「非法」提示在调用前用 parse 判过一次；这里保持显式。
    switch (key) {
      case 'mode':
        final m = _parseMode(raw);
        if (m == null) {
          ignored.add('$key=$display');
        } else {
          track(key, L10n.salaryModeTitle, _modeName(base.mode),
              _modeName(m), (c) => c.copyWith(mode: m));
        }
      case 'basic':
      case 'fixed':
      case 'otherallowance':
      case 'bonus':
      case 'otheradd':
      case 'otherdeduct':
      case 'night':
      case 'hourly':
      case 'daily':
      case 'overtimebasecustom':
      case 'socialbase':
      case 'socialmin':
      case 'socialmax':
      case 'taxspecial':
      case 'taxother':
      case 'annuity':
      case 'taxpriorwithheld':
      case 'housingbase':
      case 'housingmin':
      case 'housingmax':
        final cents = _parseYuan(raw);
        if (cents == null || cents < 0) {
          ignored.add('$key=$display');
          continue;
        }
        final meta = _moneyMeta(key);
        track(key, meta.$1, _moneyOf(base, key), formatYuan(cents),
            (c) => _copyMoney(c, key, cents),
            zeroing: _moneyCentsOf(base, key) != 0 && cents == 0);
      case 'monthadjust':
        final parsed = _parseMonthAdjust(raw);
        if (parsed == null) {
          ignored.add('$key=$display');
        } else {
          monthAdjustSeen = true;
          final k = parsed.$1, v = parsed.$2;
          if (v == 0) {
            monthAdjust.remove(k);
          } else {
            monthAdjust[k] = v;
          }
        }
      case 'monthlybonus':
        final parsed = _parseMonthAdjust(raw, allowNegative: false);
        if (parsed == null) {
          ignored.add('$key=$display');
        } else {
          monthlyBonusSeen = true;
          // 0 也是有效覆盖（该月没有奖金 / 绩效），照常写入。
          monthlyBonus[parsed.$1] = parsed.$2;
        }
      case 'yearendbonus':
        final parsed = _parseMonthAdjust(raw, allowNegative: false);
        if (parsed == null) {
          ignored.add('$key=$display');
        } else {
          yearEndSeen = true;
          // 年终奖 0 表示清掉该月（规范表里 0 不入表）。
          if (parsed.$2 == 0) {
            yearEnd.remove(parsed.$1);
          } else {
            yearEnd[parsed.$1] = parsed.$2;
          }
        }
      case 'nightmode':
        final v = _parseNightMode(raw);
        if (v == null) {
          ignored.add('$key=$display');
        } else {
          track(key, L10n.salaryNightModeLabel, _nightModeName(base.nightMode),
              _nightModeName(v), (c) => c.copyWith(nightMode: v));
        }
      case 'overtimebasemode':
        final v = _parseOtBase(raw);
        if (v == null) {
          ignored.add('$key=$display');
        } else {
          track(
              key,
              L10n.salaryOvertimeBaseLabel,
              _otBaseName(base.overtimeBaseMode),
              _otBaseName(v),
              (c) => c.copyWith(overtimeBaseMode: v));
        }
      case 'rateworkday':
      case 'raterest':
      case 'rateholiday':
        final v = _parseNum(raw);
        // 2026-12-30：倍率下限 1 → 0（与配置读取 / 表单一致）。
        if (v == null || v < 0 || v > 1000) {
          ignored.add('$key=$display');
          continue;
        }
        final pct = v.round();
        if (key == 'rateworkday') {
          track(key, L10n.salaryRateWeekday,
              pctText(base.overtimeWorkdayPercent), pctText(pct),
              (c) => c.copyWith(overtimeWorkdayPercent: pct));
        } else if (key == 'raterest') {
          track(key, L10n.salaryRateRest, pctText(base.overtimeRestPercent),
              pctText(pct), (c) => c.copyWith(overtimeRestPercent: pct));
        } else {
          track(
              key,
              L10n.salaryRateHoliday,
              pctText(base.overtimeHolidayPercent),
              pctText(pct),
              (c) => c.copyWith(overtimeHolidayPercent: pct));
        }
      case 'holidaytotalmode':
        final v = _parseBool(raw);
        if (v == null) {
          ignored.add('$key=$display');
        } else {
          track(
              key,
              L10n.salaryHolidayModeLabel,
              boolText(base.holidayTotalMode),
              boolText(v),
              (c) => c.copyWith(holidayTotalMode: v),
              zeroing: base.holidayTotalMode && !v);
        }
      case 'dailystandardhours':
        final v = _parseNum(raw);
        final mins = v == null ? null : (v * 60).round();
        if (mins == null || mins < 60 || mins > 1440) {
          ignored.add('$key=$display');
        } else {
          track(key, L10n.salaryDailyStandardLabel,
              _hoursText(base.dailyStandardMinutes), _hoursText(mins),
              (c) => c.copyWith(dailyStandardMinutes: mins));
        }
      case 'monthpaiddays':
        final v = _parseNum(raw);
        final centi = v == null ? null : (v * 100).round();
        if (centi == null || centi < 100 || centi > 3100) {
          ignored.add('$key=$display');
        } else {
          track(key, L10n.salaryMonthPaidDaysLabel,
              _daysText(base.monthPaidDaysCenti), _daysText(centi),
              (c) => c.copyWith(monthPaidDaysCenti: centi));
        }
      case 'monthstandardhours':
        final v = _parseNum(raw);
        final mins = v == null ? null : (v * 60).round();
        if (mins == null || mins < 60 || mins > 744 * 60) {
          ignored.add('$key=$display');
        } else {
          track(key, L10n.salaryMonthlyStandardLabel,
              _hoursText(base.monthlyStandardMinutes), _hoursText(mins),
              (c) => c.copyWith(monthlyStandardMinutes: mins));
        }
      case 'monthstandardmode':
        final v = _parseStdMode(raw);
        if (v == null) {
          ignored.add('$key=$display');
        } else {
          track(
              key,
              L10n.salaryMonthlyStandardModeLabel,
              _stdModeName(base.monthlyStandardMode),
              _stdModeName(v),
              (c) => c.copyWith(monthlyStandardMode: v));
        }
      case 'comprehensive':
        final v = _parseBool(raw);
        if (v == null) {
          ignored.add('$key=$display');
        } else {
          track(
              key,
              L10n.salaryComprehensive,
              boolText(base.comprehensive),
              boolText(v),
              (c) => c.copyWith(comprehensive: v),
              zeroing: base.comprehensive && !v);
        }
      case 'overtimenextmonth':
        final v = _parseBool(raw);
        if (v == null) {
          ignored.add('$key=$display');
        } else {
          track(
              key,
              L10n.salaryOvertimeNextMonth,
              boolText(base.overtimeNextMonth),
              boolText(v),
              (c) => c.copyWith(overtimeNextMonth: v),
              zeroing: base.overtimeNextMonth && !v);
        }
      case 'breakminutes':
        final v = _parseNum(raw);
        final mins = v?.round();
        if (mins == null || mins < 0 || mins > 720) {
          ignored.add('$key=$display');
        } else {
          track(key, L10n.salaryBreakMinutesLabel,
              '${base.breakMinutesPerShift}', '$mins',
              (c) => c.copyWith(breakMinutesPerShift: mins),
              zeroing: base.breakMinutesPerShift != 0 && mins == 0);
        }
      case 'leaveannual':
      case 'leavepersonal':
      case 'leavesick':
      case 'leaveother':
        final v = _parseNum(raw);
        if (v == null || v < 0 || v > 100) {
          ignored.add('$key=$display');
          continue;
        }
        final pct = v.round();
        if (key == 'leaveannual') {
          track(key, L10n.salaryLeaveAnnual, pctText(base.leaveAnnualPercent),
              pctText(pct), (c) => c.copyWith(leaveAnnualPercent: pct),
              zeroing: base.leaveAnnualPercent != 0 && pct == 0);
        } else if (key == 'leavepersonal') {
          track(
              key,
              L10n.salaryLeavePersonal,
              pctText(base.leavePersonalPercent),
              pctText(pct),
              (c) => c.copyWith(leavePersonalPercent: pct),
              zeroing: base.leavePersonalPercent != 0 && pct == 0);
        } else if (key == 'leavesick') {
          track(key, L10n.salaryLeaveSick, pctText(base.leaveSickPercent),
              pctText(pct), (c) => c.copyWith(leaveSickPercent: pct),
              zeroing: base.leaveSickPercent != 0 && pct == 0);
        } else {
          track(key, L10n.salaryLeaveOther, pctText(base.leaveOtherPercent),
              pctText(pct), (c) => c.copyWith(leaveOtherPercent: pct),
              zeroing: base.leaveOtherPercent != 0 && pct == 0);
        }
      case 'socialenabled':
        final v = _parseBool(raw);
        if (v == null) {
          ignored.add('$key=$display');
        } else {
          track(
              key,
              L10n.salarySocialEnabled,
              boolText(base.socialEnabled),
              boolText(v),
              (c) => c.copyWith(socialEnabled: v),
              zeroing: base.socialEnabled && !v);
        }
      case 'socialbasemode':
        final v = _parseSocialBase(raw);
        if (v == null) {
          ignored.add('$key=$display');
        } else {
          track(
              key,
              L10n.salarySocialBaseLabel,
              _socialBaseName(base.socialBaseMode),
              _socialBaseName(v),
              (c) => c.copyWith(socialBaseMode: v));
        }
      case 'pension':
      case 'medical':
      case 'unemployment':
      case 'housingfund':
        final v = _parseNum(raw);
        final bp = v == null ? null : (v * 100).round();
        if (bp == null || bp < 0 || bp > 10000) {
          ignored.add('$key=$display');
          continue;
        }
        final pct = _pctText(bp);
        if (key == 'pension') {
          track(key, L10n.salaryPensionLabel, _pctText(base.pensionBp), pct,
              (c) => c.copyWith(pensionBp: bp),
              zeroing: base.pensionBp != 0 && bp == 0);
        } else if (key == 'medical') {
          track(key, L10n.salaryMedicalLabel, _pctText(base.medicalBp), pct,
              (c) => c.copyWith(medicalBp: bp),
              zeroing: base.medicalBp != 0 && bp == 0);
        } else if (key == 'unemployment') {
          track(key, L10n.salaryUnemploymentLabel,
              _pctText(base.unemploymentBp), pct,
              (c) => c.copyWith(unemploymentBp: bp),
              zeroing: base.unemploymentBp != 0 && bp == 0);
        } else {
          track(key, L10n.salaryHousingFundLabel,
              _pctText(base.housingFundBp), pct,
              (c) => c.copyWith(housingFundBp: bp),
              zeroing: base.housingFundBp != 0 && bp == 0);
        }
      case 'taxenabled':
        final v = _parseBool(raw);
        if (v == null) {
          ignored.add('$key=$display');
        } else {
          track(
              key,
              L10n.salaryTaxEnabled,
              boolText(base.taxEnabled),
              boolText(v),
              (c) => c.copyWith(taxEnabled: v),
              zeroing: base.taxEnabled && !v);
        }
      case 'templateid':
        final v = _parseTemplateId(raw);
        if (v == null) {
          ignored.add('$key=$display');
        } else {
          // 口径（2026-12-25 用户确认）：只设模板标记，不按模板默认值覆盖
          // 用户已填的金额 / 其他字段。
          track(
              key,
              L10n.salaryTemplateLabel,
              base.templateId.isEmpty
                  ? L10n.salaryAiTemplateNone
                  : L10n.salaryTemplateName(base.templateId),
              L10n.salaryTemplateName(v),
              (c) => c.copyWith(templateId: v));
        }
      case 'employmenttype':
        final v = _parseEmploymentType(raw);
        if (v == null) {
          ignored.add('$key=$display');
        } else {
          track(
              key,
              L10n.salaryEmploymentLabel,
              L10n.salaryEmploymentName(base.employmentType.name),
              L10n.salaryEmploymentName(v.name),
              (c) => c.copyWith(employmentType: v));
        }
      case 'yearendtaxmode':
        final v = _parseYearEndTaxMode(raw);
        if (v == null) {
          ignored.add('$key=$display');
        } else {
          track(
              key,
              L10n.salaryYearEndTaxLabel,
              _yearEndTaxName(base.yearEndTaxMode),
              _yearEndTaxName(v),
              (c) => c.copyWith(yearEndTaxMode: v));
        }
      case 'taxmode':
        final v = _parseTaxMode(raw);
        if (v == null) {
          ignored.add('$key=$display');
        } else {
          track(
              key,
              L10n.salaryTaxModeLabel,
              _taxModeName(base.taxMode),
              _taxModeName(v),
              (c) => c.copyWith(taxMode: v));
        }
      case 'shownitems':
        final v = _parseShownItems(raw);
        if (v == null) {
          ignored.add('$key=$display');
        } else {
          shownSeen = true;
          shown.addAll(v);
        }
      case 'customadditems':
      case 'customdeductitems':
        final v = _parseCustomItems(raw);
        if (v == null) {
          ignored.add('$key=$display');
        } else if (key == 'customadditems') {
          customAddSeen = true;
          customAdd.addAll(v);
        } else {
          customDeductSeen = true;
          customDeduct.addAll(v);
        }
      default:
        ignored.add('$key=$display');
    }
  }

  if (monthAdjustSeen) {
    final oldText = _adjustText(base.monthAdjustments);
    final newText = _adjustText(monthAdjust);
    final finalMap = Map<int, int>.unmodifiable(monthAdjust);
    track(
      'monthadjust',
      L10n.salaryMonthAdjustTitle,
      oldText,
      newText,
      (c) => c.copyWith(monthAdjustments: finalMap),
      zeroing: base.monthAdjustments.isNotEmpty && monthAdjust.isEmpty,
    );
  }
  if (monthlyBonusSeen) {
    final finalMap = Map<int, int>.unmodifiable(monthlyBonus);
    // 把该月已有的非零生效奖金（覆盖值或默认 bonus）改成 0 时要确认。
    final zeroing = monthlyBonus.entries.any((e) =>
        e.value == 0 &&
        base.effectiveBonusCentsForMonth(e.key ~/ 100, e.key % 100) != 0);
    track(
      'monthlybonus',
      L10n.salaryMonthlyBonusTitle,
      _monthBonusText(base.monthlyBonusOverrides, showZero: true),
      _monthBonusText(finalMap, showZero: true),
      (c) => c.copyWith(monthlyBonusOverrides: finalMap),
      zeroing: zeroing,
    );
  }
  if (yearEndSeen) {
    final finalMap = Map<int, int>.unmodifiable(yearEnd);
    // 把该月已有的非零年终奖清零 / 删掉时要确认。
    final zeroing = base.yearEndBonuses.entries
        .any((e) => e.value != 0 && !yearEnd.containsKey(e.key));
    track(
      'yearendbonus',
      L10n.salaryYearEndBonusTitle,
      _monthBonusText(base.yearEndBonuses, showZero: false),
      _monthBonusText(finalMap, showZero: false),
      (c) => c.copyWith(yearEndBonuses: finalMap),
      zeroing: zeroing,
    );
  }
  if (shownSeen) {
    final finalList = shownItemsFromJson(shown);
    track(
      'shownitems',
      L10n.salaryItemsTitle,
      _shownItemsText(base.shownItems),
      _shownItemsText(finalList),
      (c) => c.copyWith(shownItems: finalList),
    );
  }
  if (customAddSeen) {
    final finalList = normalizeSalaryCustomItems(customAdd);
    track(
      'customadditems',
      L10n.salaryCustomAddTitle,
      _customItemsText(base.customAddItems),
      _customItemsText(finalList),
      (c) => c.copyWith(customAddItems: finalList),
      zeroing: base.customAddItems.isNotEmpty && finalList.isEmpty,
    );
  }
  if (customDeductSeen) {
    final finalList = normalizeSalaryCustomItems(customDeduct);
    track(
      'customdeductitems',
      L10n.salaryCustomDeductTitle,
      _customItemsText(base.customDeductItems),
      _customItemsText(finalList),
      (c) => c.copyWith(customDeductItems: finalList),
      zeroing: base.customDeductItems.isNotEmpty && finalList.isEmpty,
    );
  }

  final changes = <SalaryAiChange>[];
  final unchanged = <SalaryAiChange>[];
  final appliers = <String, SalaryConfig Function(SalaryConfig)>{};
  var cfg = base;
  for (final t in touched.values) {
    if (t.oldValue != t.newValue) {
      changes.add(SalaryAiChange(
        key: t.key,
        label: t.label,
        oldValue: t.oldValue,
        newValue: t.newValue,
        needsConfirm: t.needsConfirm,
      ));
      appliers[t.key] = t.apply;
      cfg = t.apply(cfg);
    } else {
      unchanged.add(SalaryAiChange(
        key: t.key,
        label: t.label,
        oldValue: t.oldValue,
        newValue: t.newValue,
      ));
    }
  }
  return SalaryAiImportResult(
    config: cfg,
    changes: changes,
    unchanged: unchanged,
    ignored: ignored,
    notes: extracted.notes,
    appliers: appliers,
  );
}
