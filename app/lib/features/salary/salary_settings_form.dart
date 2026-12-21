// app/lib/features/salary/salary_settings_form.dart
//
// 工资设置页的表单本体（v0.15.4）：分组字段、校验、恢复默认、工序表、反推时薪。
// 从 `salary_widgets.dart` 拆出来是为了每个文件都留在 E14 的 800 行以内。
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';

import '../../core/design_tokens.dart';
import '../../core/glass/glass.dart';
import '../../core/l10n.dart';
import '../../core/widgets/glass_action_button.dart';
import '../../core/widgets/glass_choice_chip.dart';
import '../../core/widgets/glass_dialog.dart';
import '../../core/widgets/glass_field.dart';
import '../../core/widgets/glass_input.dart';
import '../../core/widgets/glass_snackbar.dart';
import '../../core/widgets/glass_switch.dart';
import '../../data/app_repository.dart';
import '../../domain/piece_work.dart';
import '../../domain/salary_calc.dart';
import '../../domain/salary_config.dart';
import '../../state/app_settings.dart';
import 'salary_piece_reverse_sheets.dart';

part 'salary_settings_sections.dart';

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
      'otherAdd': _yuan(c.otherAddCents),
      'otherDeduct': _yuan(c.otherDeductCents),
      'night': _yuan(c.nightAllowanceCents),
      'hourly': _yuan(c.hourlyRateCents),
      'daily': _yuan(c.dailyRateCents),
      'otCustom': _yuan(c.overtimeBaseCustomCents),
      'socialManual': _yuan(c.socialBaseManualCents),
      'socialMin': _yuan(c.socialBaseMinCents),
      'socialMax': _yuan(c.socialBaseMaxCents),
      'taxSpecial': _yuan(c.taxSpecialMonthlyCents),
      'taxPrior': _yuan(c.taxPriorWithheldCents),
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

  Future<void> _save() async {
    if (_saving) return;
    final basic = _parseCents('basic');
    final fixed = _parseCents('fixed');
    final otherAllowance = _parseCents('otherAllowance');
    final otherAdd = _parseCents('otherAdd');
    final otherDeduct = _parseCents('otherDeduct');
    final night = _parseCents('night');
    final hourly = _parseCents('hourly');
    final daily = _parseCents('daily');
    final otCustom = _parseCents('otCustom');
    final socialManual = _parseCents('socialManual');
    final socialMin = _parseCents('socialMin');
    final socialMax = _parseCents('socialMax');
    final taxSpecial = _parseCents('taxSpecial');
    final taxPrior = _parseCents('taxPrior');
    final rateWd = _parseNumInt('rateWd', min: 1, max: 1000);
    final rateRest = _parseNumInt('rateRest', min: 1, max: 1000);
    final rateHoliday = _parseNumInt('rateHoliday', min: 1, max: 1000);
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

    final checks = <(num?, String)>[
      (basic, L10n.salaryBasicSalary),
      (fixed, L10n.salaryFixedAllowance),
      (otherAllowance, L10n.salaryOtherAllowance),
      (otherAdd, L10n.salaryOtherAdd),
      (otherDeduct, L10n.salaryOtherDeduct),
      (night, L10n.salaryNightAmountShift),
      (hourly, L10n.salaryHourlyRateLabel),
      (daily, L10n.salaryDailyRateLabel),
      (otCustom, L10n.salaryOvertimeBaseCustomLabel),
      (socialManual, L10n.salarySocialBaseManualLabel),
      (socialMin, L10n.salarySocialMinLabel),
      (socialMax, L10n.salarySocialMaxLabel),
      (taxSpecial, L10n.salaryTaxSpecialLabel),
      (taxPrior, L10n.salaryTaxPriorLabel),
      (rateWd, L10n.salaryRateWeekday),
      (rateRest, L10n.salaryRateRest),
      (rateHoliday, L10n.salaryRateHoliday),
      (dailyStdHours, L10n.salaryDailyStandardLabel),
      (monthDays, L10n.salaryMonthPaidDaysLabel),
      (monthStdHours, L10n.salaryMonthlyStandardLabel),
      (breakMin, L10n.salaryBreakMinutesLabel),
      (leaveAnnual, L10n.salaryLeaveAnnual),
      (leavePersonal, L10n.salaryLeavePersonal),
      (leaveSick, L10n.salaryLeaveSick),
      (leaveOther, L10n.salaryLeaveOther),
      (pension, L10n.salaryPensionLabel),
      (medical, L10n.salaryMedicalLabel),
      (unemployment, L10n.salaryUnemploymentLabel),
      (housing, L10n.salaryHousingFundLabel),
    ];
    for (final (v, label) in checks) {
      if (v == null) {
        showGlassSnack(context, L10n.salaryInvalidNumber(label),
            icon: Icons.error_outline);
        return;
      }
    }
    final dailyStd = (dailyStdHours! * 60).round().clamp(60, 1440);
    final monthStd = (monthStdHours! * 60).round().clamp(60, 744 * 60);
    final monthDaysCenti = (monthDays! * 100).round().clamp(100, 3100);
    final next = _cfg.copyWith(
      mode: _mode,
      name: _nameCtrl.text.trim(),
      basicCents: basic,
      fixedCents: fixed,
      otherAllowanceCents: otherAllowance,
      otherAddCents: otherAdd,
      otherDeductCents: otherDeduct,
      nightAllowanceCents: night,
      hourlyRateCents: hourly,
      dailyRateCents: daily,
      overtimeBaseCustomCents: otCustom,
      overtimeWorkdayPercent: rateWd,
      overtimeRestPercent: rateRest,
      overtimeHolidayPercent: rateHoliday,
      dailyStandardMinutes: dailyStd,
      monthPaidDaysCenti: monthDaysCenti,
      monthlyStandardMinutes: monthStd,
      breakMinutesPerShift: breakMin,
      leaveAnnualPercent: leaveAnnual,
      leavePersonalPercent: leavePersonal,
      leaveSickPercent: leaveSick,
      leaveOtherPercent: leaveOther,
      socialBaseManualCents: socialManual,
      socialBaseMinCents: socialMin,
      socialBaseMaxCents: socialMax,
      pensionBp: (pension! * 100).round().clamp(0, 10000),
      medicalBp: (medical! * 100).round().clamp(0, 10000),
      unemploymentBp: (unemployment! * 100).round().clamp(0, 10000),
      housingFundBp: (housing! * 100).round().clamp(0, 10000),
      taxSpecialMonthlyCents: taxSpecial,
      taxPriorWithheldCents: taxPrior,
    );
    setState(() => _saving = true);
    try {
      await ref
          .read(appSettingsProvider.notifier)
          .setSalaryConfigJson(jsonEncode(next.toJson()));
      if (!mounted) return;
      showGlassSnack(context, L10n.salarySaved,
          icon: Icons.check_circle_outline);
      widget.onSaved();
    } catch (_) {
      if (!mounted) return;
      showGlassSnack(context, L10n.salarySaveFailed,
          icon: Icons.error_outline);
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
          _section(L10n.salaryGroupIncome),
          _group([
            _yuanField('basic', L10n.salaryBasicSalary),
            _yuanField('fixed', L10n.salaryFixedAllowance),
            _yuanField('otherAllowance', L10n.salaryOtherAllowance),
          ]),
          _section(L10n.salaryGroupNight),
          _nightGroup(),
          _section(L10n.salaryGroupOvertime),
          _overtimeGroup(showBase: true),
          _section(L10n.salaryGroupHours),
          _hoursGroup(showComprehensive: true),
          _section(L10n.salaryGroupLeave),
          _group([
            _numField('leaveAnnual', L10n.salaryLeaveAnnual, suffix: '%'),
            _numField('leavePersonal', L10n.salaryLeavePersonal, suffix: '%'),
            _numField('leaveSick', L10n.salaryLeaveSick, suffix: '%'),
            _numField('leaveOther', L10n.salaryLeaveOther, suffix: '%'),
            Text(L10n.salaryLeaveCompHint,
                style: AppTokens.microText.copyWith(color: muted)),
          ]),
          _section(L10n.salaryGroupSocial),
          _socialGroup(),
          _section(L10n.salaryGroupTax),
          _taxGroup(),
          _section(L10n.salaryGroupOther),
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
              icon: const Icon(Icons.calculate_outlined),
              onPressed: _openReverseSheet,
            ),
          ]),
          _section(L10n.salaryGroupNight),
          _nightGroup(),
          _section(L10n.salaryGroupOvertime),
          _overtimeGroup(showBase: false),
          _section(L10n.salaryGroupHours),
          _hoursGroup(showComprehensive: false),
          _section(L10n.salaryGroupSocial),
          _socialGroup(),
          _section(L10n.salaryGroupTax),
          _taxGroup(),
          _section(L10n.salaryGroupOther),
          _group([
            _yuanField('otherAllowance', L10n.salaryOtherAllowance),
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
          _section(L10n.salaryGroupOvertime),
          _overtimeGroup(showBase: false),
          _section(L10n.salaryGroupHours),
          _group([
            _numField('dailyStdHours', L10n.salaryDailyStandardLabel, suffix: L10n.salaryUnitHour),
          ]),
          _section(L10n.salaryGroupSocial),
          _socialGroup(),
          _section(L10n.salaryGroupTax),
          _taxGroup(),
          _section(L10n.salaryGroupOther),
          _group([
            _yuanField('otherAllowance', L10n.salaryOtherAllowance),
            _yuanField('otherAdd', L10n.salaryOtherAdd),
            _yuanField('otherDeduct', L10n.salaryOtherDeduct),
          ]),
        ] else if (isPiece) ...[
          _section(L10n.salaryGroupPiece),
          _pieceGroup(),
          _section(L10n.salaryGroupSocial),
          _socialGroup(),
          _section(L10n.salaryGroupTax),
          _taxGroup(),
          _section(L10n.salaryGroupOther),
          _group([
            _yuanField('otherAllowance', L10n.salaryOtherAllowance),
            _yuanField('otherAdd', L10n.salaryOtherAdd),
            _yuanField('otherDeduct', L10n.salaryOtherDeduct),
          ]),
        ],
        const SizedBox(height: AppTokens.spaceLg),
        GlassActionButton(
          key: const Key('salary-save-button'),
          variant: GlassActionVariant.primary,
          label: L10n.save,
          icon: const Icon(Icons.check_outlined),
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
    showGlassSnack(context, L10n.salarySaved, icon: Icons.check_circle_outline);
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
        icon: Icons.restore_outlined);
  }
}
