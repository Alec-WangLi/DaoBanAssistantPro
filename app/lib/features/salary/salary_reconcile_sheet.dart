// app/lib/features/salary/salary_reconcile_sheet.dart
//
// 「本月对账」底部弹层（v0.15.9）：输入工资条应发合计或个税 App「本期收入」，
// 实时显示 App 估算应发与差额；差额不为 0 时给三种快捷处理 ——
//   ① 记入本月奖金 / 绩效（`salaryBonusOverrideAfterDiff`，会扣成负数时禁用）；
//   ② 记入补发 / 补扣（`salaryMonthAdjustmentsAfterDiff`）；
//   ③ 只记实际收入不改计算。
// 纯计算全在 `domain/salary_reconcile.dart`；本文件只管界面与返回结果，
// 写 prefs 由调用方（工资页卡片）完成。
import 'package:flutter/material.dart';

import '../../core/app_icons.dart';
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
import '../../domain/salary_reconcile.dart';
import 'salary_widgets.dart' show formatSignedYuan;

/// 对账弹层最后执行的处理。
enum SalaryReconcileAction { bonusOverride, monthAdjust, keepOnly }

/// 对账弹层的返回结果：实际收入（分）+ 选了哪种处理 + 可选的新配置。
class SalaryReconcileResult {
  const SalaryReconcileResult({
    required this.actualCents,
    required this.action,
    this.updatedConfig,
    this.monthAdjustments,
  });

  /// 录入的实际应发 / 本期收入（分，税前）。
  final int actualCents;

  final SalaryReconcileAction action;

  /// 需要写回 `salaryConfig` 的完整新配置（奖金覆盖 / 补发补扣时非空）。
  final SalaryConfig? updatedConfig;

  /// 选了「记入补发 / 补扣」时的新 map（其余情况为 null）。
  final Map<int, int>? monthAdjustments;
}

/// 弹出「本月对账」弹层。返回 null = 取消。
Future<SalaryReconcileResult?> showSalaryReconcileSheet(
  BuildContext context, {
  required int year,
  required int month,
  required SalaryConfig config,
  required int estimatedGrossCents,
  int? initialActualCents,
}) {
  return showGlassSheet<SalaryReconcileResult>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => _SalaryReconcileSheet(
      year: year,
      month: month,
      config: config,
      estimatedGrossCents: estimatedGrossCents,
      initialActualCents: initialActualCents,
    ),
  );
}

class _SalaryReconcileSheet extends StatefulWidget {
  const _SalaryReconcileSheet({
    required this.year,
    required this.month,
    required this.config,
    required this.estimatedGrossCents,
    required this.initialActualCents,
  });

  final int year;
  final int month;
  final SalaryConfig config;
  final int estimatedGrossCents;
  final int? initialActualCents;

  @override
  State<_SalaryReconcileSheet> createState() => _SalaryReconcileSheetState();
}

