// app/lib/features/salary/salary_ai_brief_screen.dart
//
// 「填写我的工资资料」页（v0.15.9；v0.15.11 第三组按当前排班 / 统计 / 设置
// 自动带入）：填完点「生成资料」把内存里的 `SalaryAiBrief` 经 `Navigator.pop`
// 交回 AI 填写助手页，由它用 `buildSalaryAiBriefText` 生成固定格式文本并显示摘要。
//
// 第三组「排班与口径」的来源：当前设置页草稿配置（`widget.config`，null 时回落
// 到已保存的 `salaryConfig`）+ 活跃排班链 + 逐日请假/加班记录 + 逐日日期性质
// 覆盖，按所选工资条月份现算（`deriveSalaryBriefAuto`，与工资页同口径）；
// 切换月份会重算月份相关项，「重新带入」按当前 App 重算全部自动项。
//
// 隐私红线：这里所有内容（包括自动带入的排班信息）只在本页 State 的内存里，
// 不落盘、不写 prefs、不联网；离开页面即随 State 销毁。所有输入框都没有缓存或
// 自动保存。
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_icons.dart';
import '../../core/app_sizes.dart';
import '../../core/clock.dart';
import '../../core/design_tokens.dart';
import '../../core/glass/glass.dart';
import '../../core/haptics.dart';
import '../../core/l10n.dart';
import '../../core/widgets/centered_content.dart';
import '../../core/widgets/glass_action_button.dart';
import '../../core/widgets/glass_choice_chip.dart';
import '../../core/widgets/glass_field.dart';
import '../../core/widgets/glass_input.dart';
import '../../core/widgets/glass_pickers.dart';
import '../../core/widgets/glass_pill.dart';
import '../../core/widgets/glass_snackbar.dart';
import '../../core/widgets/glass_value_row.dart';
import '../../data/app_repository.dart';
import '../../domain/salary_ai_brief.dart';
import '../../domain/salary_ai_brief_auto.dart';
import '../../domain/salary_config.dart'
    show
        MonthlyStandardMode,
        SalaryConfig,
        SalaryEmploymentType,
        SalaryIncomeTaxMode,
        YearEndBonusTaxMode,
        parseSalaryConfig;
import '../../domain/salary_model.dart'
    show parseYuanToCents, salaryDayOverridesFromJson;
import '../../state/app_settings.dart';

class SalaryAiBriefScreen extends ConsumerStatefulWidget {
  const SalaryAiBriefScreen({super.key, this.initialBrief, this.config});

  /// 从 AI 页「再编辑」带回来的旧资料（只用于回填控件；仍只存在内存里）。
  final SalaryAiBrief? initialBrief;

  /// 设置页当前表单草稿（可能含未保存修改）；null 时用已保存的 `salaryConfig`。
  final SalaryConfig? config;

  @override
  ConsumerState<SalaryAiBriefScreen> createState() =>
      _SalaryAiBriefScreenState();
}

class _SalaryAiBriefScreenState extends ConsumerState<SalaryAiBriefScreen> {
  int _loadSeq = 0;
  late int _year;
  late int _month;
  late final Map<String, TextEditingController> _ctrl;
  bool? _overtimeNext;
  bool? _comprehensive;
  MonthlyStandardMode? _stdMode;
  SalaryBriefOvertimeBase? _otBase;
  SalaryBriefBonusPattern? _bonusPattern;
  // v0.15.17：随配置自动带入、生成时原样写回（非输入框，换月 / 手改不覆盖）。
  String? _templateId;
  SalaryEmploymentType? _employmentType;
  SalaryIncomeTaxMode? _taxMode;
  YearEndBonusTaxMode? _yearEndTaxMode;

