// app/lib/features/salary/salary_settings_sections.dart
//
// `salary_settings_form.dart` 的 part：设置表单的 build 与各分组 / 字段小件、
// 反推时薪弹层的打开逻辑。拆 part 是为了守住 E14 的 800 行。
part of 'salary_settings_form.dart';

extension _SalarySettingsSections on _SalarySettingsFormState {


  Widget _section(String title, {String? hint}) => Padding(
        padding: const EdgeInsets.fromLTRB(AppTokens.spaceXs, AppTokens.spaceLg,
            AppTokens.spaceXs, AppTokens.spaceSm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: AppTokens.titleStrong),
            if (hint != null) ...[
              const SizedBox(height: AppTokens.gapHair),
              Text(hint,
                  style: AppTokens.microText
                      .copyWith(color: AppTokens.inkMuted(context))),
            ],
          ],
        ),
      );

  Widget _switchRow({
    required String keyName,
    required String title,
    String? subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppTokens.labelStrong),
              if (subtitle != null) ...[
                const SizedBox(height: AppTokens.gapHair),
                Text(subtitle,
                    style: AppTokens.microText
                        .copyWith(color: AppTokens.inkMuted(context))),
              ],
            ],
          ),
        ),
        const SizedBox(width: AppTokens.spaceSm),
        GlassSwitch(
          key: Key(keyName),
          value: value,
          onChanged: onChanged,
        ),
      ],
    );
  }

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

  Widget _chipLabel(String text) => Text(text,
      style: AppTokens.labelSecondary
          .copyWith(color: AppTokens.inkMuted(context)));

  Widget _choiceRow<T>(
      List<(T, String)> items, T value, ValueChanged<T> onChanged) {
    final primary = Theme.of(context).colorScheme.primary;
    return Wrap(
      spacing: AppTokens.spaceSm,
      runSpacing: AppTokens.spaceSm,
      children: [
        for (final (v, label) in items)
          GlassChoiceChip(
            label: label,
            color: primary,
            selected: v == value,
            onTap: () => onChanged(v),
          ),
      ],
    );
  }

  Widget _rateRow() {
    // 两行排：窄窗 + 大字号时三列并排会把「Unemployment % / Weekday %」这类
    // 标签挤成省略号（text_fit_guard 320·特大·英 实测）。
    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
                child: _numField('rateWd', L10n.salaryRateWeekday,
                    suffix: '%')),
            const SizedBox(width: AppTokens.spaceSm),
            Expanded(
                child: _numField('rateRest', L10n.salaryRateRest,
                    suffix: '%')),
          ],
        ),
        const SizedBox(height: AppTokens.spaceSm),
        _numField('rateHoliday', L10n.salaryRateHoliday, suffix: '%'),
      ],
    );
  }

  Widget _nightGroup() {
    return _group([
      _chipLabel(L10n.salaryNightModeLabel),
      _choiceRow<NightAllowanceMode>([
        (NightAllowanceMode.perShift, L10n.salaryNightPerShift),
        (NightAllowanceMode.perHour, L10n.salaryNightPerHour),
      ], _cfg.nightMode,
          (v) => _setState(() => _cfg = _cfg.copyWith(nightMode: v))),
      _yuanField(
          'night',
          _cfg.nightMode == NightAllowanceMode.perHour
              ? L10n.salaryNightAmountHour
              : L10n.salaryNightAmountShift),
    ]);
  }

  Widget _overtimeGroup({required bool showBase, bool showDailyBase = false}) {
    return _group([
      if (showDailyBase) ...[
        ..._dailyOtBaseWidgets(),
        const SizedBox(height: AppTokens.spaceSm),
      ],
      if (showBase) ...[
        _chipLabel(L10n.salaryOvertimeBaseLabel),
        _choiceRow<OvertimeBaseMode>([
          (OvertimeBaseMode.basic, L10n.salaryOvertimeBaseBasic),
          (OvertimeBaseMode.basicPlusFixed, L10n.salaryOvertimeBasePlus),
          (OvertimeBaseMode.custom, L10n.salaryOvertimeBaseCustom),
        ], _cfg.overtimeBaseMode,
            (v) => _setState(() => _cfg = _cfg.copyWith(overtimeBaseMode: v))),
        if (_cfg.overtimeBaseMode == OvertimeBaseMode.custom)
          _yuanField('otCustom', L10n.salaryOvertimeBaseCustomLabel),
        const SizedBox(height: AppTokens.spaceSm),
        _switchRow(
          keyName: 'salary-overtime-next-month-switch',
          title: L10n.salaryOvertimeNextMonth,
          subtitle: L10n.salaryOvertimeNextMonthHint,
          value: _cfg.overtimeNextMonth,
          onChanged: (v) =>
              _setState(() => _cfg = _cfg.copyWith(overtimeNextMonth: v)),
        ),
        const SizedBox(height: AppTokens.spaceSm),
      ],
      _chipLabel(L10n.salaryOvertimeRatesLabel),
      _rateRow(),
      const SizedBox(height: AppTokens.spaceSm),
      _chipLabel(L10n.salaryHolidayModeLabel),
      _choiceRow<bool>([
        (false, L10n.salaryHolidayModeExtra),
        (true, L10n.salaryHolidayModeTotal),
      ], _cfg.holidayTotalMode,
          (v) => _setState(() => _cfg = _cfg.copyWith(holidayTotalMode: v))),
    ]);
  }

  Widget _hoursGroup({required bool showComprehensive}) {
    return _group([
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
              child:
                  _numField('dailyStdHours', L10n.salaryDailyStandardLabel, suffix: L10n.salaryUnitHour)),
          const SizedBox(width: AppTokens.spaceSm),
          Expanded(
              child: _numField('monthDays', L10n.salaryMonthPaidDaysLabel, suffix: L10n.salaryUnitDay)),
        ],
      ),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
              child: _numField('breakMin', L10n.salaryBreakMinutesLabel, suffix: L10n.salaryUnitMin)),
          if (showComprehensive) ...[
            const SizedBox(width: AppTokens.spaceSm),
            Expanded(
                child: _numField(
                    'monthStdHours', L10n.salaryMonthlyStandardLabel,
                    suffix: L10n.salaryUnitHour)),
          ],
        ],
      ),
      if (showComprehensive)
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(L10n.salaryComprehensive, style: AppTokens.labelStrong),
                  const SizedBox(height: AppTokens.gapHair),
                  Text(L10n.salaryComprehensiveHint,
                      style: AppTokens.microText
                          .copyWith(color: AppTokens.inkMuted(context))),
                ],
              ),
            ),
            const SizedBox(width: AppTokens.spaceSm),
            GlassSwitch(
              key: const Key('salary-comprehensive-switch'),
              value: _cfg.comprehensive,
              onChanged: (v) =>
                  _setState(() => _cfg = _cfg.copyWith(comprehensive: v)),
            ),
          ],
        ),
      if (showComprehensive && _cfg.comprehensive) ...[
        const SizedBox(height: AppTokens.spaceSm),
        _chipLabel(L10n.salaryMonthlyStandardModeLabel),
        _choiceRow<MonthlyStandardMode>([
          (MonthlyStandardMode.fixed, L10n.salaryMonthlyStandardFixed),
          (
            MonthlyStandardMode.statutoryWorkdays,
            L10n.salaryMonthlyStandardWorkdays
          ),
        ], _cfg.monthlyStandardMode,
            (v) => _setState(() => _cfg = _cfg.copyWith(monthlyStandardMode: v))),
        if (_cfg.monthlyStandardMode == MonthlyStandardMode.statutoryWorkdays) ...[
          const SizedBox(height: AppTokens.gapHair),
          Text(L10n.salaryMonthlyStandardWorkdaysHint,
              style: AppTokens.microText
                  .copyWith(color: AppTokens.inkMuted(context))),
        ],
      ],
    ]);
  }

  Widget _socialGroup() {
    return _group([
      Row(
        children: [
          Expanded(
            child: Text(L10n.salarySocialEnabled, style: AppTokens.labelStrong),
          ),
          const SizedBox(width: AppTokens.spaceSm),
          GlassSwitch(
            key: const Key('salary-social-switch'),
            value: _cfg.socialEnabled,
            onChanged: (v) =>
                _setState(() => _cfg = _cfg.copyWith(socialEnabled: v)),
          ),
        ],
      ),
      if (_cfg.socialEnabled) ...[
        _chipLabel(L10n.salarySocialBaseLabel),
        _choiceRow<SocialBaseMode>([
          (SocialBaseMode.gross, L10n.salarySocialBaseGross),
          (SocialBaseMode.manual, L10n.salarySocialBaseManual),
        ], _cfg.socialBaseMode,
            (v) => _setState(() => _cfg = _cfg.copyWith(socialBaseMode: v))),
        if (_cfg.socialBaseMode == SocialBaseMode.manual)
          _yuanField('socialManual', L10n.salarySocialBaseManualLabel),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
                child: _numField('pension', L10n.salaryPensionLabel,
                    suffix: '%')),
            const SizedBox(width: AppTokens.spaceSm),
            Expanded(
                child: _numField('medical', L10n.salaryMedicalLabel,
                    suffix: '%')),
          ],
        ),
        _numField('unemployment', L10n.salaryUnemploymentLabel, suffix: '%'),
        const SizedBox(height: AppTokens.spaceSm),
        _numField('housing', L10n.salaryHousingFundLabel, suffix: '%'),
        const SizedBox(height: AppTokens.spaceSm),
        _yuanField('socialMin', L10n.salarySocialMinLabel),
        const SizedBox(height: AppTokens.spaceSm),
        _yuanField('socialMax', L10n.salarySocialMaxLabel),
        const SizedBox(height: AppTokens.spaceMd),
      ],
      _yuanField('annuity', L10n.salaryAnnuityLabel),
    ]);
  }

  Widget _taxGroup() {
    return _group([
      Row(
        children: [
          Expanded(
            child: Text(L10n.salaryTaxEnabled, style: AppTokens.labelStrong),
          ),
          const SizedBox(width: AppTokens.spaceSm),
          GlassSwitch(
            key: const Key('salary-tax-switch'),
            value: _cfg.taxEnabled,
            onChanged: (v) =>
                _setState(() => _cfg = _cfg.copyWith(taxEnabled: v)),
          ),
        ],
      ),
      if (_cfg.taxEnabled) ...[
        _yuanField('taxSpecial', L10n.salaryTaxSpecialLabel),
        _yuanField('taxOther', L10n.salaryTaxOtherLabel),
        _yuanField('taxPrior', L10n.salaryTaxPriorLabel),
        Text(L10n.salaryTaxPriorHint,
            style: AppTokens.microText
                .copyWith(color: AppTokens.inkMuted(context))),
      ],
    ]);
  }

  Widget _pieceGroup() {
    final processes =
        ref.watch(pieceProcessesProvider).valueOrNull ?? const <PieceProcess>[];
    final muted = AppTokens.inkMuted(context);
    return GlassTile(
      translucentFill: false,
      padding: const EdgeInsets.all(AppTokens.spaceLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (processes.isEmpty)
            Text(L10n.salaryProcessEmpty,
                style: AppTokens.microText.copyWith(color: muted))
          else
            for (final p in processes)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppTokens.spaceXs),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(p.name, style: AppTokens.rowPrimary),
                          Text(
                            '${formatYuan(p.unitPriceCents)}/${L10n.salaryCsvPieceUnit}',
                            style: AppTokens.microText.copyWith(color: muted),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      key: Key('salary-process-edit-${p.id}'),
                      tooltip: L10n.salaryProcessEdit,
                      iconSize: AppTokens.iconSm,
                      icon: const Icon(AppIcons.edit),
                      onPressed: () => _editProcess(p, processes.length),
                    ),
                    IconButton(
                      key: Key('salary-process-delete-${p.id}'),
                      tooltip: L10n.delete,
                      iconSize: AppTokens.iconSm,
                      icon: const Icon(AppIcons.delete),
                      onPressed: () => _deleteProcess(p),
                    ),
                  ],
                ),
              ),
          const SizedBox(height: AppTokens.spaceSm),
          GlassActionButton(
            key: const Key('salary-process-add'),
            label: L10n.salaryProcessAdd,
            icon: const Icon(AppIcons.add),
            onPressed: () => _editProcess(null, processes.length),
          ),
        ],
      ),
    );
  }

  // ── 字段 ──────────────────────────────────────────────────────────────────

  Widget _textField(String key, TextEditingController ctrl, String label,
      {String? hint, int maxLength = 20}) {
    return GlassField(
      label: label,
      child: TextField(
        key: Key('salary-field-$key'),
        controller: ctrl,
        maxLength: maxLength,
        maxLines: 1,
        style: AppTokens.rowPrimary,
        decoration: glassInputDecoration(context)
            .copyWith(hintText: hint, counterText: ''),
      ),
    );
  }

  Widget _yuanField(String key, String label, {String? suffix}) {
    return GlassField(
      label: label,
      child: TextField(
        key: Key('salary-field-$key'),
        controller: _cents[key],
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textInputAction: TextInputAction.next,
        style: AppTokens.rowPrimary,
        decoration: glassInputDecoration(context)
            .copyWith(prefixText: '¥ ', suffixText: suffix),
      ),
    );
  }

  /// 默认月度奖金：标签写明「每月固定才填」，下面补一句说明（v0.15.9）。
  Widget _bonusField() {
    final muted = AppTokens.inkMuted(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _yuanField('bonus', L10n.salaryDefaultBonusLabel),
        const SizedBox(height: AppTokens.gapIconText),
        Text(L10n.salaryDefaultBonusHint,
            style: AppTokens.microText.copyWith(color: muted)),
      ],
    );
  }

  Widget _numField(String key, String label, {String? suffix}) {
    return GlassField(
      label: label,
      child: TextField(
        key: Key('salary-field-$key'),
        controller: _nums[key],
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textInputAction: TextInputAction.next,
        style: AppTokens.rowPrimary,
        decoration: glassInputDecoration(context).copyWith(suffixText: suffix),
      ),
    );
  }

  // ── 反推时薪 ──────────────────────────────────────────────────────────────

  Future<void> _openReverseSheet() async {
    final draftConfig = _cfg.copyWith(
      mode: SalaryPayMode.monthly,
      basicCents: _parseCents('basic') ?? _cfg.basicCents,
      fixedCents: _parseCents('fixed') ?? _cfg.fixedCents,
      overtimeBaseCustomCents:
          _parseCents('otCustom') ?? _cfg.overtimeBaseCustomCents,
      overtimeWorkdayPercent:
          _parseNumInt('rateWd', min: 0, max: 1000) ??
              _cfg.overtimeWorkdayPercent,
      overtimeRestPercent:
          _parseNumInt('rateRest', min: 0, max: 1000) ??
              _cfg.overtimeRestPercent,
      overtimeHolidayPercent:
          _parseNumInt('rateHoliday', min: 0, max: 1000) ??
              _cfg.overtimeHolidayPercent,
      dailyStandardMinutes:
          ((_parseNum('dailyStdHours') ?? 8) * 60).round().clamp(60, 1440),
    );
    final now = appNow();
    final result = await showSalaryReverseHourlySheet(
      context,
      config: draftConfig,
      month: DateTime(now.year, now.month, 1),
    );
    if (mounted && result != null) {
      _setState(() =>
          _cents['hourly']!.text = (result / 100).toStringAsFixed(2));
    }
  }

  // ── AI 填写助手 / 虚构示例 / 按月补发补扣 ──────────────────────────────────

  Widget _aiHelperGroup() {
    final muted = AppTokens.inkMuted(context);
    return GlassTile(
      translucentFill: false,
      padding: const EdgeInsets.all(AppTokens.spaceLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(L10n.salaryAiSubtitle,
              style: AppTokens.microText.copyWith(color: muted)),
          const SizedBox(height: AppTokens.spaceMd),
          GlassActionButton(
            key: const Key('salary-ai-open'),
            label: L10n.salaryAiOpen,
            icon: const Icon(AppIcons.sparkle),
            onPressed: _openAiAssistant,
          ),
        ],
      ),
    );
  }

  Widget _exampleGroup() {
    final muted = AppTokens.inkMuted(context);
    return GlassTile(
      translucentFill: false,
      padding: const EdgeInsets.all(AppTokens.spaceLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GlassPressable(
            key: const Key('salary-example-toggle'),
            onTap: () => _setState(() => _showExample = !_showExample),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppTokens.spaceXs),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _showExample
                          ? L10n.salaryExampleCollapse
                          : L10n.salaryExampleExpand,
                      style: AppTokens.labelSecondary.copyWith(color: muted),
                    ),
                  ),
                  Icon(
                    _showExample ? AppIcons.expandLess : AppIcons.expandMore,
                    size: AppTokens.iconSm,
                    color: muted,
                  ),
                ],
              ),
            ),
          ),
          if (_showExample) ...[
            const SizedBox(height: AppTokens.spaceSm),
            Text(L10n.salaryExampleSubtitle, style: AppTokens.labelStrong),
            for (final line in L10n.salaryExampleLines) ...[
              const SizedBox(height: AppTokens.spaceSm),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('•',
                      style: AppTokens.microText.copyWith(color: muted)),
                  const SizedBox(width: AppTokens.spaceXs),
                  Expanded(
                    child: Text(line,
                        style: AppTokens.microText.copyWith(color: muted)),
                  ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _monthAdjustGroup() {
    final muted = AppTokens.inkMuted(context);
    final entries = _cfg.monthAdjustments.entries
        .where((e) => e.value != 0)
        .toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    return _group([
      if (entries.isEmpty)
        Text(L10n.salaryMonthAdjustEmpty,
            style: AppTokens.microText.copyWith(color: muted))
      else
        for (final e in entries)
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_monthKeyLabel(e.key),
                        style: AppTokens.rowPrimary),
                    Text(
                      e.value > 0
                          ? '+${formatYuan(e.value)}'
                          : formatYuan(e.value),
                      style: AppTokens.microText.copyWith(color: muted),
                    ),
                  ],
                ),
              ),
              IconButton(
                key: Key('salary-adjust-remove-${_monthKeyLabel(e.key)}'),
                tooltip: L10n.salaryMonthAdjustRemove,
                iconSize: AppTokens.iconSm,
                icon: const Icon(AppIcons.delete),
                onPressed: () => _removeMonthAdjust(e.key),
              ),
            ],
          ),
      GlassActionButton(
        key: const Key('salary-adjust-add'),
        label: L10n.salaryMonthAdjustAdd,
        icon: const Icon(AppIcons.add),
        onPressed: _addMonthAdjust,
      ),
    ]);
  }

  String _monthKeyLabel(int key) =>
      '${key ~/ 100}-${(key % 100).toString().padLeft(2, '0')}';

  Future<void> _openAiAssistant() async {
    final result = await Navigator.of(context).push<SalaryConfig>(
      MaterialPageRoute(
        builder: (_) =>
            SalaryAiAssistantScreen(initialConfig: _formConfigDraft()),
      ),
    );
    if (!mounted || result == null) return;
    _setState(() {
      _disposeControllers();
      _applyConfig(result);
    });
    showGlassSnack(context, L10n.salaryAiApplied,
        icon: AppIcons.success);
  }

  Future<void> _addMonthAdjust() async {
    final now = appNow();
    final picked = await showGlassMonthPicker(context,
        initialMonth: DateTime(now.year, now.month, 1));
    if (!mounted || picked == null) return;
    final key = picked.year * 100 + picked.month;
    final saved = await showGlassDialog<int>(
      context: context,
      builder: (_) => _MonthAdjustDialog(
        monthLabel: _monthKeyLabel(key),
        initialCents: _cfg.monthAdjustments[key] ?? 0,
      ),
    );
    if (!mounted || saved == null) return;
    final next = Map<int, int>.of(_cfg.monthAdjustments);
    if (saved == 0) {
      next.remove(key);
    } else {
      next[key] = saved;
    }
    _setState(() =>
        _cfg = _cfg.copyWith(monthAdjustments: Map<int, int>.unmodifiable(next)));
    showGlassSnack(context, L10n.salaryMonthAdjustSaved,
        icon: AppIcons.success);
  }

  void _removeMonthAdjust(int key) {
    final next = Map<int, int>.of(_cfg.monthAdjustments)..remove(key);
    _setState(() =>
        _cfg = _cfg.copyWith(monthAdjustments: Map<int, int>.unmodifiable(next)));
    showGlassSnack(context, L10n.salaryMonthAdjustSaved,
        icon: AppIcons.success);
  }
}

