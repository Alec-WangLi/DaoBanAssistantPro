// app/lib/features/salary/salary_cards.dart
//
// 工资页的只读卡片（v0.15.4）：空状态引导、大数字（应发 / 到手）、提示、
// 明细、工时概览。从 `salary_screen.dart` 拆出来是为了守住 E14 的 800 行。
import 'package:flutter/material.dart';

import '../../core/design_tokens.dart';
import '../../core/glass/glass.dart';
import '../../core/l10n.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/glass_action_button.dart';
import '../../domain/salary_calc.dart';
import '../../domain/salary_config.dart';
import '../stats/stats_section_header.dart';
import 'salary_settings_screen.dart';
import 'salary_template_wizard.dart';

/// 空状态：还没填过任何东西时引导去设置。
class SalaryNoConfigCard extends StatelessWidget {
  const SalaryNoConfigCard({super.key});

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final muted = AppTokens.inkMuted(context);
    return GlassTile(
      padding: const EdgeInsets.all(AppTokens.spaceXl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppIcon(Icons.receipt_long_outlined,
              size: AppTokens.iconLg * 2, color: primary),
          const SizedBox(height: AppTokens.spaceMd),
          Text(L10n.salaryNoConfigTitle, style: AppTokens.titleStrong),
          const SizedBox(height: AppTokens.spaceSm),
          Text(L10n.salaryNoConfigBody,
              style: AppTokens.rowSecondary.copyWith(color: muted)),
          const SizedBox(height: AppTokens.spaceLg),
          GlassActionButton(
            key: const Key('salary-template-start'),
            variant: GlassActionVariant.primary,
            label: L10n.salaryTemplateEntryAction,
            icon: const Icon(Icons.auto_awesome_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                  builder: (_) => const SalaryTemplateWizardScreen()),
            ),
          ),
          const SizedBox(height: AppTokens.spaceSm),
          GlassActionButton(
            key: const Key('salary-open-settings'),
            label: L10n.salaryNoConfigAction,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                  builder: (_) => const SalarySettingsScreen()),
            ),
          ),
        ],
      ),
    );
  }
}

/// 大数字卡：应发合计，有扣项时再显示预计到手。
class SalarySummaryCard extends StatelessWidget {
  const SalarySummaryCard({super.key, required this.config, required this.result});

  final SalaryConfig config;
  final SalaryResult result;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final muted = AppTokens.inkMuted(context);
    final showNet = result.hasDeductions;
    return GlassTile(
      padding: const EdgeInsets.all(AppTokens.spaceLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StatsSectionHeader(
            icon: Icons.account_balance_wallet_outlined,
            title: L10n.salaryGrossTotal,
            iconColor: primary,
          ),
          const SizedBox(height: AppTokens.spaceXs),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatYuan(result.grossBeforeTaxCents),
              key: const Key('salary-gross'),
              style: AppTokens.bigNumber
                  .copyWith(fontFeatures: AppTokens.tabularFigures),
            ),
          ),
          if (showNet) ...[
            const SizedBox(height: AppTokens.spaceSm),
            Row(
              children: [
                Expanded(
                  child: Text(L10n.salaryNetLabel,
                      style: AppTokens.rowSecondary.copyWith(color: muted)),
                ),
                const SizedBox(width: AppTokens.spaceSm),
                Text(
                  formatYuan(result.netCents),
                  key: const Key('salary-net'),
                  style: AppTokens.titleStrong
                      .copyWith(fontFeatures: AppTokens.tabularFigures),
                ),
              ],
            ),
          ],
          const SizedBox(height: AppTokens.spaceSm),
          Text(
            _modeLabel(config.mode),
            style: AppTokens.microText.copyWith(color: muted),
          ),
        ],
      ),
    );
  }

  static String _modeLabel(SalaryPayMode m) => switch (m) {
        SalaryPayMode.monthly => L10n.salaryModeMonthly,
        SalaryPayMode.hourly => L10n.salaryModeHourly,
        SalaryPayMode.daily => L10n.salaryModeDaily,
        SalaryPayMode.piece => L10n.salaryModePiece,
      };
}

/// 提示卡：缺时长 / 缺时薪 / 调休未抵完等。
class SalaryWarningsCard extends StatelessWidget {
  const SalaryWarningsCard({super.key, required this.result});

  final SalaryResult result;

