// app/lib/features/profile/supporter_screen.dart
//
// 支持者专属页。v0.13.3 的第一项内容是一封短信；v0.14.15 起在信后接了一节
// 「专属外观」，v0.14.16 起第一件「圣诞外观」正式生效（开关下方就是场景卡）。
//
// **本页只允许从已解锁入口 push**（`about_section.dart` 的「支持者专属」行：
// 未解锁会先开打赏弹层）。所以页内不再重复判断解锁状态。
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_icons.dart';
import '../../core/app_sizes.dart';
import '../../core/design_tokens.dart';
import '../../core/glass/glass.dart';
import '../../core/l10n.dart';
import '../../core/widgets/centered_content.dart';
import '../../core/widgets/christmas_celebration.dart';
import '../../core/widgets/glass_pressable.dart';
import '../../core/widgets/glass_switch.dart';
import '../../core/widgets/section_heading.dart';
import '../../data/app_repository.dart';
import '../../state/app_settings.dart';
import '../alarm/alarm_service.dart';
import '../salary/salary_screen.dart';
import 'christmas_scene.dart';

class SupporterScreen extends ConsumerWidget {
  const SupporterScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final primary = Theme.of(context).colorScheme.primary;
    final christmas =
        ref.watch(appSettingsProvider.select((s) => s.christmasTheme));
    final overlaySchedules =
        ref.watch(appSettingsProvider.select((s) => s.overlaySchedules));
    final salaryEnabled =
        ref.watch(appSettingsProvider.select((s) => s.salaryEnabled));
    final notifier = ref.read(appSettingsProvider.notifier);
    return Scaffold(
      appBar: AppBar(
        title: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(L10n.supporterTitle),
        ),
      ),
      body: CenteredContent(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppTokens.spaceLg,
              AppTokens.spaceSm, AppTokens.spaceLg, AppTokens.space2xl),
          children: [
            // 来信放在最前：打赏完成的一刻会直接 push 这一页，第一屏应该是
            // 谢谢信，而不是设置项。正文不压缩（D12 也不允许为了腾地方折叠）。
            GlassTile(
              translucentFill: false,
              padding: const EdgeInsets.all(AppTokens.spaceXl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(AppIcons.mail,
                      size: AppSizes.iconXl, color: primary),
                  const SizedBox(height: AppTokens.spaceMd),
                  Text(L10n.supporterLetterTitle,
                      style: AppTokens.titleStrong),
                  const SizedBox(height: AppTokens.spaceLg),
                  Text(
                    L10n.supporterLetterBody,
                    style: AppTokens.rowSecondary.copyWith(height: 1.65),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTokens.space2xl),
            SectionHeading(L10n.supporterLooksTitle),
            // 开关行照抄外观设置页的配方（Row + Expanded 文案 + GlassSwitch），
            // 不新造视觉语言；GlassSwitch 自己发 `select()`，这里不再补 Haptics。
            GlassTile(
              translucentFill: false,
              padding: const EdgeInsets.all(AppTokens.spaceLg),
              child: Row(
                children: [
                  Icon(christmas ? AppIcons.christmasTreeSolid : AppIcons.snowflake,
                      size: AppTokens.iconMd, color: primary),
                  const SizedBox(width: AppTokens.spaceMd),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(L10n.supporterChristmasTitle,
                            style: AppTokens.labelStrong),
                        const SizedBox(height: AppTokens.gapHair),
                        Text(
                          christmas
                              ? L10n.supporterChristmasHintOn
                              : L10n.supporterChristmasHintOff,
                          style: AppTokens.microText.copyWith(
                              color: AppTokens.inkMuted(context)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppTokens.spaceSm),
                  GlassSwitch(
                    key: const Key('supporter-christmas-switch'),
                    value: christmas,
                    onChanged: (bool v) {
                      notifier.setChristmasTheme(v);
                      // 关 → 开那一刻在根部播一遍「烟花 + 圣诞快乐」过场（v0.14.31）。
                      // 层自己判 disableAnimations / palette == null；开 → 关不播。
                      if (v) {
                        ref.read(christmasCelebrationTickProvider.notifier).state++;
                      }
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTokens.space2xl),
            SectionHeading(L10n.supporterFeaturesTitle),
            // 支持者专属功能开关：默认关，不替用户静默打开会改变排班 / 闹钟
            // 的功能；拨动后立刻让当前链按新开关重排闹钟。
            GlassTile(
              translucentFill: false,
              padding: const EdgeInsets.all(AppTokens.spaceLg),
              child: Row(
                children: [
                  Icon(AppIcons.layers,
                      size: AppTokens.iconMd, color: primary),
                  const SizedBox(width: AppTokens.spaceMd),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(L10n.supporterOverlaySchedulesTitle,
                            style: AppTokens.labelStrong),
                        const SizedBox(height: AppTokens.gapHair),
                        Text(
                          overlaySchedules
                              ? L10n.supporterOverlaySchedulesHintOn
                              : L10n.supporterOverlaySchedulesHintOff,
                          style: AppTokens.microText.copyWith(
                              color: AppTokens.inkMuted(context)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppTokens.spaceSm),
                  GlassSwitch(
                    key: const Key('supporter-overlay-switch'),
                    value: overlaySchedules,
                    onChanged: (v) async {
                      await notifier.setOverlaySchedules(v);
                      await AlarmService.replanAfterScheduleChange(
                          ref.read(appRepositoryProvider));
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTokens.spaceSm),
            // 工资计算（v0.15.4）：同款开关卡。不动排班 / 闹钟，拨动只落盘，
            // 不需要重排闹钟；关掉只隐藏入口，配置保留。
            GlassTile(
              translucentFill: false,
              padding: const EdgeInsets.all(AppTokens.spaceLg),
              child: Row(
                children: [
                  Icon(AppIcons.receipt,
                      size: AppTokens.iconMd, color: primary),
                  const SizedBox(width: AppTokens.spaceMd),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(L10n.salarySupporterTitle,
                            style: AppTokens.labelStrong),
                        const SizedBox(height: AppTokens.gapHair),
                        Text(
                          salaryEnabled
                              ? L10n.salarySupporterHintOn
                              : L10n.salarySupporterHintOff,
                          style: AppTokens.microText.copyWith(
                              color: AppTokens.inkMuted(context)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppTokens.spaceSm),
                  GlassSwitch(
                    key: const Key('supporter-salary-switch'),
                    value: salaryEnabled,
                    onChanged: (bool v) => notifier.setSalaryEnabled(v),
                  ),
                ],
              ),
            ),
            if (salaryEnabled) ...[
              const SizedBox(height: AppTokens.spaceSm),
              GlassTile(
                translucentFill: false,
                padding: EdgeInsets.zero,
                child: GlassPressable(
                  child: ListTile(
                    key: const Key('supporter-salary-open'),
                    leading: Icon(AppIcons.receipt,
                        size: AppTokens.iconMd, color: primary),
                    title: Text(L10n.salaryOpen,
                        style: AppTokens.labelStrong),
                    trailing: const Icon(AppIcons.chevronNext),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => const SalaryScreen()),
                    ),
                  ),
                ),
              ),
            ],
            // 开关打开后，下半屏不再空着：一张静止的圣诞卡，三档各画一种。
            if (christmas) ...<Widget>[
              const SizedBox(height: AppTokens.space2xl),
              const ChristmasScene(),
            ],
          ],
        ),
      ),
    );
  }
}
