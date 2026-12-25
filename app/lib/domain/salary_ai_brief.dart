// app/lib/domain/salary_ai_brief.dart
//
// 「我的工资资料」模板的数据类与文本生成器（v0.15.9）：用户在填写页录入的
// 内容只保存在内存里（不落盘、不写 prefs），生成一段固定格式的文本，与提示词
// 一起复制给外部 AI（豆包等）作为补充资料。
//
// 生成规则：留空项整行省略；一个分组不留任何内容就不出分组标题；文案全部走
// `L10n` 中英双语。纯 Dart，不依赖 Flutter。

import '../core/l10n.dart';
import 'salary_config.dart'
    show MonthlyStandardMode, SalaryEmploymentType, SalaryIncomeTaxMode,
        YearEndBonusTaxMode;

/// 加班基数选项（资料模板用；与 `OvertimeBaseMode` 的区别是有「不确定」）。
enum SalaryBriefOvertimeBase {
  basic,
  basicPlusFixed,
  custom,
  unsure,
}

/// 奖金发放方式。
enum SalaryBriefBonusPattern {
  fixedMonthly,
  variableMonthly,
  oneOffThisMonth,
  unsure,
}

/// 「我的工资资料」表单的内存数据（不落盘）。
class SalaryAiBrief {
  const SalaryAiBrief({
    this.year,
    this.month,
    this.grossYuan,
    this.netYuan,
    this.incomeTaxYuan,
    this.payslipItems = '',
    this.taxAppIncomeYuan,
    this.specialDeductionMonthlyYuan,
    this.taxOtherDeductionItems = '',
    this.priorWithheldTaxYuan,
    this.shiftPattern = '',
    this.shiftHours,
    this.breakMinutesPerShift,
    this.workShifts,
    this.nightShifts,
    this.overtimeNextMonth,
    this.comprehensive,
    this.monthlyStandardMode,
    this.monthlyStandardHours,
    this.overtimeBase,
    this.overtimeBaseCustomYuan,
    this.bonusPattern,
    this.socialBaseYuan,
    this.housingFundBaseYuan,
    this.templateId,
    this.employmentType,
    this.taxMode,
    this.yearEndTaxMode,
    this.otherNotes = '',
  });

  /// 工资条月份（年 / 月；两者都给才写进分组标题）。
  final int? year;
  final int? month;

  // ① 工资条
  final double? grossYuan;
  final double? netYuan;
  final double? incomeTaxYuan;
  final String payslipItems;

  // ② 个税 App
  final double? taxAppIncomeYuan;
  final double? specialDeductionMonthlyYuan;
  final String taxOtherDeductionItems;
  final double? priorWithheldTaxYuan;

  // ③ 排班与口径
  final String shiftPattern;
  final double? shiftHours;
  final int? breakMinutesPerShift;
  final int? workShifts;
  final int? nightShifts;

  /// 加班（值班）费归属：true = 上月排班，false = 当月排班，null = 未填。
  final bool? overtimeNextMonth;

  /// 工时制度：true = 综合计算工时，false = 标准工时，null = 未填。
  final bool? comprehensive;

  /// 综合工时的月标准口径（`statutoryWorkdays` = 当月法定工作日 × 日标准工时；
  /// `fixed` = 固定小时数，配合 [monthlyStandardHours]）。
  final MonthlyStandardMode? monthlyStandardMode;
  final double? monthlyStandardHours;
  final SalaryBriefOvertimeBase? overtimeBase;
  final double? overtimeBaseCustomYuan;
  final SalaryBriefBonusPattern? bonusPattern;
  final double? socialBaseYuan;
  final double? housingFundBaseYuan;

  /// v0.15.17 模板 / 用工性质 / 个税口径 / 年终奖计税（null = 不写入资料）。
  final String? templateId;
  final SalaryEmploymentType? employmentType;
  final SalaryIncomeTaxMode? taxMode;
  final YearEndBonusTaxMode? yearEndTaxMode;
  final String otherNotes;

  bool get hasPayslipContent =>
      grossYuan != null ||
      netYuan != null ||
      incomeTaxYuan != null ||
      payslipItems.trim().isNotEmpty;

  bool get hasTaxAppContent =>
      taxAppIncomeYuan != null ||
      specialDeductionMonthlyYuan != null ||
      taxOtherDeductionItems.trim().isNotEmpty ||
      priorWithheldTaxYuan != null;

  bool get hasScheduleContent =>
      shiftPattern.trim().isNotEmpty ||
      shiftHours != null ||
      breakMinutesPerShift != null ||
      workShifts != null ||
      nightShifts != null ||
      overtimeNextMonth != null ||
      comprehensive != null ||
      monthlyStandardMode != null ||
      overtimeBase != null ||
      bonusPattern != null ||
      socialBaseYuan != null ||
      housingFundBaseYuan != null ||
      (templateId != null && templateId!.trim().isNotEmpty) ||
      employmentType != null ||
      taxMode != null ||
      yearEndTaxMode != null ||
      otherNotes.trim().isNotEmpty;