/// 输入按月补发 / 补扣金额的弹窗：正数补发、负数补扣、0 表示删除该月。
int? _parseSignedYuan(String raw) {
  var t = raw
      .trim()
      .replaceAll(',', '')
      .replaceAll('¥', '')
      .replaceAll('￥', '')
      .replaceAll(' ', '');
  if (t.isEmpty) return null;
  var neg = false;
  if (t.startsWith('-') || t.startsWith('−')) {
    neg = true;
    t = t.substring(1);
  } else if (t.startsWith('+')) {
    t = t.substring(1);
  }
  if (t.isEmpty) return null;
  final c = parseYuanToCents(t);
  if (c == null) return null;
  return neg ? -c : c;
}

class _MonthAdjustDialog extends StatefulWidget {
  const _MonthAdjustDialog({
    required this.monthLabel,
    required this.initialCents,
  });

  final String monthLabel;
  final int initialCents;

  @override
  State<_MonthAdjustDialog> createState() => _MonthAdjustDialogState();
}

class _MonthAdjustDialogState extends State<_MonthAdjustDialog> {
  late final TextEditingController _ctrl;
  String? _error;

  @override
  void initState() {
    super.initState();
    final c = widget.initialCents;
    _ctrl = TextEditingController(
        text: c == 0
            ? ''
            : (c % 100 == 0
                ? (c ~/ 100).toString()
                : (c / 100).toStringAsFixed(2)));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    final c = _parseSignedYuan(_ctrl.text);
    if (c == null) {
      setState(() => _error = L10n.salaryMonthAdjustInvalid);
      return;
    }
    Navigator.pop(context, c);
  }

