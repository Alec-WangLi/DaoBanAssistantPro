// app/lib/features/salary/salary_settings_form.dart
//
// 工资设置页的表单本体（v0.15.4）：分组字段、校验、恢复默认、工序表、反推时薪。
// 从 `salary_widgets.dart` 拆出来是为了每个文件都留在 E14 的 800 行以内。
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_icons.dart';

import '../../core/clock.dart';
import '../../core/design_tokens.dart';
import '../../core/glass/glass.dart';
import '../../core/l10n.dart';
import '../../core/widgets/glass_action_button.dart';
import '../../core/widgets/glass_choice_chip.dart';
import '../../core/widgets/glass_dialog.dart';
import '../../core/widgets/glass_field.dart';
import '../../core/widgets/glass_input.dart';
import '../../core/widgets/glass_pickers.dart';
import '../../core/widgets/glass_pressable.dart';
import '../../core/widgets/glass_snackbar.dart';
import '../../core/widgets/glass_switch.dart';
import '../../data/app_repository.dart';
import '../../domain/piece_work.dart';
import '../../domain/salary_calc.dart';
import '../../domain/salary_config.dart';
import '../../domain/salary_items.dart';
import '../../state/app_settings.dart';
import 'salary_ai_screen.dart';
import 'salary_piece_reverse_sheets.dart';
import 'salary_template_wizard.dart';

part 'salary_settings_sections.dart';
part 'salary_settings_template.dart';
part 'salary_settings_template_items.dart';

/// 工资设置页的表单件集合：持有所有文本控制器与各开关的当前值，保存时经
/// `parseYuanToCents` 校验并写回 `salaryConfig` prefs JSON。
///
/// 它是设置页的正文（设置页只剩 AppBar + 滚动容器 + 保存 / 恢复默认）。
class SalarySettingsForm extends ConsumerStatefulWidget {
  const SalarySettingsForm({
    super.key,
    required this.initialConfig,
    required this.onSaved,
  });

  final SalaryConfig initialConfig;

  /// 保存成功之后回调（设置页用它 `pop`）。
  final VoidCallback onSaved;

  @override
  ConsumerState<SalarySettingsForm> createState() => _SalarySettingsFormState();
}

class _SalarySettingsFormState extends ConsumerState<SalarySettingsForm> {
  late SalaryConfig _cfg;
  late SalaryPayMode _mode;
  late Map<String, TextEditingController> _cents;
  late Map<String, TextEditingController> _nums;
  late TextEditingController _nameCtrl;
  bool _saving = false;
  bool _showExample = false;

  /// 模板布局的「高级设置」折叠（默认收起）。
  bool _showAdvanced = false;

  /// part 里的 extension 不能直接调 `setState`（protected），经此转发。
  void _setState(VoidCallback fn) => setState(fn);

  @override
  void initState() {
    super.initState();
    _applyConfig(widget.initialConfig);
  }

  @override
  void didUpdateWidget(covariant SalarySettingsForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 设置页直接从 prefs 读：provider 的 `_load()` 是异步的，首帧拿到的还是
    // 默认配置；读完之后 initialConfig 变化时要把表单字段换成真配置
    // （用户还没保存过，`_cfg` 仍等于旧入参才覆盖，免得冲掉已填的内容）。
    if (oldWidget.initialConfig != widget.initialConfig &&
        _cfg == oldWidget.initialConfig) {
      _disposeControllers();
      _applyConfig(widget.initialConfig);
    }
  }