  /// 整份资料是否什么都没填。
  bool get isEmpty => !hasPayslipContent && !hasTaxAppContent && !hasScheduleContent;
}

/// 生成给 AI 的「我的工资资料」文本（中英跟随 `L10n.locale`）。
///
/// 空项省略；分组没有任何内容时连标题也不出；整份为空返回空串。
String buildSalaryAiBriefText(SalaryAiBrief b) {
  final sections = <String>[];
  final sep = L10n.salaryBriefSep;
  final hasMonth = b.year != null &&
      b.month != null &&
      b.month! >= 1 &&
      b.month! <= 12;

  // ① 工资条
  if (b.hasPayslipContent) {
    final lines = <String>[
      hasMonth
          ? L10n.salaryBriefPayslipHeader(b.year!, b.month!)
          : L10n.salaryBriefPayslipHeaderPlain,
    ];
    if (b.grossYuan != null) {
      lines.add(L10n.salaryBriefAmountLine(
          L10n.salaryBriefGrossSubtotal, _numText(b.grossYuan!)));
    }
    if (b.netYuan != null) {
      lines.add(L10n.salaryBriefAmountLine(
          L10n.salaryBriefNetPay, _numText(b.netYuan!)));
    }
    if (b.incomeTaxYuan != null) {
      lines.add(L10n.salaryBriefAmountLine(
          L10n.salaryBriefIncomeTax, _numText(b.incomeTaxYuan!)));
    }
    final items = _blockText(b.payslipItems);
    if (items.isNotEmpty) {
      lines.add(L10n.salaryBriefBlockLine(L10n.salaryBriefPayslipItems, items));
    }
    sections.add(lines.join('\n'));
  }

  // ② 个税 App
  if (b.hasTaxAppContent) {
    final lines = <String>[
      hasMonth
          ? L10n.salaryBriefTaxAppHeader(b.year!, b.month!)
          : L10n.salaryBriefTaxAppHeaderPlain,
    ];
    if (b.taxAppIncomeYuan != null) {
      lines.add(L10n.salaryBriefAmountLine(
          L10n.salaryBriefTaxAppIncome, _numText(b.taxAppIncomeYuan!)));
    }
    if (b.specialDeductionMonthlyYuan != null) {
      lines.add(L10n.salaryBriefMonthlyAmountLine(
          L10n.salaryBriefSpecialDeduction,
          _numText(b.specialDeductionMonthlyYuan!)));
    }
    final other = _blockText(b.taxOtherDeductionItems);
    if (other.isNotEmpty) {
      lines.add(
          L10n.salaryBriefBlockLine(L10n.salaryBriefTaxOtherItems, other));
    }
    if (b.priorWithheldTaxYuan != null) {
      lines.add(L10n.salaryBriefAmountLine(
          L10n.salaryBriefPriorWithheldTax,
          _numText(b.priorWithheldTaxYuan!)));
    }
    sections.add(lines.join('\n'));
  }

  // ③ 排班与口径
  if (b.hasScheduleContent) {
    final lines = <String>[L10n.salaryBriefShiftSectionHeader];
    final pattern = _blockText(b.shiftPattern);
    if (pattern.isNotEmpty) {
      lines.add(L10n.salaryBriefTextLine(L10n.salaryBriefShiftPattern, pattern));
    }
    final hoursParts = <String>[
      if (b.shiftHours != null)
        L10n.salaryBriefShiftHoursPart(_numText(b.shiftHours!)),
      if (b.breakMinutesPerShift != null)
        L10n.salaryBriefBreakPart('${b.breakMinutesPerShift}'),
    ];
    if (hoursParts.isNotEmpty) lines.add(hoursParts.join(sep));
    if (b.workShifts != null && b.nightShifts != null) {
      lines.add(L10n.salaryBriefShiftsBoth(b.workShifts!, b.nightShifts!));
    } else if (b.workShifts != null) {
      lines.add(L10n.salaryBriefShiftsWork(b.workShifts!));
    } else if (b.nightShifts != null) {
      lines.add(L10n.salaryBriefShiftsNight(b.nightShifts!));
    }
    if (b.overtimeNextMonth != null) {
      lines.add(L10n.salaryBriefTextLine(
          L10n.salaryBriefOvertimeOwnership,
          b.overtimeNextMonth!
              ? L10n.salaryBriefOvertimePrev
              : L10n.salaryBriefOvertimeCurrent));
    }
    final systemParts = <String>[
      if (b.comprehensive != null)
        L10n.salaryBriefTextLine(
            L10n.salaryBriefWorkHourSystem,
            b.comprehensive!
                ? L10n.salaryBriefSystemComprehensive
                : L10n.salaryBriefSystemStandard),
      if (b.comprehensive == true && b.monthlyStandardMode != null)
        L10n.salaryBriefTextLine(
          L10n.salaryBriefMonthlyStandard,
          b.monthlyStandardMode == MonthlyStandardMode.statutoryWorkdays
              ? L10n.salaryBriefStandardStatutory
              : (b.monthlyStandardHours != null
                  ? L10n.salaryBriefStandardFixed(_numText(b.monthlyStandardHours!))
                  : L10n.salaryBriefStandardFixedPlain),
        ),
    ];
    if (systemParts.isNotEmpty) lines.add(systemParts.join(sep));
    final otBase = b.overtimeBase;
    if (otBase != null) {
      final String value;
      switch (otBase) {
        case SalaryBriefOvertimeBase.basic:
          value = L10n.salaryBriefOtBaseBasic;
        case SalaryBriefOvertimeBase.basicPlusFixed:
          value = L10n.salaryBriefOtBasePlus;
        case SalaryBriefOvertimeBase.custom:
          value = b.overtimeBaseCustomYuan != null
              ? L10n.salaryBriefOtBaseCustom(
                  _numText(b.overtimeBaseCustomYuan!))
              : L10n.salaryBriefOtBaseCustomPlain;
        case SalaryBriefOvertimeBase.unsure:
          value = L10n.salaryBriefOtBaseUnsure;
      }
      lines.add(L10n.salaryBriefTextLine(L10n.salaryBriefOvertimeBase, value));
    }
    if (b.bonusPattern != null) {
      final value = switch (b.bonusPattern!) {
        SalaryBriefBonusPattern.fixedMonthly => L10n.salaryBriefBonusFixed,
        SalaryBriefBonusPattern.variableMonthly =>
          L10n.salaryBriefBonusVariable,
        SalaryBriefBonusPattern.oneOffThisMonth => L10n.salaryBriefBonusOneOff,
        SalaryBriefBonusPattern.unsure => L10n.salaryBriefBonusUnsure,
      };
      lines.add(L10n.salaryBriefTextLine(L10n.salaryBriefBonusPattern, value));
    }
    if (b.taxMode != null) {
      lines.add(L10n.salaryBriefTextLine(
        L10n.salaryTaxModeLabel,
        b.taxMode == SalaryIncomeTaxMode.labor
            ? L10n.salaryTaxModeLabor
            : L10n.salaryTaxModeWage,
      ));
    }
    if (b.yearEndTaxMode != null) {
      lines.add(L10n.salaryBriefTextLine(
        L10n.salaryYearEndTaxLabel,
        b.yearEndTaxMode == YearEndBonusTaxMode.separate
            ? L10n.salaryYearEndTaxSeparate
            : L10n.salaryYearEndTaxCombined,
      ));
    }
    if (b.employmentType != null) {
      lines.add(L10n.salaryBriefTextLine(L10n.salaryEmploymentLabel,
          L10n.salaryEmploymentName(b.employmentType!.name)));
    }
    if (b.templateId != null) {
      final templateName = L10n.salaryTemplateName(b.templateId!.trim());
      if (templateName.isNotEmpty) {
        lines.add(
            L10n.salaryBriefTextLine(L10n.salaryTemplateLabel, templateName));
      }
    }
    final baseParts = <String>[
      if (b.socialBaseYuan != null)
        L10n.salaryBriefAmountLine(
            L10n.salaryBriefSocialBase, _numText(b.socialBaseYuan!)),
      if (b.housingFundBaseYuan != null)
        L10n.salaryBriefAmountLine(
            L10n.salaryBriefHousingBase, _numText(b.housingFundBaseYuan!)),
    ];
    if (baseParts.isNotEmpty) lines.add(baseParts.join(sep));
    final notes = _blockText(b.otherNotes);
    if (notes.isNotEmpty) {
      lines.add(L10n.salaryBriefBlockLine(L10n.salaryBriefOtherNotes, notes));
    }
    sections.add(lines.join('\n'));
  }

  if (sections.isEmpty) return '';
  return sections.join('\n\n');
}

