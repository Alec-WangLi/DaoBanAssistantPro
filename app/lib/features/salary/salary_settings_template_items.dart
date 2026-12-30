// app/lib/features/salary/salary_settings_template_items.dart
//
// `salary_settings_form.dart` 的 part：模板布局的自定义加减项、高级折叠与
// 自定义项录入弹窗（2026-12-24，批次 2）。与 `salary_settings_template.dart`
// 拆开是为了守住 E14 的 800 行。
part of 'salary_settings_form.dart';

extension _SalaryTemplateItemSections on _SalarySettingsFormState {
  /// 日薪制的加班基数选择（2026-12-30）：按日薪（默认）/ 自定义（元/天）。
  /// 模板布局的加班分组与旧表单日薪分支共用。
  List<Widget> _dailyOtBaseWidgets() {
    final primary = Theme.of(context).colorScheme.primary;
    return [
      _chipLabel(L10n.salaryOvertimeBaseLabel),
      Wrap(
        spacing: AppTokens.spaceSm,
        runSpacing: AppTokens.spaceSm,
        children: [
          for (final (v, label, keyName) in [
            (
              DailyOvertimeBaseMode.dailyRate,
              L10n.salaryDailyOtBaseByDaily,
              'salary-daily-ot-base-daily'
            ),
            (
              DailyOvertimeBaseMode.custom,
              L10n.salaryDailyOtBaseCustom,
              'salary-daily-ot-base-custom'
            ),
          ])
            GlassChoiceChip(
              key: Key(keyName),
              label: label,
              color: primary,
              selected: _cfg.dailyOvertimeBaseMode == v,
              onTap: () => _setState(
                  () => _cfg = _cfg.copyWith(dailyOvertimeBaseMode: v)),
            ),
        ],
      ),
      if (_cfg.dailyOvertimeBaseMode == DailyOvertimeBaseMode.custom)
        _yuanField('dailyOtBase', L10n.salaryDailyOtBaseCustomLabel),
      Text(L10n.salaryDailyOtBaseHint,
          style: AppTokens.microText.copyWith(color: AppTokens.inkMuted(context))),
    ];
  }

  // ── 自定义加 / 减项 ────────────────────────────────────────────────────────