  void _applyConfig(SalaryConfig c) {
    _cfg = c;
    _mode = c.mode;
    _nameCtrl = TextEditingController(text: c.name);
    _cents = {
      'basic': _yuan(c.basicCents),
      'fixed': _yuan(c.fixedCents),
      'otherAllowance': _yuan(c.otherAllowanceCents),
      'bonus': _yuan(c.bonusCents),
      'otherAdd': _yuan(c.otherAddCents),
      'otherDeduct': _yuan(c.otherDeductCents),
      'night': _yuan(c.nightAllowanceCents),
      'hourly': _yuan(c.hourlyRateCents),
      'daily': _yuan(c.dailyRateCents),
      'otCustom': _yuan(c.overtimeBaseCustomCents),
      'dailyOtBase': _yuan(c.dailyOvertimeBaseCustomCents),
      'socialManual': _yuan(c.socialBaseManualCents),
      'housingManual': _yuan(c.housingBaseManualCents),
      'housingMin': _yuan(c.housingBaseMinCents),
      'housingMax': _yuan(c.housingBaseMaxCents),
      'socialMin': _yuan(c.socialBaseMinCents),
      'socialMax': _yuan(c.socialBaseMaxCents),
      'taxSpecial': _yuan(c.taxSpecialMonthlyCents),
      'taxOther': _yuan(c.taxOtherMonthlyCents),
      'taxPrior': _yuan(c.taxPriorWithheldCents),
      'annuity': _yuan(c.annuityCents),
    };
    _nums = {
      'rateWd': _numCtrl(c.overtimeWorkdayPercent.toString()),
      'rateRest': _numCtrl(c.overtimeRestPercent.toString()),
      'rateHoliday': _numCtrl(c.overtimeHolidayPercent.toString()),
      'dailyStdHours':
          _numCtrl(_plain(_hoursFromMinutes(c.dailyStandardMinutes))),
      'monthDays':
          _numCtrl(_plain((c.monthPaidDaysCenti / 100).toStringAsFixed(2))),
      'monthStdHours':
          _numCtrl(_plain(_hoursFromMinutes(c.monthlyStandardMinutes))),
      'breakMin': _numCtrl(c.breakMinutesPerShift.toString()),
      'leaveAnnual': _numCtrl(c.leaveAnnualPercent.toString()),
      'leavePersonal': _numCtrl(c.leavePersonalPercent.toString()),
      'leaveSick': _numCtrl(c.leaveSickPercent.toString()),
      'leaveOther': _numCtrl(c.leaveOtherPercent.toString()),
      'pension': _numCtrl(_plain((c.pensionBp / 100).toStringAsFixed(2))),
      'medical': _numCtrl(_plain((c.medicalBp / 100).toStringAsFixed(2))),
      'unemployment':
          _numCtrl(_plain((c.unemploymentBp / 100).toStringAsFixed(2))),
      'housing': _numCtrl(_plain((c.housingFundBp / 100).toStringAsFixed(2))),
      // 发薪日（v0.15.14）：留空 = 0（未设置，桌面不显示发薪日倒计时）。
      'payday': _numCtrl(c.payday == 0 ? '' : '${c.payday}'),
    };
  }

  void _disposeControllers() {
    _nameCtrl.dispose();
    for (final c in _cents.values) {
      c.dispose();
    }
    for (final c in _nums.values) {
      c.dispose();
    }
  }

  @override
  void dispose() {
    _disposeControllers();
    super.dispose();
  }

  static String _plain(String s) =>
      s.contains('.') ? s.replaceFirst(RegExp(r'\.?0+$'), '') : s;

  static String _hoursFromMinutes(int m) =>
      _plain((m / 60).toStringAsFixed(m % 60 == 0 ? 0 : 2));

  TextEditingController _numCtrl(String text) =>
      TextEditingController(text: text);

  TextEditingController _yuan(int cents) {
    final v = cents / 100;
    return TextEditingController(
        text: v == v.roundToDouble()
            ? v.round().toString()
            : v.toStringAsFixed(2));
  }

  int? _parseCents(String key) => parseYuanToCents(_cents[key]!.text);

  /// 发薪日：留空 = 0（未设置）；1–31 合法；其余（含非整数）返回 null 由保存拦下。
  int? _parsePayday() {
    final raw = _nums['payday']!.text.trim();
    if (raw.isEmpty) return 0;
    final n = int.tryParse(raw);
    if (n == null || n < 0 || n > 31) return null;
    return n;
  }

  double? _parseNum(String key) {
    final v = double.tryParse(_nums[key]!.text.trim().replaceAll(',', ''));
    if (v == null || v.isNaN || v.isInfinite || v < 0) return null;
    return v;
  }

  int? _parseNumInt(String key, {int min = 0, int? max}) {
    final v = _parseNum(key);
    if (v == null) return null;
    var n = v.round();
    if (n < min) n = min;
    if (max != null && n > max) n = max;
    return n;
  }

  String _modeLabel(SalaryPayMode m) => switch (m) {
        SalaryPayMode.monthly => L10n.salaryModeMonthly,
        SalaryPayMode.hourly => L10n.salaryModeHourly,
        SalaryPayMode.daily => L10n.salaryModeDaily,
        SalaryPayMode.piece => L10n.salaryModePiece,
      };