/// 复制给 AI 的完整内容 = 提示词 + 分隔线 + 资料文本（v0.15.9 批次 2）。
///
/// 没有资料（或资料整份为空）时等同于只复制提示词本身 —— 让 AI 页的主按钮
/// 在「还没填资料」时也能直接点。
String buildSalaryAiBundleText(SalaryAiBrief? brief) {
  final prompt = L10n.salaryAiPrompt;
  if (brief == null) return prompt;
  final body = buildSalaryAiBriefText(brief);
  if (body.isEmpty) return prompt;
  return '$prompt${L10n.salaryAiBundleDivider}$body';
}

/// 金额 / 数值 → 去掉多余小数位的文本（5000.00 → 5000，12.50 → 12.5）。
String _numText(num v) {
  final s = v.toStringAsFixed(2);
  if (s.endsWith('.00')) return s.substring(0, s.length - 3);
  if (s.endsWith('0')) return s.substring(0, s.length - 1);
  return s;
}

/// 多行文本块：统一换行、去掉行尾空白与首尾空行，保留中间原文与缩进。
String _blockText(String raw) {
  final lines = raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n');
  final out = [for (final l in lines) l.trimRight()];
  while (out.isNotEmpty && out.first.trim().isEmpty) {
    out.removeAt(0);
  }
  while (out.isNotEmpty && out.last.trim().isEmpty) {
    out.removeLast();
  }
  return out.join('\n');
}
