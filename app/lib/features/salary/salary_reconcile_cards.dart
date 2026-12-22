// app/lib/features/salary/salary_reconcile_cards.dart
//
// 工资页的两张对账卡片（v0.15.9）：
//   · 月视图「本月变动与对账」：本月奖金 / 绩效覆盖、年终奖、发薪后对账；
//   · 年视图「年度对账」：全年应发、已录 / 未录月份、差额、个税 App 全年收入。
// 都是 ConsumerWidget：自己读 prefs（月度 / 年度实际收入）并在弹层返回后写回
// `salaryConfig` / `salaryMonthlyActuals` / `salaryAnnualActuals`，让
// `salary_screen.dart` 只多一行调用、守住 E14 的 800 行。
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design_tokens.dart';
import '../../core/glass/glass.dart';
import '../../core/l10n.dart';
import '../../core/widgets/glass_snackbar.dart';
import '../../core/widgets/glass_value_row.dart';
import '../../domain/salary_calc.dart';
import '../../domain/salary_config.dart';
import '../../domain/salary_reconcile.dart';
import '../../state/app_settings.dart';
import '../stats/stats_section_header.dart';
import 'salary_bonus_sheets.dart';
import 'salary_reconcile_sheet.dart';
import 'salary_widgets.dart' show formatSignedYuan;

/// 月视图「本月变动与对账」卡：只影响当月，写回 `salaryConfig` prefs。
class SalaryMonthlyChangesCard extends ConsumerWidget {
  const SalaryMonthlyChangesCard({
    super.key,
    required this.year,
    required this.month,
    required this.config,
    required this.estimatedGrossCents,
  });

  final int year;
  final int month;
  final SalaryConfig config;

  /// App 估算的当月应发（分）—— 对账差额 = 实际 − 它。
  final int estimatedGrossCents;

  Future<void> _editBonus(BuildContext context, WidgetRef ref) async {
    final notifier = ref.read(appSettingsProvider.notifier);
    final res = await showSalaryBonusOverrideSheet(
      context,
      year: year,
      month: month,
      config: config,
    );
    if (res == null) return;
    await notifier.setSalaryConfigJson(jsonEncode(res.toJson()));
    if (!context.mounted) return;
    showGlassSnack(context, L10n.salarySaved,
        icon: Icons.check_circle_outline);
  }

  Future<void> _editYearEnd(BuildContext context, WidgetRef ref) async {
    final notifier = ref.read(appSettingsProvider.notifier);
    final res = await showSalaryYearEndBonusSheet(
      context,
      year: year,
      month: month,
      config: config,
    );
    if (res == null) return;
    await notifier.setSalaryConfigJson(jsonEncode(res.toJson()));
    if (!context.mounted) return;
    showGlassSnack(context, L10n.salarySaved,
        icon: Icons.check_circle_outline);
  }

