// app/lib/features/salary/salary_settings_sections.dart
//
// `salary_settings_form.dart` 的 part：设置表单的 build 与各分组 / 字段小件、
// 反推时薪弹层的打开逻辑。拆 part 是为了守住 E14 的 800 行。
part of 'salary_settings_form.dart';

extension _SalarySettingsSections on _SalarySettingsFormState {


  Widget _section(String title) => Padding(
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

  Widget _overtimeGroup({required bool showBase}) {
    return _group([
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
      ],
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
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () => _editProcess(p, processes.length),
                    ),
                    IconButton(
                      key: Key('salary-process-delete-${p.id}'),
                      tooltip: L10n.delete,
                      iconSize: AppTokens.iconSm,
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _deleteProcess(p),
                    ),
                  ],
                ),
              ),
          const SizedBox(height: AppTokens.spaceSm),
          GlassActionButton(
            key: const Key('salary-process-add'),
            label: L10n.salaryProcessAdd,
            icon: const Icon(Icons.add_outlined),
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
          _parseNumInt('rateWd', min: 1, max: 1000) ??
              _cfg.overtimeWorkdayPercent,
      overtimeRestPercent:
          _parseNumInt('rateRest', min: 1, max: 1000) ??
              _cfg.overtimeRestPercent,
      overtimeHolidayPercent:
          _parseNumInt('rateHoliday', min: 1, max: 1000) ??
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
}
