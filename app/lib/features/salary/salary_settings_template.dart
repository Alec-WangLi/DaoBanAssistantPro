// app/lib/features/salary/salary_settings_template.dart
//
// `salary_settings_form.dart` 的 part：工资通用模板的模板化设置布局（2026-12-24，
// 批次 2 Task 2.2）。拆 part 是为了守住 E14 的 800 行。
//
// 布局规则：
//   · `templateId == ''`（旧配置）走 `salary_settings_form.dart` 里的老布局，
//     这里只多一张「用模板快速设置」入口卡；
//   · `templateId != ''` 走模板布局：顶部模板卡 + 核心字段常显 + 勾项卡（未勾选
//     分区不渲染、不清值）+ 常见项快加 + 自定义加减项 + 高级折叠；
//   · 表单状态仍在 `_SalarySettingsFormState`（`_cfg` / `_cents` / `_nums`），
//     part 是 extension，不能直接 `setState`，一律经 `_setState`（D 条既有坑）。
part of 'salary_settings_form.dart';

extension _SalaryTemplateSections on _SalarySettingsFormState {
  /// 旧配置入口卡 + 模板布局的「更换模板」都走同一份向导；取消不改配置。
  Future<void> _openTemplateWizard() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => SalaryTemplateWizardScreen(
          initialConfig: _formConfigDraft(),
        ),
      ),
    );
    if (!mounted || saved != true) return;
    // 向导已写 prefs：关掉设置页回到工资页，由 provider 重新读配置。
    widget.onSaved();
  }

  Widget _templateEntryCard(BuildContext context) {
    final muted = AppTokens.inkMuted(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTokens.spaceLg),
      child: GlassTile(
        key: const Key('salary-template-entry'),
        translucentFill: false,
        padding: const EdgeInsets.all(AppTokens.spaceLg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(L10n.salaryTemplateEntryTitle, style: AppTokens.labelStrong),
            const SizedBox(height: AppTokens.gapHair),
            Text(L10n.salaryTemplateEntryHint,
                style: AppTokens.microText.copyWith(color: muted)),
            const SizedBox(height: AppTokens.spaceMd),
            GlassActionButton(
              key: const Key('salary-settings-template-start'),
              label: L10n.salaryTemplateEntryAction,
              icon: const Icon(AppIcons.sparkle),
              onPressed: _openTemplateWizard,
            ),
          ],
        ),
      ),
    );
  }

  // ── 模板布局本体 ──────────────────────────────────────────────────────────

  List<Widget> _templateBody(BuildContext context) => [
        _templateTopCard(context),
        _section(L10n.salaryModeTitle),
        _templateCoreGroup(),
        _section(L10n.salaryAiTitle),
        _aiHelperGroup(),
        _section(L10n.salaryExampleTitle),
        _exampleGroup(),
        _itemsCard(context),
        _quickAddCard(context),
        ..._templateItemSections(context),
        _section(L10n.salaryAdvancedTitle),
        _advancedGroup(context),
      ];

  Widget _templateTopCard(BuildContext context) {
    final muted = AppTokens.inkMuted(context);
    final primary = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTokens.spaceSm),
      child: GlassTile(
        key: const Key('salary-template-card'),
        translucentFill: false,
        padding: const EdgeInsets.all(AppTokens.spaceLg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(L10n.salaryTemplateCurrent,
                style: AppTokens.labelSecondary.copyWith(color: muted)),
            const SizedBox(height: AppTokens.gapHair),
            Row(
              children: [
                Expanded(
                  child: Text(L10n.salaryTemplateName(_cfg.templateId),
                      style: AppTokens.titleStrong.copyWith(color: primary)),
                ),
                const SizedBox(width: AppTokens.spaceSm),
              ],
            ),
            const SizedBox(height: AppTokens.gapHair),
            Text(L10n.salaryTemplateDesc(_cfg.templateId),
                style: AppTokens.microText.copyWith(color: muted)),
            const SizedBox(height: AppTokens.spaceMd),
            GlassActionButton(
              key: const Key('salary-template-change'),
              label: L10n.salaryTemplateChange,
              icon: const Icon(AppIcons.swap),
              onPressed: _openTemplateWizard,
            ),
          ],
        ),
      ),
    );
  }

  Widget _keyedChoiceRow<T>(
    List<(T, String, String)> items,
    T value,
    ValueChanged<T> onChanged,
  ) {
    final primary = Theme.of(context).colorScheme.primary;
    return Wrap(
      spacing: AppTokens.spaceSm,
      runSpacing: AppTokens.spaceSm,
      children: [
        for (final (v, label, keyName) in items)
          GlassChoiceChip(
            key: Key(keyName),
            label: label,
            color: primary,
            selected: v == value,
            onTap: () => onChanged(v),
          ),
      ],
    );
  }

  Widget _templateCoreGroup() {
    final muted = AppTokens.inkMuted(context);
    final isMonthly = _mode == SalaryPayMode.monthly;
    final isHourly = _mode == SalaryPayMode.hourly;
    final isDaily = _mode == SalaryPayMode.daily;
    return GlassTile(
      translucentFill: false,
      padding: const EdgeInsets.all(AppTokens.spaceLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: AppTokens.spaceSm,
            runSpacing: AppTokens.spaceSm,
            children: [
              for (final m in SalaryPayMode.values)
                GlassChoiceChip(
                  key: Key('salary-mode-${m.name}'),
                  label: _modeLabel(m),
                  color: Theme.of(context).colorScheme.primary,
                  selected: _mode == m,
                  onTap: () => _setState(() => _mode = m),
                ),
            ],
          ),
          const SizedBox(height: AppTokens.spaceSm),
          Text(_modeHint(_mode),
              style: AppTokens.microText.copyWith(color: muted)),
          const SizedBox(height: AppTokens.spaceLg),
          _textField('name', _nameCtrl, L10n.salaryNameLabel,
              hint: L10n.salaryNameHint, maxLength: 20),
          if (isMonthly) ...[
            const SizedBox(height: AppTokens.spaceMd),
            _yuanField('basic', L10n.salaryBasicSalary),
            const SizedBox(height: AppTokens.spaceMd),
            _chipLabel(L10n.salaryOvertimeBaseLabel),
            _keyedChoiceRow<OvertimeBaseMode>([
              (
                OvertimeBaseMode.basic,
                L10n.salaryOvertimeBaseBasic,
                'salary-ot-base-basic'
              ),
              (
                OvertimeBaseMode.basicPlusFixed,
                L10n.salaryOvertimeBasePlus,
                'salary-ot-base-plus'
              ),
              (
                OvertimeBaseMode.custom,
                L10n.salaryOvertimeBaseCustom,
                'salary-ot-base-custom'
              ),
            ], _cfg.overtimeBaseMode,
                (v) => _setState(
                    () => _cfg = _cfg.copyWith(overtimeBaseMode: v))),
            if (_cfg.overtimeBaseMode == OvertimeBaseMode.custom) ...[
              const SizedBox(height: AppTokens.spaceSm),
              _yuanField('otCustom', L10n.salaryOvertimeBaseCustomLabel),
            ],
          ],
          if (isHourly) ...[
            const SizedBox(height: AppTokens.spaceMd),
            _yuanField('hourly', L10n.salaryHourlyRateLabel),
            const SizedBox(height: AppTokens.gapIconText),
            Text(L10n.salaryHourlyRateHint,
                style: AppTokens.microText.copyWith(color: muted)),
            const SizedBox(height: AppTokens.spaceSm),
            GlassActionButton(
              key: const Key('salary-reverse-open'),
              label: L10n.salaryReverseTitle,
              icon: const Icon(AppIcons.calculate),
              onPressed: _openReverseSheet,
            ),
          ],
          if (isDaily) ...[
            const SizedBox(height: AppTokens.spaceMd),
            _yuanField('daily', L10n.salaryDailyRateLabel),
            const SizedBox(height: AppTokens.gapIconText),
            Text(L10n.salaryDailyRateHint,
                style: AppTokens.microText.copyWith(color: muted)),
            const SizedBox(height: AppTokens.spaceMd),
            ..._dailyOtBaseWidgets(),
          ],
          if (_mode == SalaryPayMode.piece) ...[
            const SizedBox(height: AppTokens.spaceMd),
            _pieceGroup(),
          ],
        ],
      ),
    );
  }

  bool _itemShown(String id) =>
      _cfg.shownItems.isEmpty || _cfg.shownItems.contains(id);

  Widget _itemsCard(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.only(top: AppTokens.spaceLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _section(L10n.salaryItemsTitle, hint: L10n.salaryItemsHint),
          GlassTile(
            key: const Key('salary-items-card'),
            translucentFill: false,
            padding: const EdgeInsets.all(AppTokens.spaceLg),
            child: Wrap(
              spacing: AppTokens.spaceSm,
              runSpacing: AppTokens.spaceSm,
              children: [
                for (final id in kSalaryItemIds)
                  GlassChoiceChip(
                    key: Key('salary-item-$id'),
                    label: L10n.salaryItemLabel(id),
                    color: primary,
                    selected: _itemShown(id),
                    onTap: () => _toggleItem(id),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _toggleItem(String id) {
    final current = _cfg.shownItems.isEmpty
        ? List<String>.of(kSalaryItemIds)
        : List<String>.of(_cfg.shownItems);
    if (current.contains(id)) {
      if (current.length <= 1) {
        showGlassSnack(context, L10n.salaryItemsKeepOne,
            icon: AppIcons.info);
        return;
      }
      current.remove(id);
    } else {
      current.add(id);
    }
    final ordered = <String>[
      for (final k in kSalaryItemIds)
        if (current.contains(k)) k,
    ];
    _setState(() => _cfg = _cfg.copyWith(shownItems: ordered));
  }

  // ── 常见项快加（8 个虚构常用名称，点一下进自定义加项录入）────────────────

  List<(String, String, String)> get _quickAddItems => [
        ('position', L10n.salaryQuickPosition, 'salary-quick-position'),
        ('seniority', L10n.salaryQuickSeniority, 'salary-quick-seniority'),
        ('attendance', L10n.salaryQuickAttendance, 'salary-quick-attendance'),
        ('meal', L10n.salaryQuickMeal, 'salary-quick-meal'),
        ('transport', L10n.salaryQuickTransport, 'salary-quick-transport'),
        ('heat', L10n.salaryQuickHeat, 'salary-quick-heat'),
        ('middle', L10n.salaryQuickMiddle, 'salary-quick-middle'),
        ('nurse', L10n.salaryQuickNurse, 'salary-quick-nurse'),
      ];

  Widget _quickAddCard(BuildContext context) {
    final muted = AppTokens.inkMuted(context);
    final primary = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.only(top: AppTokens.spaceLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _section(L10n.salaryQuickAddTitle, hint: L10n.salaryQuickAddHint),
          GlassTile(
            key: const Key('salary-quick-add-card'),
            translucentFill: false,
            padding: const EdgeInsets.all(AppTokens.spaceLg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: AppTokens.spaceSm,
                  runSpacing: AppTokens.spaceSm,
                  children: [
                    for (final (_, label, keyName) in _quickAddItems)
                      GlassChoiceChip(
                        key: Key(keyName),
                        label: label,
                        color: primary,
                        selected: false,
                        onTap: () => _editCustomItem(
                            add: true, presetLabel: label),
                      ),
                  ],
                ),
                const SizedBox(height: AppTokens.gapHair),
                Text(L10n.salaryCustomAddHint,
                    style: AppTokens.microText.copyWith(color: muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── 按勾项渲染的分区（未勾选不渲染、不清值）────────────────────────────────

  List<Widget> _templateItemSections(BuildContext context) {
    final out = <Widget>[];
    final incomeFields = <Widget>[];
    if (_itemShown('fixed')) {
      incomeFields.add(_yuanField('fixed', L10n.salaryFixedAllowance));
    }
    if (_itemShown('bonus')) {
      if (incomeFields.isNotEmpty) {
        incomeFields.add(const SizedBox(height: AppTokens.spaceMd));
      }
      incomeFields.add(_bonusField());
    }
    if (_itemShown('allowance')) {
      if (incomeFields.isNotEmpty) {
        incomeFields.add(const SizedBox(height: AppTokens.spaceMd));
      }
      incomeFields
          .add(_yuanField('otherAllowance', L10n.salaryOtherAllowance));
    }
    if (incomeFields.isNotEmpty) {
      out
        ..add(_section(L10n.salaryGroupFixedPay,
            hint: L10n.salaryHintIncome))
        ..add(_group(incomeFields));
    }
    if (_itemShown('night')) {
      out
        ..add(_section(L10n.salaryGroupNight, hint: L10n.salaryHintNight))
        ..add(_nightGroup());
    }
    if (_itemShown('overtime')) {
      out
        ..add(_section(L10n.salaryGroupOvertime,
            hint: L10n.salaryHintOvertime))
        ..add(_group([
          _chipLabel(L10n.salaryOvertimeRatesLabel),
          _rateRow(),
        ]));
    }
    if (_itemShown('hours')) {
      out
        ..add(_section(L10n.salaryGroupHours, hint: L10n.salaryHintHours))
        ..add(_templateHoursGroup());
    }
    if (_itemShown('social')) {
      out
        ..add(_section(L10n.salaryGroupSocial, hint: L10n.salaryHintSocial))
        ..add(_templateSocialGroup());
    }
    if (_itemShown('tax')) {
      out
        ..add(_section(L10n.salaryGroupTax, hint: L10n.salaryHintTax))
        ..add(_templateTaxGroup());
    }
    if (_itemShown('customAdd')) {
      out
        ..add(_section(L10n.salaryCustomAddTitle,
            hint: L10n.salaryCustomAddHint))
        ..add(_customItemsGroup(add: true));
    }
    if (_itemShown('customDeduct')) {
      out
        ..add(_section(L10n.salaryCustomDeductTitle,
            hint: L10n.salaryCustomDeductHint))
        ..add(_customItemsGroup(add: false));
    }
    if (_itemShown('monthAdjust')) {
      out
        ..add(_section(L10n.salaryMonthAdjustTitle,
            hint: L10n.salaryHintMonthAdjust))
        ..add(_monthAdjustGroup());
    }
    return out;
  }

  Widget _templateHoursGroup() {
    final muted = AppTokens.inkMuted(context);
    return _group([
      Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(L10n.salaryComprehensive,
                    style: AppTokens.labelStrong),
                const SizedBox(height: AppTokens.gapHair),
                Text(L10n.salaryWizardComprehensiveHint,
                    style: AppTokens.microText.copyWith(color: muted)),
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
      Text(L10n.salaryComprehensiveHint,
          style: AppTokens.microText.copyWith(color: muted)),
    ]);
  }

  Widget _templateSocialGroup() {
    return _group([
      Row(
        children: [
          Expanded(
            child: Text(L10n.salarySocialEnabled,
                style: AppTokens.labelStrong),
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
        _yuanField('housingManual', L10n.salaryHousingBaseManualLabel),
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
        _numField('housing', L10n.salaryHousingFundLabel, suffix: '%'),
      ],
    ]);
  }

  Widget _templateTaxGroup() {
    final muted = AppTokens.inkMuted(context);
    return _group([
      Row(
        children: [
          Expanded(
            child: Text(L10n.salaryTaxEnabled,
                style: AppTokens.labelStrong),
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
        _chipLabel(L10n.salaryTaxModeLabel),
        _keyedChoiceRow<SalaryIncomeTaxMode>([
          (
            SalaryIncomeTaxMode.wage,
            L10n.salaryTaxModeWage,
            'salary-tax-mode-wage'
          ),
          (
            SalaryIncomeTaxMode.labor,
            L10n.salaryTaxModeLabor,
            'salary-tax-mode-labor'
          ),
        ], _cfg.taxMode,
            (v) => _setState(() => _cfg = _cfg.copyWith(taxMode: v))),
        if (_cfg.taxMode == SalaryIncomeTaxMode.labor) ...[
          const SizedBox(height: AppTokens.gapHair),
          Text(L10n.salaryTaxModeLaborHint,
              style: AppTokens.microText.copyWith(color: muted)),
        ],
        const SizedBox(height: AppTokens.spaceSm),
        _chipLabel(L10n.salaryYearEndTaxLabel),
        _keyedChoiceRow<YearEndBonusTaxMode>([
          (
            YearEndBonusTaxMode.combined,
            L10n.salaryYearEndTaxCombined,
            'salary-year-end-tax-combined'
          ),
          (
            YearEndBonusTaxMode.separate,
            L10n.salaryYearEndTaxSeparate,
            'salary-year-end-tax-separate'
          ),
        ], _cfg.yearEndTaxMode,
            (v) => _setState(() => _cfg = _cfg.copyWith(yearEndTaxMode: v))),
        const SizedBox(height: AppTokens.gapHair),
        Text(L10n.salaryYearEndTaxHint,
            style: AppTokens.microText.copyWith(color: muted)),
      ],
    ]);
  }

  /// 模板布局下某个输入框当前是否可见 / 生效：隐藏字段（未勾项 / 高级折叠收起 /
  /// 当前计薪方式不用）保存时跳过校验并回退旧值 —— 避免在看不见的地方报错。
  /// 旧配置（`templateId == ''`）一律按可见处理，保持原有校验不变。
  bool _fieldVisibleInTemplate(String key) {
    if (_cfg.templateId.isEmpty) return true;
    bool item(String id) =>
        _cfg.shownItems.isEmpty || _cfg.shownItems.contains(id);
    switch (key) {
      case 'basic':
        return _mode == SalaryPayMode.monthly;
      case 'hourly':
        return _mode == SalaryPayMode.hourly;
      case 'daily':
        return _mode == SalaryPayMode.daily;
      case 'fixed':
        return item('fixed');
      case 'bonus':
        return item('bonus');
      case 'otherAllowance':
        return item('allowance');
      case 'night':
        return item('night');
      case 'otCustom':
        return _mode == SalaryPayMode.monthly &&
            _cfg.overtimeBaseMode == OvertimeBaseMode.custom;
      case 'dailyOtBase':
        // 日薪加班基数输入框在核心字段区（日薪模式 + 自定义），不受勾项控制；
        // 与月薪 otCustom 一样放在核心区而不是勾项分区。
        return _mode == SalaryPayMode.daily &&
            _cfg.dailyOvertimeBaseMode == DailyOvertimeBaseMode.custom;
      case 'rateWd':
      case 'rateRest':
      case 'rateHoliday':
        return item('overtime');
      case 'dailyStdHours':
      case 'monthDays':
      case 'breakMin':
      case 'otherAdd':
      case 'otherDeduct':
      case 'payday':
        return _showAdvanced;
      case 'monthStdHours':
        return _showAdvanced && item('hours') && _cfg.comprehensive;
      case 'leaveAnnual':
      case 'leavePersonal':
      case 'leaveSick':
      case 'leaveOther':
        return _showAdvanced && item('leave');
      case 'socialManual':
        return item('social') &&
            _cfg.socialEnabled &&
            _cfg.socialBaseMode == SocialBaseMode.manual;
      case 'housingManual':
      case 'pension':
      case 'medical':
      case 'unemployment':
      case 'housing':
        return item('social') && _cfg.socialEnabled;
      case 'socialMin':
      case 'socialMax':
      case 'housingMin':
      case 'housingMax':
      case 'annuity':
        return _showAdvanced && item('social') && _cfg.socialEnabled;
      case 'taxSpecial':
      case 'taxOther':
      case 'taxPrior':
        return _showAdvanced && item('tax') && _cfg.taxEnabled;
      default:
        return true;
    }
  }

}