  String _modeHint(SalaryPayMode m) => switch (m) {
        SalaryPayMode.monthly => L10n.salaryModeHintMonthly,
        SalaryPayMode.hourly => L10n.salaryModeHintHourly,
        SalaryPayMode.daily => L10n.salaryModeHintDaily,
        SalaryPayMode.piece => L10n.salaryModeHintPiece,
      };

  /// 表单当前值（非法输入回退到上次应用的配置）：给 AI 填写助手当基准配置，
  /// 这样「应用到设置」不会把用户已经手填但还没保存的内容冲掉。
  SalaryConfig _formConfigDraft() {
    final b = _cfg;
    int cents(String k, int fallback) => _parseCents(k) ?? fallback;
    int bp(String k, int fallback) {
      final v = _parseNum(k);
      return v == null ? fallback : (v * 100).round().clamp(0, 10000);
    }

    final dailyHours = _parseNum('dailyStdHours');
    final monthDays = _parseNum('monthDays');
    final monthStdHours = _parseNum('monthStdHours');
    return b.copyWith(
      name: _nameCtrl.text.trim(),
      basicCents: cents('basic', b.basicCents),
      fixedCents: cents('fixed', b.fixedCents),
      otherAllowanceCents: cents('otherAllowance', b.otherAllowanceCents),
      bonusCents: cents('bonus', b.bonusCents),
      otherAddCents: cents('otherAdd', b.otherAddCents),
      otherDeductCents: cents('otherDeduct', b.otherDeductCents),
      nightAllowanceCents: cents('night', b.nightAllowanceCents),
      hourlyRateCents: cents('hourly', b.hourlyRateCents),
      dailyRateCents: cents('daily', b.dailyRateCents),
      overtimeBaseCustomCents:
          cents('otCustom', b.overtimeBaseCustomCents),
      dailyOvertimeBaseCustomCents:
          cents('dailyOtBase', b.dailyOvertimeBaseCustomCents),
      socialBaseManualCents: cents('socialManual', b.socialBaseManualCents),
      housingBaseManualCents:
          cents('housingManual', b.housingBaseManualCents),
      housingBaseMinCents: cents('housingMin', b.housingBaseMinCents),
      housingBaseMaxCents: cents('housingMax', b.housingBaseMaxCents),
      socialBaseMinCents: cents('socialMin', b.socialBaseMinCents),
      socialBaseMaxCents: cents('socialMax', b.socialBaseMaxCents),
      taxSpecialMonthlyCents:
          cents('taxSpecial', b.taxSpecialMonthlyCents),
      taxOtherMonthlyCents: cents('taxOther', b.taxOtherMonthlyCents),
      taxPriorWithheldCents: cents('taxPrior', b.taxPriorWithheldCents),
      annuityCents: cents('annuity', b.annuityCents),
      overtimeWorkdayPercent:
          _parseNumInt('rateWd', min: 0, max: 1000) ?? b.overtimeWorkdayPercent,
      overtimeRestPercent:
          _parseNumInt('rateRest', min: 0, max: 1000) ?? b.overtimeRestPercent,
      overtimeHolidayPercent:
          _parseNumInt('rateHoliday', min: 0, max: 1000) ??
              b.overtimeHolidayPercent,
      dailyStandardMinutes: dailyHours == null
          ? b.dailyStandardMinutes
          : (dailyHours * 60).round().clamp(60, 1440),
      monthPaidDaysCenti: monthDays == null
          ? b.monthPaidDaysCenti
          : (monthDays * 100).round().clamp(100, 3100),
      monthlyStandardMinutes: monthStdHours == null
          ? b.monthlyStandardMinutes
          : (monthStdHours * 60).round().clamp(60, 744 * 60),
      breakMinutesPerShift:
          _parseNumInt('breakMin', max: 720) ?? b.breakMinutesPerShift,
      leaveAnnualPercent:
          _parseNumInt('leaveAnnual', max: 100) ?? b.leaveAnnualPercent,
      leavePersonalPercent:
          _parseNumInt('leavePersonal', max: 100) ?? b.leavePersonalPercent,
      leaveSickPercent:
          _parseNumInt('leaveSick', max: 100) ?? b.leaveSickPercent,
      leaveOtherPercent:
          _parseNumInt('leaveOther', max: 100) ?? b.leaveOtherPercent,
      pensionBp: bp('pension', b.pensionBp),
      medicalBp: bp('medical', b.medicalBp),
      unemploymentBp: bp('unemployment', b.unemploymentBp),
      housingFundBp: bp('housing', b.housingFundBp),
      payday: _parsePayday() ?? b.payday,
    );
  }