  @override
  void initState() {
    super.initState();
    final b = widget.initialBrief;
    // 默认上一个自然月（锚点 2026-10-15 → 2026 年 9 月）。
    final n = appNow();
    final prev = DateTime(n.year, n.month - 1, 1);
    final hasMonth = b?.year != null && b?.month != null;
    _year = hasMonth ? b!.year! : prev.year;
    _month = hasMonth ? b!.month! : prev.month;
    String yuan(num? v) => v == null ? '' : _plainNum(v);
    String text(int? v) => v?.toString() ?? '';
    _ctrl = {
      'gross': TextEditingController(text: yuan(b?.grossYuan)),
      'net': TextEditingController(text: yuan(b?.netYuan)),
      'incomeTax': TextEditingController(text: yuan(b?.incomeTaxYuan)),
      'items': TextEditingController(text: b?.payslipItems ?? ''),
      'taxIncome': TextEditingController(text: yuan(b?.taxAppIncomeYuan)),
      'special': TextEditingController(
          text: yuan(b?.specialDeductionMonthlyYuan)),
      'taxOther': TextEditingController(text: b?.taxOtherDeductionItems ?? ''),
      'priorTax': TextEditingController(text: yuan(b?.priorWithheldTaxYuan)),
      'pattern': TextEditingController(text: b?.shiftPattern ?? ''),
      'shiftHours': TextEditingController(text: yuan(b?.shiftHours)),
      'breakMin':
          TextEditingController(text: text(b?.breakMinutesPerShift)),
      'workShifts': TextEditingController(text: text(b?.workShifts)),
      'nightShifts': TextEditingController(text: text(b?.nightShifts)),
      'stdHours':
          TextEditingController(text: yuan(b?.monthlyStandardHours)),
      'otCustom':
          TextEditingController(text: yuan(b?.overtimeBaseCustomYuan)),
      'socialBase': TextEditingController(text: yuan(b?.socialBaseYuan)),
      'housingBase': TextEditingController(text: yuan(b?.housingFundBaseYuan)),
      'notes': TextEditingController(text: b?.otherNotes ?? ''),
    };
    _overtimeNext = b?.overtimeNextMonth;
    _comprehensive = b?.comprehensive;
    _stdMode = b?.monthlyStandardMode;
    _otBase = b?.overtimeBase;
    _bonusPattern = b?.bonusPattern;
    _templateId = b?.templateId;
    _employmentType = b?.employmentType;
    _taxMode = b?.taxMode;
    _yearEndTaxMode = b?.yearEndTaxMode;
    // 首次打开（没有旧资料）按当前排班 / 统计 / 设置自动带入第三组；
    // 「再编辑」保留上次的值，不覆盖。
    if (widget.initialBrief == null) {
      _loadAuto(all: true);
    }
  }

  /// 读取当前排班 / 逐日记录 / 设置，让第三组按所选月份重算。
  /// [all] = true 时连配置口径一起覆盖（首次打开 / 重新带入）；
  /// false 只刷新与月份相关的排班方式 / 每班时长 / 班数（切换月份）。
  Future<void> _loadAuto({required bool all}) async {
    final seq = ++_loadSeq;
    final schedules = await ref.read(activeScheduleProvider.future);
    final extras = await ref.read(dayExtrasProvider.future);
    if (!mounted || seq != _loadSeq) return;
    final settings = ref.read(appSettingsProvider);
    final config = widget.config ?? parseSalaryConfig(settings.salaryConfigJson);
    final auto = deriveSalaryBriefAuto(
      config: config,
      month: DateTime(_year, _month, 1),
      chain: schedules?.chain,
      extras: extras,
      dayOverrides:
          salaryDayOverridesFromJson(settings.salaryDayOverridesJson),
    );
    _applyAuto(auto, all: all);
  }

  void _applyAuto(SalaryBriefAuto a, {required bool all}) {
    setState(() {
      _setText('pattern', a.shiftPattern);
      _setNumber('shiftHours', a.shiftHours);
      _setNumber('workShifts', a.workShifts);
      _setNumber('nightShifts', a.nightShifts);
      if (!all) return;
      _setNumber('breakMin', a.breakMinutesPerShift);
      _setNumber('stdHours', a.monthlyStandardHours);
      _setNumber('otCustom', a.overtimeBaseCustomYuan);
      _setNumber('socialBase', a.socialBaseYuan);
      _setNumber('housingBase', a.housingFundBaseYuan);
      _overtimeNext = a.overtimeNextMonth;
      _comprehensive = a.comprehensive;
      _stdMode = a.monthlyStandardMode;
      _otBase = a.overtimeBase;
      _templateId = a.templateId;
      _employmentType = a.employmentType;
      _taxMode = a.taxMode;
      _yearEndTaxMode = a.yearEndTaxMode;
    });
  }