  Widget _customItemsGroup({required bool add}) {
    final muted = AppTokens.inkMuted(context);
    final items = add ? _cfg.customAddItems : _cfg.customDeductItems;
    final prefix = add ? 'salary-custom-add' : 'salary-custom-deduct';
    return GlassTile(
      key: Key('$prefix-card'),
      translucentFill: false,
      padding: const EdgeInsets.all(AppTokens.spaceLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (items.isEmpty)
            Text(L10n.salaryCustomEmpty,
                style: AppTokens.microText.copyWith(color: muted))
          else
            for (final item in items)
              Row(
                key: Key('$prefix-row-${item.id}'),
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.label, style: AppTokens.rowPrimary),
                        const SizedBox(height: AppTokens.gapHair),
                        Text(formatYuan(item.amountCents),
                            style: AppTokens.microText
                                .copyWith(color: muted)),
                      ],
                    ),
                  ),
                  IconButton(
                    key: Key('$prefix-edit-${item.id}'),
                    tooltip: L10n.salaryCustomEdit,
                    iconSize: AppTokens.iconSm,
                    icon: const Icon(AppIcons.edit),
                    onPressed: () =>
                        _editCustomItem(add: add, existing: item),
                  ),
                  IconButton(
                    key: Key('$prefix-del-${item.id}'),
                    tooltip: L10n.delete,
                    iconSize: AppTokens.iconSm,
                    icon: const Icon(AppIcons.delete),
                    onPressed: () => _deleteCustomItem(add: add, id: item.id),
                  ),
                ],
              ),
          const SizedBox(height: AppTokens.spaceSm),
          GlassActionButton(
            key: Key('$prefix-add'),
            label: add
                ? L10n.salaryCustomAddButton
                : L10n.salaryCustomDeductButton,
            icon: const Icon(AppIcons.add),
            onPressed: () => _editCustomItem(add: add),
          ),
        ],
      ),
    );
  }

  String _nextCustomItemId(Iterable<SalaryCustomItem> items) {
    final used = <String>{for (final e in items) e.id};
    var n = 1;
    while (used.contains('c$n')) {
      n++;
    }
    return 'c$n';
  }

  Future<void> _editCustomItem({
    required bool add,
    SalaryCustomItem? existing,
    String? presetLabel,
  }) async {
    final list = add ? _cfg.customAddItems : _cfg.customDeductItems;
    // 领域层最多保留 30 条，超过会被静默丢弃 —— 这里先拦下并给出提示。
    if (existing == null && list.length >= kMaxSalaryCustomItems) {
      showGlassSnack(context, L10n.salaryCustomMaxItems(kMaxSalaryCustomItems),
          icon: AppIcons.info);
      return;
    }
    final title = existing != null
        ? (add ? L10n.salaryCustomAddEditTitle : L10n.salaryCustomDeductEditTitle)
        : (add ? L10n.salaryCustomAddNewTitle : L10n.salaryCustomDeductNewTitle);
    final result = await showGlassDialog<({String label, int cents})>(
      context: context,
      builder: (_) => _CustomItemDialog(
        title: title,
        initialLabel: existing?.label ?? presetLabel ?? '',
        initialCents: existing?.amountCents ?? 0,
      ),
    );
    if (!mounted || result == null) return;
    final item = SalaryCustomItem(
      id: existing?.id ?? _nextCustomItemId(list),
      label: result.label,
      amountCents: result.cents,
    );
    final next = <SalaryCustomItem>[
      for (final e in list)
        if (e.id != item.id) e,
      item,
    ];
    final nextShown = List<String>.of(_cfg.shownItems);
    final itemId = add ? 'customAdd' : 'customDeduct';
    if (nextShown.isNotEmpty && !nextShown.contains(itemId)) {
      nextShown.add(itemId);
    }
    final ordered = <String>[
      for (final k in kSalaryItemIds)
        if (nextShown.contains(k)) k,
    ];
    _setState(() {
      _cfg = add
          ? _cfg.copyWith(customAddItems: next, shownItems: ordered)
          : _cfg.copyWith(customDeductItems: next, shownItems: ordered);
    });
  }

  void _deleteCustomItem({required bool add, required String id}) {
    final next = <SalaryCustomItem>[
      for (final e in (add ? _cfg.customAddItems : _cfg.customDeductItems))
        if (e.id != id) e,
    ];
    _setState(() {
      _cfg = add
          ? _cfg.copyWith(customAddItems: next)
          : _cfg.copyWith(customDeductItems: next);
    });
  }

  // ── 高级折叠（默认收起）──────────────────────────────────────────────────

  Widget _advancedGroup(BuildContext context) {
    final muted = AppTokens.inkMuted(context);
    final isMonthly = _mode == SalaryPayMode.monthly;
    return GlassTile(
      key: const Key('salary-advanced-card'),
      translucentFill: false,
      padding: const EdgeInsets.all(AppTokens.spaceLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GlassPressable(
            key: const Key('salary-advanced-toggle'),
            onTap: () => _setState(() => _showAdvanced = !_showAdvanced),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppTokens.spaceXs),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _showAdvanced
                          ? L10n.salaryAdvancedCollapse
                          : L10n.salaryAdvancedExpand,
                      style: AppTokens.labelSecondary.copyWith(color: muted),
                    ),
                  ),
                  Icon(
                    _showAdvanced ? AppIcons.expandLess : AppIcons.expandMore,
                    size: AppTokens.iconSm,
                    color: muted,
                  ),
                ],
              ),
            ),
          ),
          if (_showAdvanced) ...[
            const SizedBox(height: AppTokens.spaceSm),
            if (_itemShown('leave')) ...[
              _chipLabel(L10n.salaryGroupLeave),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                      child: _numField('leaveAnnual', L10n.salaryLeaveAnnual,
                          suffix: '%')),
                  const SizedBox(width: AppTokens.spaceSm),
                  Expanded(
                      child: _numField('leavePersonal',
                          L10n.salaryLeavePersonal,
                          suffix: '%')),
                ],
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                      child: _numField('leaveSick', L10n.salaryLeaveSick,
                          suffix: '%')),
                  const SizedBox(width: AppTokens.spaceSm),
                  Expanded(
                      child: _numField('leaveOther', L10n.salaryLeaveOther,
                          suffix: '%')),
                ],
              ),
              Text(L10n.salaryLeaveCompHint,
                  style: AppTokens.microText.copyWith(color: muted)),
              const SizedBox(height: AppTokens.spaceMd),
            ],
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                    child: _numField('dailyStdHours',
                        L10n.salaryDailyStandardLabel,
                        suffix: L10n.salaryUnitHour)),
                const SizedBox(width: AppTokens.spaceSm),
                Expanded(
                    child: _numField('monthDays',
                        L10n.salaryMonthPaidDaysLabel,
                        suffix: L10n.salaryUnitDay)),
              ],
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                    child: _numField('breakMin',
                        L10n.salaryBreakMinutesLabel,
                        suffix: L10n.salaryUnitMin)),
              ],
            ),
            if (_itemShown('hours') && _cfg.comprehensive) ...[
              const SizedBox(height: AppTokens.spaceSm),
              _numField('monthStdHours', L10n.salaryMonthlyStandardLabel,
                  suffix: L10n.salaryUnitHour),
              const SizedBox(height: AppTokens.spaceSm),
              _chipLabel(L10n.salaryMonthlyStandardModeLabel),
              _choiceRow<MonthlyStandardMode>([
                (MonthlyStandardMode.fixed, L10n.salaryMonthlyStandardFixed),
                (
                  MonthlyStandardMode.statutoryWorkdays,
                  L10n.salaryMonthlyStandardWorkdays
                ),
              ], _cfg.monthlyStandardMode,
                  (v) => _setState(
                      () => _cfg = _cfg.copyWith(monthlyStandardMode: v))),
              if (_cfg.monthlyStandardMode ==
                  MonthlyStandardMode.statutoryWorkdays) ...[
                const SizedBox(height: AppTokens.gapHair),
                Text(L10n.salaryMonthlyStandardWorkdaysHint,
                    style: AppTokens.microText.copyWith(color: muted)),
              ],
            ],
            if (isMonthly) ...[
              const SizedBox(height: AppTokens.spaceSm),
              _switchRow(
                keyName: 'salary-overtime-next-month-switch',
                title: L10n.salaryOvertimeNextMonth,
                subtitle: L10n.salaryOvertimeNextMonthHint,
                value: _cfg.overtimeNextMonth,
                onChanged: (v) => _setState(
                    () => _cfg = _cfg.copyWith(overtimeNextMonth: v)),
              ),
              const SizedBox(height: AppTokens.spaceSm),
              _chipLabel(L10n.salaryHolidayModeLabel),
              _choiceRow<bool>([
                (false, L10n.salaryHolidayModeExtra),
                (true, L10n.salaryHolidayModeTotal),
              ], _cfg.holidayTotalMode,
                  (v) => _setState(
                      () => _cfg = _cfg.copyWith(holidayTotalMode: v))),
            ],
            // 与旧设置页一致：社保 / 个税开关关掉时不渲染基数上下限、年金与
            // 专项附加等字段，避免「看得见却拦不住保存」或「看不见却报错」。
            if (_itemShown('social') && _cfg.socialEnabled) ...[
              const SizedBox(height: AppTokens.spaceSm),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                      child: _yuanField('socialMin', L10n.salarySocialMinLabel)),
                  const SizedBox(width: AppTokens.spaceSm),
                  Expanded(
                      child: _yuanField('socialMax', L10n.salarySocialMaxLabel)),
                ],
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                      child: _yuanField(
                          'housingMin', L10n.salaryHousingBaseMinLabel)),
                  const SizedBox(width: AppTokens.spaceSm),
                  Expanded(
                      child: _yuanField(
                          'housingMax', L10n.salaryHousingBaseMaxLabel)),
                ],
              ),
              _yuanField('annuity', L10n.salaryAnnuityLabel),
            ],
            if (_itemShown('tax') && _cfg.taxEnabled) ...[
              const SizedBox(height: AppTokens.spaceSm),
              _yuanField('taxSpecial', L10n.salaryTaxSpecialLabel),
              _yuanField('taxOther', L10n.salaryTaxOtherLabel),
              _yuanField('taxPrior', L10n.salaryTaxPriorLabel),
              Text(L10n.salaryTaxPriorHint,
                  style: AppTokens.microText.copyWith(color: muted)),
            ],
            const SizedBox(height: AppTokens.spaceSm),
            _chipLabel(L10n.salaryWidgetGroup),
            _numField('payday', L10n.salaryPaydayLabel),
            Text(L10n.salaryPaydayHint,
                style: AppTokens.microText.copyWith(color: muted)),
            const SizedBox(height: AppTokens.spaceSm),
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
            const SizedBox(height: AppTokens.spaceSm),
            _yuanField('otherAdd', L10n.salaryOtherAdd),
            const SizedBox(height: AppTokens.spaceSm),
            _yuanField('otherDeduct', L10n.salaryOtherDeduct),
          ],
        ],
      ),
    );
  }
}