class _SalaryReconcileSheetState extends State<_SalaryReconcileSheet> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    final c = widget.initialActualCents;
    _ctrl = TextEditingController(text: c == null ? '' : _yuanText(c));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  static String _yuanText(int cents) {
    if (cents % 100 == 0) return (cents ~/ 100).toString();
    return (cents / 100).toStringAsFixed(2);
  }

  /// 空串返回 null；非法 / 负数也返回 null（用 [_invalid] 区分）。
  int? _parseActual() {
    final raw = _ctrl.text.trim();
    if (raw.isEmpty) return null;
    return parseYuanToCents(raw);
  }

  bool get _invalid => _ctrl.text.trim().isNotEmpty && _parseActual() == null;

  int get _monthKey => widget.year * 100 + widget.month;

  void _popKeep(int actual) {
    Navigator.pop(
      context,
      SalaryReconcileResult(
        actualCents: actual,
        action: SalaryReconcileAction.keepOnly,
      ),
    );
  }

  void _applyBonus(int actual, int bonusCents) {
    final next = Map<int, int>.of(widget.config.monthlyBonusOverrides)
      ..[_monthKey] = bonusCents;
    final cfg = widget.config
        .copyWith(monthlyBonusOverrides: Map<int, int>.unmodifiable(next));
    Navigator.pop(
      context,
      SalaryReconcileResult(
        actualCents: actual,
        action: SalaryReconcileAction.bonusOverride,
        updatedConfig: cfg,
      ),
    );
  }

  void _applyAdjust(int actual, Map<int, int> adjustments) {
    final next = Map<int, int>.unmodifiable(adjustments);
    final cfg = widget.config.copyWith(monthAdjustments: next);
    Navigator.pop(
      context,
      SalaryReconcileResult(
        actualCents: actual,
        action: SalaryReconcileAction.monthAdjust,
        updatedConfig: cfg,
        monthAdjustments: next,
      ),
    );
  }

  Widget _amountRow(BuildContext context, String label, String value,
      {Key? valueKey}) {
    final muted = AppTokens.inkMuted(context);
    return Row(
      children: [
        Expanded(
          child: Text(label, style: AppTokens.rowSecondary.copyWith(color: muted)),
        ),
        const SizedBox(width: AppTokens.spaceSm),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              value,
              key: valueKey,
              style: AppTokens.titleStrong
                  .copyWith(fontFeatures: AppTokens.tabularFigures),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final muted = AppTokens.inkMuted(context);
    final error = Theme.of(context).colorScheme.error;
    final actual = _invalid ? null : _parseActual();
    final diff = actual == null
        ? null
        : salaryReconcileDiffCents(
            actualCents: actual,
            estimatedCents: widget.estimatedGrossCents,
          );

    final actions = <Widget>[];
    if (diff != null && diff != 0) {
      final actualCents = actual!;
      final bonus =
          salaryBonusOverrideAfterDiff(widget.config, widget.year, widget.month, diff);
      actions.add(GlassActionButton(
        key: const Key('salary-reconcile-bonus'),
        label: L10n.salaryReconcileActionBonus,
        icon: const Icon(AppIcons.add),
        onPressed: bonus == null ? null : () => _applyBonus(actualCents, bonus),
      ));
      actions.add(const SizedBox(height: AppTokens.spaceXs));
      actions.add(Text(
        bonus == null
            ? L10n.salaryReconcileActionBonusDisabled
            : L10n.salaryReconcileBonusResult(formatYuan(bonus)),
        style: AppTokens.microText
            .copyWith(color: bonus == null ? error : muted),
      ));
      actions.add(const SizedBox(height: AppTokens.spaceMd));

      final adjMap =
          salaryMonthAdjustmentsAfterDiff(widget.config, widget.year, widget.month, diff);
      final adj = adjMap[_monthKey] ?? 0;
      actions.add(GlassActionButton(
        key: const Key('salary-reconcile-adjust'),
        label: L10n.salaryReconcileActionAdjust,
        icon: const Icon(AppIcons.swap),
        onPressed: () => _applyAdjust(actualCents, adjMap),
      ));
      actions.add(const SizedBox(height: AppTokens.spaceXs));
      actions.add(Text(
        L10n.salaryReconcileAdjustResult(formatSignedYuan(adj)),
        style: AppTokens.microText.copyWith(color: muted),
      ));
      actions.add(const SizedBox(height: AppTokens.spaceMd));
      actions.add(GlassActionButton(
        key: const Key('salary-reconcile-keep'),
        label: L10n.salaryReconcileActionKeep,
        onPressed: () => _popKeep(actualCents),
      ));
    } else if (diff != null && diff == 0) {
      actions.add(GlassActionButton(
        key: const Key('salary-reconcile-keep'),
        variant: GlassActionVariant.primary,
        label: L10n.save,
        icon: const Icon(AppIcons.confirm),
        onPressed: () => _popKeep(actual!),
      ));
    } else {
      actions.add(GlassActionButton(
        key: const Key('salary-reconcile-keep'),
        label: L10n.salaryReconcileActionKeep,
        onPressed: null,
      ));
    }

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: GlassSheetPanel(
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GlassSheetHeader(
                title: L10n.salaryReconcileTitle,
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
                      Text(L10n.salaryReconcileHint,
                          style: AppTokens.microText.copyWith(color: muted)),
                      const SizedBox(height: AppTokens.spaceMd),
                      _amountRow(
                        context,
                        L10n.salaryReconcileEstimatedLabel,
                        formatYuan(widget.estimatedGrossCents),
                        valueKey: const Key('salary-reconcile-estimated'),
                      ),
                      const SizedBox(height: AppTokens.spaceMd),
                      GlassField(
                        label: L10n.salaryReconcileActualLabel,
                        child: TextField(
                          key: const Key('salary-reconcile-actual'),
                          controller: _ctrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          textInputAction: TextInputAction.done,
                          style: AppTokens.rowPrimary,
                          onChanged: (_) => setState(() {}),
                          decoration: glassInputDecoration(context).copyWith(
                            prefixText: '¥ ',
                            errorText:
                                _invalid ? L10n.salaryReconcileActualInvalid : null,
                          ),
                        ),
                      ),
                      if (diff != null) ...[
                        const SizedBox(height: AppTokens.spaceMd),
                        _amountRow(
                          context,
                          L10n.salaryReconcileDiffLabel,
                          diff == 0
                              ? L10n.salaryReconcileMatched
                              : L10n.salaryReconcileDiffValue(formatSignedYuan(diff)),
                          valueKey: const Key('salary-reconcile-diff'),
                        ),
                      ],
                      const SizedBox(height: AppTokens.spaceLg),
                      ...actions,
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