  void _setText(String key, String value) => _ctrl[key]!.text = value;

  void _setNumber(String key, num? value) =>
      _ctrl[key]!.text = value == null ? '' : _plainNum(value);

  Future<void> _reloadAuto() async {
    Haptics.select();
    await _loadAuto(all: true);
  }

  @override
  void dispose() {
    for (final c in _ctrl.values) {
      c.dispose();
    }
    super.dispose();
  }

  /// 数值 → 不带多余小数位的文本（5000.00 → 5000，12.50 → 12.5）。
  static String _plainNum(num v) {
    final d = v.toDouble();
    if (d == d.roundToDouble()) return d.round().toString();
    return d.toString();
  }

  Future<void> _pickMonth() async {
    final picked = await showGlassMonthPicker(context,
        initialMonth: DateTime(_year, _month, 1));
    if (!mounted || picked == null) return;
    setState(() {
      _year = picked.year;
      _month = picked.month;
    });
    Haptics.select();
    await _loadAuto(all: false);
  }

  // ── 解析与校验（空串 = 没填，不算错）──────────────────────────────────────

  double? _yuan(String key, String label, List<String> errors) {
    final raw = _ctrl[key]!.text.trim();
    if (raw.isEmpty) return null;
    final cents = parseYuanToCents(raw);
    if (cents == null) {
      errors.add(L10n.salaryBriefInvalidAmount(label));
      return null;
    }
    return cents / 100;
  }

  int? _count(String key, String label, List<String> errors) {
    final raw = _ctrl[key]!.text.trim();
    if (raw.isEmpty) return null;
    final v = int.tryParse(raw);
    if (v == null || v < 0) {
      errors.add(L10n.salaryBriefInvalidCount(label));
      return null;
    }
    return v;
  }

  double? _decimal(String key, String label, List<String> errors) {
    final raw = _ctrl[key]!.text.trim().replaceAll(',', '');
    if (raw.isEmpty) return null;
    final v = double.tryParse(raw);
    if (v == null || v.isNaN || v.isInfinite || v < 0) {
      errors.add(L10n.salaryBriefInvalidNumber(label));
      return null;
    }
    return v;
  }

  void _submit() {
    final errors = <String>[];
    final gross = _yuan('gross', L10n.salaryBriefFieldGross, errors);
    final net = _yuan('net', L10n.salaryBriefFieldNet, errors);
    final incomeTax =
        _yuan('incomeTax', L10n.salaryBriefFieldIncomeTax, errors);
    final taxIncome =
        _yuan('taxIncome', L10n.salaryBriefFieldTaxIncome, errors);
    final special =
        _yuan('special', L10n.salaryBriefFieldSpecial, errors);
    final priorTax =
        _yuan('priorTax', L10n.salaryBriefFieldPriorTax, errors);
    final shiftHours =
        _decimal('shiftHours', L10n.salaryBriefFieldShiftHours, errors);
    final breakMin =
        _count('breakMin', L10n.salaryBriefFieldBreak, errors);
    final workShifts =
        _count('workShifts', L10n.salaryBriefFieldWorkShifts, errors);
    final nightShifts =
        _count('nightShifts', L10n.salaryBriefFieldNightShifts, errors);
    final stdHours =
        _decimal('stdHours', L10n.salaryBriefFieldStandardHours, errors);
    final otCustom =
        _yuan('otCustom', L10n.salaryBriefFieldOtBaseCustom, errors);
    final socialBase =
        _yuan('socialBase', L10n.salaryBriefFieldSocialBase, errors);
    final housingBase =
        _yuan('housingBase', L10n.salaryBriefFieldHousingBase, errors);

    if (errors.isNotEmpty) {
      showGlassSnack(context, errors.first, icon: AppIcons.error);
      return;
    }
    final brief = SalaryAiBrief(
      year: _year,
      month: _month,
      grossYuan: gross,
      netYuan: net,
      incomeTaxYuan: incomeTax,
      payslipItems: _ctrl['items']!.text,
      taxAppIncomeYuan: taxIncome,
      specialDeductionMonthlyYuan: special,
      taxOtherDeductionItems: _ctrl['taxOther']!.text,
      priorWithheldTaxYuan: priorTax,
      shiftPattern: _ctrl['pattern']!.text,
      shiftHours: shiftHours,
      breakMinutesPerShift: breakMin,
      workShifts: workShifts,
      nightShifts: nightShifts,
      overtimeNextMonth: _overtimeNext,
      comprehensive: _comprehensive,
      monthlyStandardMode: _comprehensive == true ? _stdMode : null,
      monthlyStandardHours: stdHours,
      overtimeBase: _otBase,
      overtimeBaseCustomYuan: otCustom,
      bonusPattern: _bonusPattern,
      socialBaseYuan: socialBase,
      housingFundBaseYuan: housingBase,
      templateId: _templateId,
      employmentType: _employmentType,
      taxMode: _taxMode,
      yearEndTaxMode: _yearEndTaxMode,
      otherNotes: _ctrl['notes']!.text,
    );
    if (brief.isEmpty) {
      showGlassSnack(context, L10n.salaryBriefEmpty, icon: AppIcons.info);
      return;
    }
    Haptics.commit();
    Navigator.of(context).pop(brief);
  }

