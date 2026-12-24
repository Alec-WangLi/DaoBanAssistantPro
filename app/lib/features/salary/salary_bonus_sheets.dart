// app/lib/features/salary/salary_bonus_sheets.dart
//
// 月 / 年视图上的三个小额编辑弹层（v0.15.9）：
//   · 本月奖金 / 绩效覆盖（`monthlyBonusOverrides`）：填非负金额，可恢复默认；
//   · 本月年终奖（`yearEndBonuses`）：填非负金额，0 或「清零」= 删掉该月键；
//   · 个税 App 全年收入（`salaryAnnualActuals`）：选填，可清除。
// 都只返回新的配置 / 结果，写 prefs 由调用方完成；全部走 `showGlassSheet` +
// `GlassSheetPanel`（把手只有外壳那一处）。
import 'package:flutter/material.dart';

import '../../core/design_tokens.dart';
import '../../core/l10n.dart';
import '../../core/widgets/glass_action_button.dart';
import '../../core/widgets/glass_dialog.dart';
import '../../core/widgets/glass_field.dart';
import '../../core/widgets/glass_input.dart';
import '../../core/widgets/glass_sheet_header.dart';
import '../../core/widgets/glass_sheet_panel.dart';
import '../../domain/salary_config.dart';
import '../../domain/salary_model.dart' show formatYuan, parseYuanToCents;

String _yuanText(int cents) {
  if (cents % 100 == 0) return (cents ~/ 100).toString();
  return (cents / 100).toStringAsFixed(2);
}

/// 弹出「本月奖金 / 绩效」覆盖编辑弹层。返回新配置；null = 取消。
Future<SalaryConfig?> showSalaryBonusOverrideSheet(
  BuildContext context, {
  required int year,
  required int month,
  required SalaryConfig config,
}) {
  return showGlassSheet<SalaryConfig>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _SalaryBonusOverrideSheet(
      year: year,
      month: month,
      config: config,
    ),
  );
}

class _SalaryBonusOverrideSheet extends StatefulWidget {
  const _SalaryBonusOverrideSheet({
    required this.year,
    required this.month,
    required this.config,
  });

  final int year;
  final int month;
  final SalaryConfig config;

  @override
  State<_SalaryBonusOverrideSheet> createState() =>
      _SalaryBonusOverrideSheetState();
}

class _SalaryBonusOverrideSheetState extends State<_SalaryBonusOverrideSheet> {
  late final TextEditingController _ctrl;
  String? _error;

  int get _monthKey => widget.year * 100 + widget.month;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(
      text: _yuanText(
          widget.config.effectiveBonusCentsForMonth(widget.year, widget.month)),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    final raw = _ctrl.text.trim();
    final cents = raw.isEmpty ? null : parseYuanToCents(raw);
    if (cents == null) {
      setState(() => _error = L10n.salaryBonusOverrideInvalid);
      return;
    }
    final next = Map<int, int>.of(widget.config.monthlyBonusOverrides)
      ..[_monthKey] = cents;
    Navigator.pop(
      context,
      widget.config
          .copyWith(monthlyBonusOverrides: Map<int, int>.unmodifiable(next)),
    );
  }