/// 自定义加 / 减项录入弹窗：名称 + 每月金额；校验失败留在弹窗内提示。
class _CustomItemDialog extends StatefulWidget {
  const _CustomItemDialog({
    required this.title,
    required this.initialLabel,
    required this.initialCents,
  });

  final String title;
  final String initialLabel;
  final int initialCents;

  @override
  State<_CustomItemDialog> createState() => _CustomItemDialogState();
}

class _CustomItemDialogState extends State<_CustomItemDialog> {
  late final TextEditingController _labelCtrl;
  late final TextEditingController _amountCtrl;
  String? _error;

  @override
  void initState() {
    super.initState();
    _labelCtrl = TextEditingController(text: widget.initialLabel);
    final c = widget.initialCents;
    _amountCtrl = TextEditingController(
        text: c > 0 ? (c % 100 == 0 ? (c ~/ 100).toString() : (c / 100).toStringAsFixed(2)) : '');
  }

  @override
  void dispose() {
    _labelCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    var label = _labelCtrl.text.trim();
    if (label.isEmpty) {
      setState(() => _error = L10n.salaryCustomNameRequired);
      return;
    }
    if (label.characters.length > kMaxSalaryCustomItemLabelChars) {
      // 按字素簇截断（与领域层同一口径），别劈开代理对。
      label = label.characters.take(kMaxSalaryCustomItemLabelChars).toString();
    }
    final cents = parseYuanToCents(_amountCtrl.text);
    if (cents == null || cents <= 0) {
      setState(() => _error = L10n.salaryCustomAmountInvalid);
      return;
    }
    final clamped = cents > kMaxSalaryCustomItemCents
        ? kMaxSalaryCustomItemCents
        : cents;
    Navigator.pop(context, (label: label, cents: clamped));
  }