  @override
  Widget build(BuildContext context) {
    final muted = AppTokens.inkMuted(context);
    return GlassDialog(
      title: L10n.salaryMonthAdjustAddTitle,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.monthLabel, style: AppTokens.labelStrong),
          const SizedBox(height: AppTokens.spaceSm),
          GlassField(
            label: L10n.salaryMonthAdjustAmountLabel,
            child: TextField(
              key: const Key('salary-adjust-amount'),
              controller: _ctrl,
              autofocus: true,
              keyboardType:
                  const TextInputType.numberWithOptions(signed: true, decimal: true),
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              style: AppTokens.rowPrimary,
              decoration: glassInputDecoration(context)
                  .copyWith(prefixText: '¥ ', errorText: _error),
            ),
          ),
          const SizedBox(height: AppTokens.spaceSm),
          Text(L10n.salaryMonthAdjustAmount,
              style: AppTokens.microText.copyWith(color: muted)),
        ],
      ),
      actions: [
        GlassActionButton(
          label: L10n.cancel,
          onPressed: () => Navigator.pop(context),
        ),
        const SizedBox(width: AppTokens.spaceSm),
        GlassActionButton(
          key: const Key('salary-adjust-confirm'),
          variant: GlassActionVariant.primary,
          label: L10n.confirm,
          onPressed: _submit,
        ),
      ],
    );
  }
}