  @override
  Widget build(BuildContext context) {
    final muted = AppTokens.inkMuted(context);
    return GlassTile(
      padding: const EdgeInsets.all(AppTokens.spaceLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < result.warnings.length; i++)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : AppTokens.spaceXs),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: AppTokens.padChipV),
                    child: AppIcon(Icons.info_outline,
                        size: AppTokens.iconSm, color: AppTokens.chartLeave),
                  ),
                  const SizedBox(width: AppTokens.gapIconText),
                  Expanded(
                    child: Text(result.warnings[i],
                        style: AppTokens.microText.copyWith(color: muted)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

}

/// 明细卡：逐项金额与说明 + 应发合计 / 预计到手。
///
/// [shownItems] 只过滤显示哪些明细行（`visibleSalaryLines`）；合计与到手仍按
/// 完整的 [result]，所以隐藏某项不会改变任何金额。
class SalaryLinesCard extends StatelessWidget {
  const SalaryLinesCard({
    super.key,
    required this.result,
    this.shownItems = const <String>[],
  });

  final SalaryResult result;

  /// 工资条勾项（空 = 旧配置全部显示）。
  final List<String> shownItems;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final muted = AppTokens.inkMuted(context);
    final allLines = result.lines;
    final lines = visibleSalaryLines(allLines, shownItems);
    return GlassTile(
      padding: const EdgeInsets.all(AppTokens.spaceLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StatsSectionHeader(
            icon: Icons.receipt_long_outlined,
            title: L10n.salaryBreakdown,
            iconColor: primary,
          ),
          const SizedBox(height: AppTokens.spaceSm),
          if (allLines.isEmpty)
            Text(L10n.salaryEmptyPeriod,
                style: AppTokens.microText.copyWith(color: muted))
          else
            for (final l in lines) _lineRow(context, l),
          const SizedBox(height: AppTokens.spaceSm),
          const Divider(height: 1),
          const SizedBox(height: AppTokens.spaceSm),
          _totalRow(context, L10n.salaryGrossTotal, result.grossBeforeTaxCents,
              key: const Key('salary-gross-row')),
          if (result.hasDeductions) ...[
            const SizedBox(height: AppTokens.spaceXs),
            _totalRow(context, L10n.salaryNetLabel, result.netCents,
                key: const Key('salary-net-row')),
          ],
        ],
      ),
    );
  }

  Widget _lineRow(BuildContext context, SalaryLine l) {
    final muted = AppTokens.inkMuted(context);
    final amountText = l.isDeduction
        ? '-${formatYuan(l.amountCents)}'
        : formatYuan(l.amountCents);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppTokens.spaceXs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.label, style: AppTokens.rowPrimary),
                if (l.detail != null && l.detail!.isNotEmpty) ...[
                  const SizedBox(height: AppTokens.gapHair),
                  Text(l.detail!,
                      style: AppTokens.microText.copyWith(color: muted)),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppTokens.spaceSm),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 160),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                amountText,
                style: AppTokens.labelStrong.copyWith(
                  fontFeatures: AppTokens.tabularFigures,
                  color: l.isDeduction ? AppTokens.danger : null,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _totalRow(BuildContext context, String label, int cents,
      {Key? key}) {
    return Row(
      key: key,
      children: [
        Expanded(child: Text(label, style: AppTokens.labelStrong)),
        const SizedBox(width: AppTokens.spaceSm),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 180),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              formatYuan(cents),
              style: AppTokens.titleStrong
                  .copyWith(fontFeatures: AppTokens.tabularFigures),
            ),
          ),
        ),
      ],
    );
  }

}

/// 工时概览卡：工作时间、各类加班、夜班、法定节假日上班、出勤天数。
class SalaryHoursCard extends StatelessWidget {
  const SalaryHoursCard({super.key, required this.result});

  final SalaryResult result;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final muted = AppTokens.inkMuted(context);
    return GlassTile(
      padding: const EdgeInsets.all(AppTokens.spaceLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StatsSectionHeader(
            icon: Icons.access_time_outlined,
            title: L10n.salaryHoursOverview,
            iconColor: primary,
          ),
          const SizedBox(height: AppTokens.spaceXs),
          for (final l in result.hoursLines)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppTokens.gapHair),
              child: Row(
                children: [
                  Expanded(
                    child: Text(l.label,
                        style: AppTokens.rowSecondary.copyWith(color: muted)),
                  ),
                  const SizedBox(width: AppTokens.spaceSm),
                  Text(
                    l.detail ?? '',
                    style: AppTokens.labelStrong
                        .copyWith(fontFeatures: AppTokens.tabularFigures),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