  // ── 控件小件 ──────────────────────────────────────────────────────────────

  Widget _amountField(String key, String label) => GlassField(
        label: label,
        child: TextField(
          key: Key('salary-brief-$key'),
          controller: _ctrl[key],
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.next,
          style: AppTokens.rowPrimary,
          decoration: glassInputDecoration(context).copyWith(prefixText: '¥ '),
        ),
      );

  Widget _decimalField(String key, String label) => GlassField(
        label: label,
        child: TextField(
          key: Key('salary-brief-$key'),
          controller: _ctrl[key],
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.next,
          style: AppTokens.rowPrimary,
          decoration: glassInputDecoration(context),
        ),
      );

  Widget _countField(String key, String label) => GlassField(
        label: label,
        child: TextField(
          key: Key('salary-brief-$key'),
          controller: _ctrl[key],
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.next,
          style: AppTokens.rowPrimary,
          decoration: glassInputDecoration(context),
        ),
      );

  Widget _textField(String key, String label, {String? hint, int maxLength = 60}) =>
      GlassField(
        label: label,
        child: TextField(
          key: Key('salary-brief-$key'),
          controller: _ctrl[key],
          maxLength: maxLength,
          maxLines: 1,
          textInputAction: TextInputAction.next,
          style: AppTokens.rowPrimary,
          decoration: glassInputDecoration(context)
              .copyWith(hintText: hint, counterText: ''),
        ),
      );

