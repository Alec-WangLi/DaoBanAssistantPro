// app/lib/features/salary/salary_entry_card.dart
//
// 统计页顶部的「本月预计工资」入口卡（v0.15.4）。
//
// 由 `stats_screen.dart` 调用，但本体拆到本文件、并且**由统计页决定是否渲染**：
// 只有 `salaryFeatureActive`（支持者解锁 && 开关打开）时才会出现。金额用
// `salaryForCalendarMonth` 现算，同一套 10/1 的法定节假日口径；没配置时显示
// 占位文案而不是 ¥0。
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_icons.dart';
import '../../core/clock.dart';
import '../../core/design_tokens.dart';
import '../../core/glass/glass.dart';
import '../../core/l10n.dart';
import '../../core/widgets/app_icon.dart';
import '../../data/app_repository.dart';
import '../../domain/day_extra.dart';
import '../../domain/piece_work.dart';
import '../../domain/salary_calc.dart';
import '../../domain/salary_config.dart';
import '../../state/app_settings.dart';
import 'salary_screen.dart';

class SalaryEntryCard extends ConsumerWidget {
  const SalaryEntryCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final primary = Theme.of(context).colorScheme.primary;
    final muted = AppTokens.inkMuted(context);
    final now = appNow();
    final config = parseSalaryConfig(
        ref.watch(appSettingsProvider.select((s) => s.salaryConfigJson)));
    final schedules = ref.watch(activeScheduleProvider);
    final extras = ref.watch(dayExtrasProvider).valueOrNull ??
        const <int, Map<int, DayExtra>>{};
    final overrides = salaryDayOverridesFromJson(
        ref.watch(appSettingsProvider.select((s) => s.salaryDayOverridesJson)));
    final pieces = ref.watch(pieceEntriesProvider).valueOrNull ??
        const <PieceEntry>[];
    final chain = schedules.valueOrNull?.chain;
    final month = salaryForCalendarMonth(
      config: config,
      month: DateTime(now.year, now.month, 1),
      chain: chain,
      extras: extras,
      dayOverrides: overrides,
      pieceEntries: pieces,
    );
    final configured = config.isConfigured;
    return GlassTile(
      key: const Key('stats-salary-entry'),
      padding: const EdgeInsets.all(AppTokens.spaceLg),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const SalaryScreen()),
      ),
      child: Row(
        children: [
          AppIcon(AppIcons.receipt,
              size: AppTokens.iconMd, color: primary),
          const SizedBox(width: AppTokens.spaceMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(L10n.salaryEntryTitle, style: AppTokens.labelStrong),
                const SizedBox(height: AppTokens.gapHair),
                Text(
                  configured ? L10n.salaryEntryHint : L10n.salaryNoConfigBody,
                  style: AppTokens.microText.copyWith(color: muted),
                ),
                if (!configured) ...[
                  const SizedBox(height: AppTokens.gapHair),
                  Text(
                    L10n.salaryTemplateEntryHint,
                    style: AppTokens.microText.copyWith(color: muted),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppTokens.spaceSm),
          if (configured)
            Text(
              formatYuan(month.grossBeforeTaxCents),
              key: const Key('stats-salary-entry-amount'),
              style: AppTokens.titleStrong
                  .copyWith(fontFeatures: AppTokens.tabularFigures),
            )
          else
            Text('—',
                style: AppTokens.titleStrong.copyWith(color: muted)),
          const SizedBox(width: AppTokens.spaceXs),
          AppIcon(AppIcons.chevronNext, size: AppTokens.iconMd, color: muted),
        ],
      ),
    );
  }
}