  void _restoreDefault() {
    final next = Map<int, int>.of(widget.config.monthlyBonusOverrides)
      ..remove(_monthKey);
    Navigator.pop(
      context,
      widget.config
          .copyWith(monthlyBonusOverrides: Map<int, int>.unmodifiable(next)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final muted = AppTokens.inkMuted(context);
    final hasOverride = widget.config.monthlyBonusOverrideFor(
            widget.year, widget.month) !=
        null;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: GlassSheetPanel(
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GlassSheetHeader(
                title: L10n.salaryMonthlyBonusTitle,
                subtitle: L10n.yearMonth(DateTime(widget.year, widget.month)),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(AppTokens.spaceLg,
                      AppTokens.spaceSm, AppTokens.spaceLg, AppTokens.spaceLg),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(L10n.salaryBonusOverrideSheetHint,
                          style: AppTokens.microText.copyWith(color: muted)),
                      const SizedBox(height: AppTokens.spaceXs),
                      Text(
                        L10n.salaryBonusDefaultSheetHint(
                            formatYuan(widget.config.bonusCents)),
                        style: AppTokens.microText.copyWith(color: muted),
                      ),
                      const SizedBox(height: AppTokens.spaceMd),
                      GlassField(
                        label: L10n.salaryBonusOverrideAmountLabel,
                        child: TextField(
                          key: const Key('salary-bonus-override-amount'),
                          controller: _ctrl,
                          autofocus: true,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          textInputAction: TextInputAction.done,
                          onChanged: (_) {
                            if (_error != null) setState(() => _error = null);
                          },
                          onSubmitted: (_) => _submit(),
                          style: AppTokens.rowPrimary,
                          decoration: glassInputDecoration(context)
                              .copyWith(prefixText: '¥ ', errorText: _error),
                        ),
                      ),
                      const SizedBox(height: AppTokens.spaceLg),
                      Wrap(
                        alignment: WrapAlignment.end,
                        spacing: AppTokens.spaceSm,
                        runSpacing: AppTokens.spaceSm,
                        children: [
                          if (hasOverride)
                            GlassActionButton(
                              key: const Key('salary-bonus-override-reset'),
                              variant: GlassActionVariant.danger,
                              label: L10n.salaryBonusRestoreDefault,
                              onPressed: _restoreDefault,
                            ),
                          GlassActionButton(
                            key: const Key('salary-bonus-override-save'),
                            variant: GlassActionVariant.primary,
                            label: L10n.save,
                            onPressed: _submit,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 弹出「本月年终奖」弹层。返回新配置；null = 取消。
Future<SalaryConfig?> showSalaryYearEndBonusSheet(
  BuildContext context, {
  required int year,
  required int month,
  required SalaryConfig config,
}) {
  return showGlassSheet<SalaryConfig>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _SalaryYearEndBonusSheet(
      year: year,
      month: month,
      config: config,
    ),
  );
}

class _SalaryYearEndBonusSheet extends StatefulWidget {
  const _SalaryYearEndBonusSheet({
    required this.year,
    required this.month,
    required this.config,
  });

  final int year;
  final int month;
  final SalaryConfig config;

  @override
  State<_SalaryYearEndBonusSheet> createState() =>
      _SalaryYearEndBonusSheetState();
}

class _SalaryYearEndBonusSheetState extends State<_SalaryYearEndBonusSheet> {
  late final TextEditingController _ctrl;
  String? _error;

  int get _monthKey => widget.year * 100 + widget.month;

  /// 提示按当前配置选：没开个税不估算个税；开了个税时随「年终奖计税」口径
  /// （并入综合所得保留原提示、单独计税写明已按单独计税）。
  String get _hint {
    final cfg = widget.config;
    if (!cfg.taxEnabled) return L10n.salaryYearEndSheetHintNoTax;
    return cfg.yearEndTaxMode == YearEndBonusTaxMode.separate
        ? L10n.salaryYearEndSheetHintSeparate
        : L10n.salaryYearEndSheetHint;
  }

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(
        text: _yuanText(widget.config.yearEndBonusForMonth(
            widget.year, widget.month)));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _popWith(int cents) {
    final next = Map<int, int>.of(widget.config.yearEndBonuses);
    if (cents == 0) {
      next.remove(_monthKey);
    } else {
      next[_monthKey] = cents;
    }
    Navigator.pop(
      context,
      widget.config.copyWith(yearEndBonuses: Map<int, int>.unmodifiable(next)),
    );
  }

  void _submit() {
    final raw = _ctrl.text.trim();
    final cents = raw.isEmpty ? null : parseYuanToCents(raw);
    if (cents == null) {
      setState(() => _error = L10n.salaryYearEndInvalid);
      return;
    }
    _popWith(cents);
  }

  @override
  Widget build(BuildContext context) {
    final muted = AppTokens.inkMuted(context);
    final hasValue =
        widget.config.yearEndBonusForMonth(widget.year, widget.month) != 0;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: GlassSheetPanel(
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GlassSheetHeader(
                title: L10n.salaryYearEndBonusTitle,
                subtitle: L10n.yearMonth(DateTime(widget.year, widget.month)),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(AppTokens.spaceLg,
                      AppTokens.spaceSm, AppTokens.spaceLg, AppTokens.spaceLg),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(_hint,
                          style: AppTokens.microText.copyWith(color: muted)),
                      const SizedBox(height: AppTokens.spaceMd),
                      GlassField(
                        label: L10n.salaryYearEndAmountLabel,
                        child: TextField(
                          key: const Key('salary-year-end-amount'),
                          controller: _ctrl,
                          autofocus: true,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          textInputAction: TextInputAction.done,
                          onChanged: (_) {
                            if (_error != null) setState(() => _error = null);
                          },
                          onSubmitted: (_) => _submit(),
                          style: AppTokens.rowPrimary,
                          decoration: glassInputDecoration(context)
                              .copyWith(prefixText: '¥ ', errorText: _error),
                        ),
                      ),
                      const SizedBox(height: AppTokens.spaceLg),
                      Wrap(
                        alignment: WrapAlignment.end,
                        spacing: AppTokens.spaceSm,
                        runSpacing: AppTokens.spaceSm,
                        children: [
                          if (hasValue)
                            GlassActionButton(
                              key: const Key('salary-year-end-clear'),
                              variant: GlassActionVariant.danger,
                              label: L10n.salaryYearEndClear,
                              onPressed: () => _popWith(0),
                            ),
                          GlassActionButton(
                            key: const Key('salary-year-end-save'),
                            variant: GlassActionVariant.primary,
                            label: L10n.save,
                            onPressed: _submit,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 全年收入弹层的结果：录入了 [cents]，或 [cleared] = 清除该年记录。
class SalaryAnnualIncomeResult {
  const SalaryAnnualIncomeResult.set(this.cents) : cleared = false;
  const SalaryAnnualIncomeResult.clear()
      : cents = null,
        cleared = true;

  final int? cents;
  final bool cleared;
}

/// 弹出「个税 App 全年收入」弹层。返回录入结果；null = 取消。
Future<SalaryAnnualIncomeResult?> showSalaryAnnualIncomeSheet(
  BuildContext context, {
  required int year,
  int? initialCents,
}) {
  return showGlassSheet<SalaryAnnualIncomeResult>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _SalaryAnnualIncomeSheet(
      year: year,
      initialCents: initialCents,
    ),
  );
}

class _SalaryAnnualIncomeSheet extends StatefulWidget {
  const _SalaryAnnualIncomeSheet({
    required this.year,
    required this.initialCents,
  });

  final int year;
  final int? initialCents;

  @override
  State<_SalaryAnnualIncomeSheet> createState() =>
      _SalaryAnnualIncomeSheetState();
}

class _SalaryAnnualIncomeSheetState extends State<_SalaryAnnualIncomeSheet> {
  late final TextEditingController _ctrl;
  String? _error;

  @override
  void initState() {
    super.initState();
    final c = widget.initialCents;
    _ctrl = TextEditingController(text: c == null ? '' : _yuanText(c));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    final raw = _ctrl.text.trim();
    final cents = raw.isEmpty ? null : parseYuanToCents(raw);
    if (cents == null) {
      setState(() => _error = L10n.salaryYearIncomeInvalid);
      return;
    }
    Navigator.pop(context, SalaryAnnualIncomeResult.set(cents));
  }

  @override
  Widget build(BuildContext context) {
    final muted = AppTokens.inkMuted(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: GlassSheetPanel(
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GlassSheetHeader(
                title: L10n.salaryYearIncomeTitle,
                subtitle: L10n.statsYearLabel(widget.year),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(AppTokens.spaceLg,
                      AppTokens.spaceSm, AppTokens.spaceLg, AppTokens.spaceLg),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(L10n.salaryYearIncomeHint,
                          style: AppTokens.microText.copyWith(color: muted)),
                      const SizedBox(height: AppTokens.spaceMd),
                      GlassField(
                        label: L10n.salaryYearIncomeLabel,
                        child: TextField(
                          key: const Key('salary-year-income-amount'),
                          controller: _ctrl,
                          autofocus: true,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          textInputAction: TextInputAction.done,
                          onChanged: (_) {
                            if (_error != null) setState(() => _error = null);
                          },
                          onSubmitted: (_) => _submit(),
                          style: AppTokens.rowPrimary,
                          decoration: glassInputDecoration(context)
                              .copyWith(prefixText: '¥ ', errorText: _error),
                        ),
                      ),
                      const SizedBox(height: AppTokens.spaceLg),
                      Wrap(
                        alignment: WrapAlignment.end,
                        spacing: AppTokens.spaceSm,
                        runSpacing: AppTokens.spaceSm,
                        children: [
                          if (widget.initialCents != null)
                            GlassActionButton(
                              key: const Key('salary-year-income-clear'),
                              variant: GlassActionVariant.danger,
                              label: L10n.clear,
                              onPressed: () => Navigator.pop(
                                  context,
                                  const SalaryAnnualIncomeResult.clear()),
                            ),
                          GlassActionButton(
                            key: const Key('salary-year-income-save'),
                            variant: GlassActionVariant.primary,
                            label: L10n.save,
                            onPressed: _submit,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