  Future<void> _save() async {
    if (_saving) return;
    final basic = _parseCents('basic');
    final fixed = _parseCents('fixed');
    final otherAllowance = _parseCents('otherAllowance');
    final bonus = _parseCents('bonus');
    final otherAdd = _parseCents('otherAdd');
    final otherDeduct = _parseCents('otherDeduct');
    final night = _parseCents('night');
    final hourly = _parseCents('hourly');
    final daily = _parseCents('daily');
    final otCustom = _parseCents('otCustom');
    final dailyOtBase = _parseCents('dailyOtBase');
    final socialManual = _parseCents('socialManual');
    final housingManual = _parseCents('housingManual');
    final housingMin = _parseCents('housingMin');
    final housingMax = _parseCents('housingMax');
    final socialMin = _parseCents('socialMin');
    final socialMax = _parseCents('socialMax');
    final taxSpecial = _parseCents('taxSpecial');
    final taxOther = _parseCents('taxOther');
    final taxPrior = _parseCents('taxPrior');
    final annuity = _parseCents('annuity');
    final rateWd = _parseNumInt('rateWd', min: 0, max: 1000);
    final rateRest = _parseNumInt('rateRest', min: 0, max: 1000);
    final rateHoliday = _parseNumInt('rateHoliday', min: 0, max: 1000);
    final dailyStdHours = _parseNum('dailyStdHours');
    final monthDays = _parseNum('monthDays');
    final monthStdHours = _parseNum('monthStdHours');
    final breakMin = _parseNumInt('breakMin', max: 720);
    final leaveAnnual = _parseNumInt('leaveAnnual', max: 100);
    final leavePersonal = _parseNumInt('leavePersonal', max: 100);
    final leaveSick = _parseNumInt('leaveSick', max: 100);
    final leaveOther = _parseNumInt('leaveOther', max: 100);
    final pension = _parseNum('pension');
    final medical = _parseNum('medical');
    final unemployment = _parseNum('unemployment');
    final housing = _parseNum('housing');

    bool rel(String key) => _fieldVisibleInTemplate(key);
    final checks = <(num?, String)>[
      if (rel('basic')) (basic, L10n.salaryBasicSalary),
      if (rel('fixed')) (fixed, L10n.salaryFixedAllowance),
      if (rel('otherAllowance')) (otherAllowance, L10n.salaryOtherAllowance),
      if (rel('bonus')) (bonus, L10n.salaryDefaultBonusLabel),
      if (rel('otherAdd')) (otherAdd, L10n.salaryOtherAdd),
      if (rel('otherDeduct')) (otherDeduct, L10n.salaryOtherDeduct),
      if (rel('night')) (night, L10n.salaryNightAmountShift),
      if (rel('hourly')) (hourly, L10n.salaryHourlyRateLabel),
      if (rel('daily')) (daily, L10n.salaryDailyRateLabel),
      if (rel('otCustom')) (otCustom, L10n.salaryOvertimeBaseCustomLabel),
      if (rel('dailyOtBase')) (dailyOtBase, L10n.salaryDailyOtBaseCustomLabel),
      if (rel('socialManual')) (socialManual, L10n.salarySocialBaseManualLabel),
      if (rel('housingManual')) (housingManual, L10n.salaryHousingBaseManualLabel),
      if (rel('housingMin')) (housingMin, L10n.salaryHousingBaseMinLabel),
      if (rel('housingMax')) (housingMax, L10n.salaryHousingBaseMaxLabel),
      if (rel('socialMin')) (socialMin, L10n.salarySocialMinLabel),
      if (rel('socialMax')) (socialMax, L10n.salarySocialMaxLabel),
      if (rel('taxSpecial')) (taxSpecial, L10n.salaryTaxSpecialLabel),
      if (rel('taxOther')) (taxOther, L10n.salaryTaxOtherLabel),
      if (rel('taxPrior')) (taxPrior, L10n.salaryTaxPriorLabel),
      if (rel('annuity')) (annuity, L10n.salaryAnnuityLabel),
      if (rel('rateWd')) (rateWd, L10n.salaryRateWeekday),
      if (rel('rateRest')) (rateRest, L10n.salaryRateRest),
      if (rel('rateHoliday')) (rateHoliday, L10n.salaryRateHoliday),
      if (rel('dailyStdHours')) (dailyStdHours, L10n.salaryDailyStandardLabel),
      if (rel('monthDays')) (monthDays, L10n.salaryMonthPaidDaysLabel),
      if (rel('monthStdHours')) (monthStdHours, L10n.salaryMonthlyStandardLabel),
      if (rel('breakMin')) (breakMin, L10n.salaryBreakMinutesLabel),
      if (rel('leaveAnnual')) (leaveAnnual, L10n.salaryLeaveAnnual),
      if (rel('leavePersonal')) (leavePersonal, L10n.salaryLeavePersonal),
      if (rel('leaveSick')) (leaveSick, L10n.salaryLeaveSick),
      if (rel('leaveOther')) (leaveOther, L10n.salaryLeaveOther),
      if (rel('pension')) (pension, L10n.salaryPensionLabel),
      if (rel('medical')) (medical, L10n.salaryMedicalLabel),
      if (rel('unemployment')) (unemployment, L10n.salaryUnemploymentLabel),
      if (rel('housing')) (housing, L10n.salaryHousingFundLabel),
    ];
    for (final (v, label) in checks) {
      if (v == null) {
        showGlassSnack(context, L10n.salaryInvalidNumber(label),
            icon: AppIcons.error);
        return;
      }
    }
    final payday = _parsePayday();
    if (payday == null && rel('payday')) {
      showGlassSnack(context, L10n.salaryInvalidNumber(L10n.salaryPaydayLabel),
          icon: AppIcons.error);
      return;
    }
    final dailyStd = dailyStdHours == null
        ? _cfg.dailyStandardMinutes
        : (dailyStdHours * 60).round().clamp(60, 1440);
    final monthStd = monthStdHours == null
        ? _cfg.monthlyStandardMinutes
        : (monthStdHours * 60).round().clamp(60, 744 * 60);
    final monthDaysCenti = monthDays == null
        ? _cfg.monthPaidDaysCenti
        : (monthDays * 100).round().clamp(100, 3100);
    int bpOf(double? pct, int fallback) => pct == null
        ? fallback
        : (pct * 100).round().clamp(0, 10000);
    final next = _cfg.copyWith(
      mode: _mode,
      name: _nameCtrl.text.trim(),
      basicCents: basic ?? _cfg.basicCents,
      fixedCents: fixed ?? _cfg.fixedCents,
      otherAllowanceCents: otherAllowance ?? _cfg.otherAllowanceCents,
      bonusCents: bonus ?? _cfg.bonusCents,
      otherAddCents: otherAdd ?? _cfg.otherAddCents,
      otherDeductCents: otherDeduct ?? _cfg.otherDeductCents,
      nightAllowanceCents: night ?? _cfg.nightAllowanceCents,
      hourlyRateCents: hourly ?? _cfg.hourlyRateCents,
      dailyRateCents: daily ?? _cfg.dailyRateCents,
      overtimeBaseCustomCents: otCustom ?? _cfg.overtimeBaseCustomCents,
      dailyOvertimeBaseCustomCents:
          dailyOtBase ?? _cfg.dailyOvertimeBaseCustomCents,
      overtimeWorkdayPercent: rateWd ?? _cfg.overtimeWorkdayPercent,
      overtimeRestPercent: rateRest ?? _cfg.overtimeRestPercent,
      overtimeHolidayPercent: rateHoliday ?? _cfg.overtimeHolidayPercent,
      dailyStandardMinutes: dailyStd,
      monthPaidDaysCenti: monthDaysCenti,
      monthlyStandardMinutes: monthStd,
      breakMinutesPerShift: breakMin ?? _cfg.breakMinutesPerShift,
      leaveAnnualPercent: leaveAnnual ?? _cfg.leaveAnnualPercent,
      leavePersonalPercent: leavePersonal ?? _cfg.leavePersonalPercent,
      leaveSickPercent: leaveSick ?? _cfg.leaveSickPercent,
      leaveOtherPercent: leaveOther ?? _cfg.leaveOtherPercent,
      socialBaseManualCents: socialManual ?? _cfg.socialBaseManualCents,
      housingBaseManualCents: housingManual ?? _cfg.housingBaseManualCents,
      housingBaseMinCents: housingMin ?? _cfg.housingBaseMinCents,
      housingBaseMaxCents: housingMax ?? _cfg.housingBaseMaxCents,
      socialBaseMinCents: socialMin ?? _cfg.socialBaseMinCents,
      socialBaseMaxCents: socialMax ?? _cfg.socialBaseMaxCents,
      pensionBp: bpOf(pension, _cfg.pensionBp),
      medicalBp: bpOf(medical, _cfg.medicalBp),
      unemploymentBp: bpOf(unemployment, _cfg.unemploymentBp),
      housingFundBp: bpOf(housing, _cfg.housingFundBp),
      taxSpecialMonthlyCents: taxSpecial ?? _cfg.taxSpecialMonthlyCents,
      taxOtherMonthlyCents: taxOther ?? _cfg.taxOtherMonthlyCents,
      taxPriorWithheldCents: taxPrior ?? _cfg.taxPriorWithheldCents,
      annuityCents: annuity ?? _cfg.annuityCents,
      payday: payday ?? _cfg.payday,
    );
    setState(() => _saving = true);
    try {
      await ref
          .read(appSettingsProvider.notifier)
          .setSalaryConfigJson(jsonEncode(next.toJson()));
      if (!mounted) return;
      showGlassSnack(context, L10n.salarySaved,
          icon: AppIcons.success);
      widget.onSaved();
    } catch (_) {
      if (!mounted) return;
      showGlassSnack(context, L10n.salarySaveFailed,
          icon: AppIcons.error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final muted = AppTokens.inkMuted(context);
    final isMonthly = _mode == SalaryPayMode.monthly;
    final isHourly = _mode == SalaryPayMode.hourly;
    final isDaily = _mode == SalaryPayMode.daily;
    final isPiece = _mode == SalaryPayMode.piece;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_cfg.templateId.isNotEmpty) ..._templateBody(context) else ...[
        _templateEntryCard(context),
        _section(L10n.salaryAiTitle),
        _aiHelperGroup(),
        _section(L10n.salaryExampleTitle),
        _exampleGroup(),
        _section(L10n.salaryModeTitle),
        GlassTile(
          translucentFill: false,
          padding: const EdgeInsets.all(AppTokens.spaceLg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: AppTokens.spaceSm,
                runSpacing: AppTokens.spaceSm,
                children: [
                  for (final m in SalaryPayMode.values)
                    GlassChoiceChip(
                      key: Key('salary-mode-${m.name}'),
                      label: _modeLabel(m),
                      color: primary,
                      selected: _mode == m,
                      onTap: () => setState(() => _mode = m),
                    ),
                ],
              ),
              const SizedBox(height: AppTokens.spaceSm),
              Text(_modeHint(_mode),
                  style: AppTokens.microText.copyWith(color: muted)),
              const SizedBox(height: AppTokens.spaceLg),
              _textField('name', _nameCtrl, L10n.salaryNameLabel,
                  hint: L10n.salaryNameHint, maxLength: 20),
            ],
          ),
        ),
        if (isMonthly) ...[
          _section(L10n.salaryGroupIncome, hint: L10n.salaryHintIncome),
          _group([
            _yuanField('basic', L10n.salaryBasicSalary),
            _yuanField('fixed', L10n.salaryFixedAllowance),
            _yuanField('otherAllowance', L10n.salaryOtherAllowance),
            _bonusField(),
          ]),
          _section(L10n.salaryGroupNight, hint: L10n.salaryHintNight),
          _nightGroup(),
          _section(L10n.salaryGroupOvertime, hint: L10n.salaryHintOvertime),
          _overtimeGroup(showBase: true),
          _section(L10n.salaryGroupHours, hint: L10n.salaryHintHours),
          _hoursGroup(showComprehensive: true),
          _section(L10n.salaryGroupLeave, hint: L10n.salaryHintLeave),
          _group([
            _numField('leaveAnnual', L10n.salaryLeaveAnnual, suffix: '%'),
            _numField('leavePersonal', L10n.salaryLeavePersonal, suffix: '%'),
            _numField('leaveSick', L10n.salaryLeaveSick, suffix: '%'),
            _numField('leaveOther', L10n.salaryLeaveOther, suffix: '%'),
            Text(L10n.salaryLeaveCompHint,
                style: AppTokens.microText.copyWith(color: muted)),
          ]),
          _section(L10n.salaryGroupSocial, hint: L10n.salaryHintSocial),
          _socialGroup(),
          _section(L10n.salaryGroupTax, hint: L10n.salaryHintTax),
          _taxGroup(),
          _section(L10n.salaryGroupOther, hint: L10n.salaryHintOther),
          _group([
            _yuanField('otherAdd', L10n.salaryOtherAdd),
            _yuanField('otherDeduct', L10n.salaryOtherDeduct),
          ]),
        ] else if (isHourly) ...[
          _section(L10n.salaryGroupHourlyRate),
          _group([
            _yuanField('hourly', L10n.salaryHourlyRateLabel),
            Text(L10n.salaryHourlyRateHint,
                style: AppTokens.microText.copyWith(color: muted)),
            const SizedBox(height: AppTokens.spaceSm),
            GlassActionButton(
              key: const Key('salary-reverse-open'),
              label: L10n.salaryReverseTitle,
              icon: const Icon(AppIcons.calculate),
              onPressed: _openReverseSheet,
            ),
          ]),
          _section(L10n.salaryGroupNight, hint: L10n.salaryHintNight),
          _nightGroup(),
          _section(L10n.salaryGroupOvertime, hint: L10n.salaryHintOvertime),
          _overtimeGroup(showBase: false),
          _section(L10n.salaryGroupHours, hint: L10n.salaryHintHours),
          _hoursGroup(showComprehensive: false),
          _section(L10n.salaryGroupSocial, hint: L10n.salaryHintSocial),
          _socialGroup(),
          _section(L10n.salaryGroupTax, hint: L10n.salaryHintTax),
          _taxGroup(),
          _section(L10n.salaryGroupOther, hint: L10n.salaryHintOther),
          _group([
            _yuanField('otherAllowance', L10n.salaryOtherAllowance),
            _bonusField(),
            _yuanField('otherAdd', L10n.salaryOtherAdd),
            _yuanField('otherDeduct', L10n.salaryOtherDeduct),
          ]),
        ] else if (isDaily) ...[
          _section(L10n.salaryGroupDailyRate),
          _group([
            _yuanField('daily', L10n.salaryDailyRateLabel),
            Text(L10n.salaryDailyRateHint,
                style: AppTokens.microText.copyWith(color: muted)),
          ]),
          _section(L10n.salaryGroupOvertime, hint: L10n.salaryHintOvertime),
          _overtimeGroup(showBase: false, showDailyBase: true),
          _section(L10n.salaryGroupHours, hint: L10n.salaryHintHours),
          _group([
            _numField('dailyStdHours', L10n.salaryDailyStandardLabel, suffix: L10n.salaryUnitHour),
          ]),
          _section(L10n.salaryGroupSocial, hint: L10n.salaryHintSocial),
          _socialGroup(),
          _section(L10n.salaryGroupTax, hint: L10n.salaryHintTax),
          _taxGroup(),
          _section(L10n.salaryGroupOther, hint: L10n.salaryHintOther),
          _group([
            _yuanField('otherAllowance', L10n.salaryOtherAllowance),
            _bonusField(),
            _yuanField('otherAdd', L10n.salaryOtherAdd),
            _yuanField('otherDeduct', L10n.salaryOtherDeduct),
          ]),
        ] else if (isPiece) ...[
          _section(L10n.salaryGroupPiece, hint: L10n.salaryHintPiece),
          _pieceGroup(),
          _section(L10n.salaryGroupSocial, hint: L10n.salaryHintSocial),
          _socialGroup(),
          _section(L10n.salaryGroupTax, hint: L10n.salaryHintTax),
          _taxGroup(),
          _section(L10n.salaryGroupOther, hint: L10n.salaryHintOther),
          _group([
            _yuanField('otherAllowance', L10n.salaryOtherAllowance),
            _bonusField(),
            _yuanField('otherAdd', L10n.salaryOtherAdd),
            _yuanField('otherDeduct', L10n.salaryOtherDeduct),
          ]),
        ],
        _section(L10n.salaryMonthAdjustTitle, hint: L10n.salaryHintMonthAdjust),
        _monthAdjustGroup(),
        // v0.15.14：桌面「工资 / 工时」卡的两项设置 —— 每月发薪日（进 SalaryConfig）
        // 与「在桌面显示预计工资」隐私开关（独立 prefs 键，默认关）。
        _section(L10n.salaryWidgetGroup, hint: L10n.salaryPaydayHint),
        _group([
          _numField('payday', L10n.salaryPaydayLabel),
          _switchRow(
            keyName: 'salary-widget-show-amount-switch',
            title: L10n.salaryWidgetShowAmount,
            subtitle: L10n.salaryWidgetShowAmountHint,
            value: ref.watch(
                appSettingsProvider.select((s) => s.showSalaryOnWidget)),
            onChanged: (v) => ref
                .read(appSettingsProvider.notifier)
                .setShowSalaryOnWidget(v),
          ),
        ]),
        ],
        const SizedBox(height: AppTokens.spaceLg),
        GlassActionButton(
          key: const Key('salary-save-button'),
          variant: GlassActionVariant.primary,
          label: L10n.save,
          icon: const Icon(AppIcons.confirm),
          onPressed: _save,
        ),
        const SizedBox(height: AppTokens.spaceMd),
        Center(
          child: GlassActionButton(
            key: const Key('salary-reset-button'),
            label: L10n.salaryResetDefaults,
            variant: GlassActionVariant.danger,
            onPressed: _resetDefaults,
          ),
        ),
      ],
    );
  }

  // ── 小件 ──────────────────────────────────────────────────────────────────


  Future<void> _editProcess(PieceProcess? existing, int count) async {
    final result = await showSalaryProcessSheet(context, existing: existing);
    if (!mounted || result == null) return;
    final (name, priceCents) = result;
    await ref.read(appRepositoryProvider).savePieceProcess(
          PieceProcess(
            id: existing?.id,
            name: name,
            unitPriceCents: priceCents,
            order: existing?.order ?? count,
          ),
        );
    if (!mounted) return;
    showGlassSnack(context, L10n.salarySaved, icon: AppIcons.success);
  }

  Future<void> _deleteProcess(PieceProcess p) async {
    if (p.id == null) return;
    final ok = await showGlassDialog<bool>(
      context: context,
      builder: (dialogContext) => GlassDialog(
        title: L10n.salaryProcessDeleteTitle,
        content: Text(L10n.salaryProcessDeleteBody),
        actions: [
          GlassActionButton(
            label: L10n.cancel,
            onPressed: () => Navigator.pop(dialogContext, false),
          ),
          const SizedBox(width: AppTokens.spaceSm),
          GlassActionButton(
            variant: GlassActionVariant.danger,
            label: L10n.delete,
            onPressed: () => Navigator.pop(dialogContext, true),
          ),
        ],
      ),
    );
    if (!mounted || ok != true) return;
    await ref.read(appRepositoryProvider).deletePieceProcess(p.id!);
  }

  Future<void> _resetDefaults() async {
    final ok = await showGlassDialog<bool>(
      context: context,
      builder: (dialogContext) => GlassDialog(
        title: L10n.salaryResetTitle,
        content: Text(L10n.salaryResetBody),
        actions: [
          GlassActionButton(
            label: L10n.cancel,
            onPressed: () => Navigator.pop(dialogContext, false),
          ),
          const SizedBox(width: AppTokens.spaceSm),
          GlassActionButton(
            key: const Key('salary-reset-confirm'),
            variant: GlassActionVariant.danger,
            label: L10n.salaryResetConfirm,
            onPressed: () => Navigator.pop(dialogContext, true),
          ),
        ],
      ),
    );
    if (!mounted || ok != true) return;
    final fresh = const SalaryConfig();
    await ref
        .read(appSettingsProvider.notifier)
        .setSalaryConfigJson(jsonEncode(fresh.toJson()));
    if (!mounted) return;
    setState(() {
      _disposeControllers();
      _applyConfig(fresh);
    });
    showGlassSnack(context, L10n.salaryResetDone,
        icon: AppIcons.reset);
  }
}