  Widget _multilineField(String key, String label, {String? helper}) {
    final muted = AppTokens.inkMuted(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlassField(
          label: label,
          child: TextField(
            key: Key('salary-brief-$key'),
            controller: _ctrl[key],
            minLines: 3,
            maxLines: 6,
            keyboardType: TextInputType.multiline,
            style: AppTokens.rowPrimary,
            decoration: glassInputDecoration(context),
          ),
        ),
        if (helper != null) ...[
          const SizedBox(height: AppTokens.gapIconText),
          Text(helper, style: AppTokens.microText.copyWith(color: muted)),
        ],
      ],
    );
  }

  Widget _helperText(String text) => Text(text,
      style: AppTokens.microText.copyWith(color: AppTokens.inkMuted(context)));

  Widget _chipRow<T>({
    required String label,
    required List<(T value, String text, String keyName)> items,
    required T? selected,
    required ValueChanged<T?> onChanged,
  }) {
    final primary = Theme.of(context).colorScheme.primary;
    final muted = AppTokens.inkMuted(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: AppTokens.labelSecondary.copyWith(color: muted)),
        const SizedBox(height: AppTokens.spaceXs),
        Wrap(
          spacing: AppTokens.spaceSm,
          runSpacing: AppTokens.spaceSm,
          children: [
            for (final (value, text, keyName) in items)
              GlassChoiceChip(
                key: Key('salary-brief-$keyName'),
                label: text,
                color: primary,
                selected: selected == value,
                // 再点一次已选中的项 = 取消选择（这些口径都是选填）。
                onTap: () => onChanged(selected == value ? null : value),
              ),
          ],
        ),
      ],
    );
  }

  Widget _sectionTitle(String title) => Padding(
        padding: const EdgeInsets.fromLTRB(AppTokens.spaceXs, AppTokens.spaceLg,
            AppTokens.spaceXs, AppTokens.spaceSm),
        child: Text(title, style: AppTokens.titleStrong),
      );

  Widget _group(List<Widget> children) => GlassTile(
        translucentFill: false,
        padding: const EdgeInsets.all(AppTokens.spaceLg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const SizedBox(height: AppTokens.spaceMd),
              children[i],
            ],
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final muted = AppTokens.inkMuted(context);
    return Scaffold(
      appBar: AppBar(
        title: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(L10n.salaryBriefScreenTitle),
        ),
      ),
      body: CenteredContent(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppTokens.spaceLg,
              AppTokens.spaceSm, AppTokens.spaceLg, AppTokens.space3xl),
          children: [
            GlassTile(
              translucentFill: false,
              padding: const EdgeInsets.all(AppTokens.spaceLg),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(AppIcons.lock,
                      size: AppTokens.iconSm, color: muted),
                  const SizedBox(width: AppTokens.spaceXs),
                  Expanded(
                    child: Text(L10n.salaryBriefPrivacy,
                        style: AppTokens.microText.copyWith(color: muted)),
                  ),
                ],
              ),
            ),
            _sectionTitle(L10n.salaryBriefGroupPayslip),
            _group([
              GlassValueRow(
                key: const Key('salary-brief-month'),
                label: L10n.salaryBriefFieldMonth,
                value: L10n.yearMonth(DateTime(_year, _month)),
                onTap: _pickMonth,
              ),
              _amountField('gross', L10n.salaryBriefFieldGross),
              _amountField('net', L10n.salaryBriefFieldNet),
              _amountField('incomeTax', L10n.salaryBriefFieldIncomeTax),
              _multilineField('items', L10n.salaryBriefFieldPayslipItems,
                  helper: L10n.salaryBriefFieldPayslipItemsHint),
            ]),
            _sectionTitle(L10n.salaryBriefGroupTaxApp),
            _group([
              _amountField('taxIncome', L10n.salaryBriefFieldTaxIncome),
              _helperText(L10n.salaryBriefFieldTaxIncomeHint),
              _amountField('special', L10n.salaryBriefFieldSpecial),
              _multilineField('taxOther', L10n.salaryBriefFieldTaxOther,
                  helper: L10n.salaryBriefFieldTaxOtherHint),
              _amountField('priorTax', L10n.salaryBriefFieldPriorTax),
            ]),
            _sectionTitle(L10n.salaryBriefGroupSchedule),
            _group([
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(child: _helperText(L10n.salaryBriefAutoHint)),
                  const SizedBox(width: AppTokens.spaceSm),
                  GlassPill(
                    key: const Key('salary-brief-auto-reload'),
                    height: AppSizes.sizePillCompact,
                    onTap: _reloadAuto,
                    child: Text(
                      L10n.salaryBriefAutoReload,
                      style: AppTokens.labelStrong.copyWith(
                          color: Theme.of(context).colorScheme.primary),
                      maxLines: 1,
                    ),
                  ),
                ],
              ),
              _textField('pattern', L10n.salaryBriefFieldShiftPattern,
                  hint: L10n.salaryBriefFieldShiftPatternHint, maxLength: 120),
              _decimalField('shiftHours', L10n.salaryBriefFieldShiftHours),
              _countField('breakMin', L10n.salaryBriefFieldBreak),
              _helperText(L10n.salaryBriefFieldBreakHint),
              _countField('workShifts', L10n.salaryBriefFieldWorkShifts),
              _countField('nightShifts', L10n.salaryBriefFieldNightShifts),
              _chipRow<bool>(
                label: L10n.salaryBriefFieldOvertimeOwnership,
                items: [
                  (false, L10n.salaryBriefOvertimeCurrent, 'ot-current'),
                  (true, L10n.salaryBriefOvertimePrev, 'ot-prev'),
                ],
                selected: _overtimeNext,
                onChanged: (v) => setState(() => _overtimeNext = v),
              ),
              _chipRow<bool>(
                label: L10n.salaryBriefFieldSystem,
                items: [
                  (false, L10n.salaryBriefSystemStandard, 'system-standard'),
                  (
                    true,
                    L10n.salaryBriefSystemComprehensive,
                    'system-comprehensive'
                  ),
                ],
                selected: _comprehensive,
                onChanged: (v) => setState(() => _comprehensive = v),
              ),
              if (_comprehensive == true) ...[
                _chipRow<MonthlyStandardMode>(
                  label: L10n.salaryBriefFieldStandardMode,
                  items: [
                    (
                      MonthlyStandardMode.statutoryWorkdays,
                      L10n.salaryBriefStandardStatutory,
                      'std-workdays'
                    ),
                    (
                      MonthlyStandardMode.fixed,
                      L10n.salaryBriefStandardFixedPlain,
                      'std-fixed'
                    ),
                  ],
                  selected: _stdMode,
                  onChanged: (v) => setState(() => _stdMode = v),
                ),
                if (_stdMode == MonthlyStandardMode.fixed)
                  _decimalField('stdHours', L10n.salaryBriefFieldStandardHours),
              ],
              _chipRow<SalaryBriefOvertimeBase>(
                label: L10n.salaryBriefOvertimeBase,
                items: [
                  (
                    SalaryBriefOvertimeBase.basic,
                    L10n.salaryBriefOtBaseBasic,
                    'otbase-basic'
                  ),
                  (
                    SalaryBriefOvertimeBase.basicPlusFixed,
                    L10n.salaryBriefOtBasePlus,
                    'otbase-plus'
                  ),
                  (
                    SalaryBriefOvertimeBase.custom,
                    L10n.salaryBriefOtBaseCustomPlain,
                    'otbase-custom'
                  ),
                  (
                    SalaryBriefOvertimeBase.unsure,
                    L10n.salaryBriefOtBaseUnsure,
                    'otbase-unsure'
                  ),
                ],
                selected: _otBase,
                onChanged: (v) => setState(() => _otBase = v),
              ),
              if (_otBase == SalaryBriefOvertimeBase.custom)
                _amountField('otCustom', L10n.salaryBriefFieldOtBaseCustom),
              _chipRow<SalaryBriefBonusPattern>(
                label: L10n.salaryBriefBonusPattern,
                items: [
                  (
                    SalaryBriefBonusPattern.fixedMonthly,
                    L10n.salaryBriefBonusFixed,
                    'bonus-fixed'
                  ),
                  (
                    SalaryBriefBonusPattern.variableMonthly,
                    L10n.salaryBriefBonusVariable,
                    'bonus-variable'
                  ),
                  (
                    SalaryBriefBonusPattern.oneOffThisMonth,
                    L10n.salaryBriefBonusOneOff,
                    'bonus-oneoff'
                  ),
                  (
                    SalaryBriefBonusPattern.unsure,
                    L10n.salaryBriefBonusUnsure,
                    'bonus-unsure'
                  ),
                ],
                selected: _bonusPattern,
                onChanged: (v) => setState(() => _bonusPattern = v),
              ),
              _amountField('socialBase', L10n.salaryBriefFieldSocialBase),
              _amountField('housingBase', L10n.salaryBriefFieldHousingBase),
              _helperText(L10n.salaryBriefFieldHousingBaseHint),
              _multilineField('notes', L10n.salaryBriefFieldNotes),
            ]),
            const SizedBox(height: AppTokens.spaceLg),
            GlassActionButton(
              key: const Key('salary-brief-submit'),
              variant: GlassActionVariant.primary,
              label: L10n.salaryBriefSubmit,
              icon: const Icon(AppIcons.brief),
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}