  Future<void> _openReconcile(
      BuildContext context, WidgetRef ref, int? actual) async {
    final notifier = ref.read(appSettingsProvider.notifier);
    final settings = ref.read(appSettingsProvider);
    final res = await showSalaryReconcileSheet(
      context,
      year: year,
      month: month,
      config: config,
      estimatedGrossCents: estimatedGrossCents,
      initialActualCents: actual,
    );
    if (res == null) return;
    // 先保存实际收入，再按所选处理写回配置（奖金覆盖 / 补发补扣）。
    final current =
        salaryMonthlyActualsFromJson(settings.salaryMonthlyActualsJson);
    final next = Map<int, int>.of(current)..[year * 100 + month] = res.actualCents;
    await notifier.setSalaryMonthlyActualsJson(salaryMonthlyActualsToJson(next));
    if (res.updatedConfig != null) {
      await notifier
          .setSalaryConfigJson(jsonEncode(res.updatedConfig!.toJson()));
    }
    if (!context.mounted) return;
    showGlassSnack(context, L10n.salaryReconcileSaved,
        icon: Icons.check_circle_outline);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final primary = Theme.of(context).colorScheme.primary;
    final muted = AppTokens.inkMuted(context);
    final actuals = salaryMonthlyActualsFromJson(
        ref.watch(appSettingsProvider.select((s) => s.salaryMonthlyActualsJson)));
    final actual = actuals[year * 100 + month];
    final effectiveBonus = config.effectiveBonusCentsForMonth(year, month);
    final hasOverride = config.monthlyBonusOverrideFor(year, month) != null;
    final yearEnd = config.yearEndBonusForMonth(year, month);
    final diff = salaryMonthReconcileDiff(
        actualCents: actual, estimatedCents: estimatedGrossCents);

    final bonusText = hasOverride
        ? L10n.salaryBonusOverrideValue(formatYuan(effectiveBonus))
        : formatYuan(effectiveBonus);
    final String reconcileText;
    if (actual == null) {
      reconcileText = L10n.salaryReconcileNotRecorded;
    } else if (diff == 0) {
      reconcileText = L10n.salaryReconcileMatched;
    } else {
      reconcileText = L10n.salaryReconcileDiffValue(formatSignedYuan(diff!));
    }

    return GlassTile(
      padding: const EdgeInsets.all(AppTokens.spaceLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StatsSectionHeader(
            icon: Icons.fact_check_outlined,
            title: L10n.salaryMonthlyChangesTitle,
            iconColor: primary,
          ),
          const SizedBox(height: AppTokens.spaceXs),
          GlassValueRow(
            key: const Key('salary-month-bonus-row'),
            label: L10n.salaryCardMonthlyBonus,
            value: bonusText,
            onTap: () => _editBonus(context, ref),
          ),
          if (hasOverride)
            Padding(
              padding: const EdgeInsets.only(bottom: AppTokens.spaceXs),
              child: Text(
                L10n.salaryBonusDefaultHint(formatYuan(config.bonusCents)),
                style: AppTokens.microText.copyWith(color: muted),
              ),
            ),
          GlassValueRow(
            key: const Key('salary-year-end-row'),
            label: L10n.salaryCardYearEndBonus,
            value: formatYuan(yearEnd),
            onTap: () => _editYearEnd(context, ref),
          ),
          if (config.taxEnabled)
            Padding(
              padding: const EdgeInsets.only(bottom: AppTokens.spaceXs),
              child: Text(
                L10n.salaryWarnYearEndBonusTax,
                key: const Key('salary-year-end-tax-hint'),
                style: AppTokens.microText.copyWith(color: muted),
              ),
            ),
          GlassValueRow(
            key: const Key('salary-reconcile-row'),
            label: L10n.salaryReconcileRowLabel,
            value: reconcileText,
            mutedValue: actual == null,
            onTap: () => _openReconcile(context, ref, actual),
          ),
          if (actual != null)
            Padding(
              padding: const EdgeInsets.only(bottom: AppTokens.spaceXs),
              child: Text(
                L10n.salaryReconcileActualDetail(
                  formatYuan(actual),
                  formatYuan(estimatedGrossCents),
                ),
                style: AppTokens.microText.copyWith(color: muted),
              ),
            ),
        ],
      ),
    );
  }
}

/// 年视图「年度对账」卡：用 `salaryAnnualReconcile` 纯函数汇总 12 个月。
class SalaryYearReconcileCard extends ConsumerWidget {
  const SalaryYearReconcileCard({
    super.key,
    required this.year,
    required this.months,
  });

  final int year;

  /// 1..12 月的估算结果（年视图本来就逐月算了一遍）。
  final List<SalaryResult> months;

  Future<void> _editAnnual(
      BuildContext context, WidgetRef ref, int? annualIncome) async {
    final notifier = ref.read(appSettingsProvider.notifier);
    final settings = ref.read(appSettingsProvider);
    final res = await showSalaryAnnualIncomeSheet(
      context,
      year: year,
      initialCents: annualIncome,
    );
    if (res == null) return;
    final current =
        salaryAnnualActualsFromJson(settings.salaryAnnualActualsJson);
    final next = Map<int, int>.of(current);
    if (res.cleared) {
      next.remove(year);
    } else {
      next[year] = res.cents!;
    }
    await notifier.setSalaryAnnualActualsJson(salaryAnnualActualsToJson(next));
    if (!context.mounted) return;
    showGlassSnack(
      context,
      res.cleared ? L10n.salaryYearIncomeCleared : L10n.salaryYearIncomeSaved,
      icon: Icons.check_circle_outline,
    );
  }