  @override
  Widget build(BuildContext context) {
    return GlassDialog(
      title: widget.title,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GlassField(
            label: L10n.salaryCustomNameLabel,
            child: TextField(
              key: const Key('salary-custom-name'),
              controller: _labelCtrl,
              maxLength: kMaxSalaryCustomItemLabelChars,
              maxLines: 1,
              style: AppTokens.rowPrimary,
              decoration: glassInputDecoration(context).copyWith(counterText: ''),
            ),
          ),
          const SizedBox(height: AppTokens.spaceSm),
          GlassField(
            label: L10n.salaryCustomAmountLabel,
            child: TextField(
              key: const Key('salary-custom-amount'),
              controller: _amountCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              style: AppTokens.rowPrimary,
              decoration: glassInputDecoration(context)
                  .copyWith(prefixText: '¥ ', errorText: _error),
            ),
          ),
        ],
      ),
      actions: [
        GlassActionButton(
          label: L10n.cancel,
          onPressed: () => Navigator.pop(context),
        ),
        const SizedBox(width: AppTokens.spaceSm),
        GlassActionButton(
          key: const Key('salary-custom-confirm'),
          variant: GlassActionVariant.primary,
          label: L10n.confirm,
          onPressed: _submit,
        ),
      ],
    );
  }
}