  Widget _statRow(BuildContext context, String label, String value,
      {Key? key}) {
    final muted = AppTokens.inkMuted(context);
    return Row(
      key: key,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(label,
              style: AppTokens.rowSecondary.copyWith(color: muted)),
        ),
        const SizedBox(width: AppTokens.spaceSm),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              value,
              style: AppTokens.labelStrong
                  .copyWith(fontFeatures: AppTokens.tabularFigures),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final primary = Theme.of(context).colorScheme.primary;
    final muted = AppTokens.inkMuted(context);
    final monthlyActuals = salaryMonthlyActualsFromJson(
        ref.watch(appSettingsProvider.select((s) => s.salaryMonthlyActualsJson)));
    final annuals = salaryAnnualActualsFromJson(
        ref.watch(appSettingsProvider.select((s) => s.salaryAnnualActualsJson)));
    final annualIncome = annuals[year];
    final rec = salaryAnnualReconcile(
      year: year,
      estimatedGrossByMonthCents: {
        for (var m = 1; m <= 12; m++)
          year * 100 + m:
              m - 1 < months.length ? months[m - 1].grossBeforeTaxCents : 0,
      },
      monthlyActuals: monthlyActuals,
      annualIncomeCents: annualIncome,
    );
    final annualDiff = rec.annualDiffCents;

    return GlassTile(
      padding: const EdgeInsets.all(AppTokens.spaceLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StatsSectionHeader(
            icon: Icons.calendar_month_outlined,
            title: L10n.salaryYearReconcileTitle,
            iconColor: primary,
          ),
          const SizedBox(height: AppTokens.spaceSm),
          _statRow(
            context,
            L10n.salaryYearReconcileEstimatedLabel,
            formatYuan(rec.estimatedGrossCents),
            key: const Key('salary-year-estimated'),
          ),
          const SizedBox(height: AppTokens.spaceXs),
          _statRow(
            context,
            L10n.salaryYearReconcileRecordedLabel,
            L10n.salaryYearReconcileRecordedValue(
                rec.monthsRecorded, formatYuan(rec.recordedActualCents)),
            key: const Key('salary-year-recorded'),
          ),
          const SizedBox(height: AppTokens.spaceXs),
          _statRow(
            context,
            L10n.salaryYearReconcileMissingLabel,
            L10n.salaryYearReconcileMissingValue(rec.monthsMissing),
            key: const Key('salary-year-missing'),
          ),
          const SizedBox(height: AppTokens.spaceXs),
          _statRow(
            context,
            L10n.salaryYearReconcileDiffLabel,
            rec.monthsRecorded == 0
                ? '—'
                : formatSignedYuan(rec.recordedDiffCents),
            key: const Key('salary-year-diff'),
          ),
          const SizedBox(height: AppTokens.spaceSm),
          GlassValueRow(
            key: const Key('salary-year-income-row'),
            label: L10n.salaryYearReconcileAnnualIncomeLabel,
            value: annualIncome == null
                ? L10n.salaryReconcileNotRecorded
                : formatYuan(annualIncome),
            mutedValue: annualIncome == null,
            onTap: () => _editAnnual(context, ref, annualIncome),
          ),
          if (annualDiff != null)
            Padding(
              padding: const EdgeInsets.only(bottom: AppTokens.spaceXs),
              child: _statRow(
                context,
                L10n.salaryYearReconcileAnnualDiffLabel,
                formatSignedYuan(annualDiff),
                key: const Key('salary-year-annual-diff'),
              ),
            ),
          const SizedBox(height: AppTokens.spaceXs),
          if (rec.allMatched)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: AppTokens.padChipV),
                  child: Icon(Icons.check_circle_outline,
                      size: AppTokens.iconSm, color: primary),
                ),
                const SizedBox(width: AppTokens.spaceXs),
                Expanded(
                  child: Text(
                    L10n.salaryYearReconcileAllMatched,
                    style: AppTokens.rowSecondary.copyWith(color: primary),
                  ),
                ),
              ],
            )
          else
            Text(
              L10n.salaryYearReconcileNotMatchedHint,
              style: AppTokens.microText.copyWith(color: muted),
            ),
        ],
      ),
    );
  }
}
