// app/lib/features/profile/appearance_screen.dart
//
// 「我的 → 外观设置」整页：语言、字号、液态玻璃、触觉反馈。
//
// 为什么搬出来（2026-12-03 用户反馈「我的界面太长」）：这四项都是**设一次
// 就不再动**的，却和主题、主色调一起常驻「我的」页，光这一张卡就约 500dp。
// 高频的主题 / 主色调留在原页，其余四项进这一页。
//
// 字号那一档仍是**全 app 唯一的字号来源**（D13）：根部用 MediaQuery 整层替换
// `textScaler`，这里的 `GlassSegment` 只是改设置。
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_icons.dart';
import '../../core/clock.dart';
import '../../core/design_tokens.dart';
import '../../core/glass/glass.dart';
import '../../core/l10n.dart';
import '../../core/widgets/centered_content.dart';
import '../../core/widgets/glass_pressable.dart';
import '../../core/widgets/glass_segment.dart';
import '../../core/widgets/glass_switch.dart';
import '../../core/widgets/hit_target.dart';
import '../../core/widgets/section_heading.dart';
import '../../state/app_settings.dart';
import 'supporter_screen.dart';

class AppearanceScreen extends ConsumerWidget {
  const AppearanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 四项都画在本页上，所以四项都订阅；收成别的元组会让开关冻住。
    final settings = ref.watch(appSettingsProvider.select((s) => (
          language: s.language,
          fontSize: s.fontSize,
          liquidGlass: s.liquidGlass,
          hapticsEnabled: s.hapticsEnabled,
          christmasTheme: s.christmasTheme,
          supporterUnlocked: s.supporterUnlocked,
        )));
    final notifier = ref.read(appSettingsProvider.notifier);
    // 圣诞外观入口（v0.14.29）只对已解锁支持者露出：用户说「反正用户也可以
    // 关掉」—— 那就得先找得到。1 月 6 日后开着时提示可以关，**不替用户自动关**。
    final String christmasHint = settings.christmasTheme &&
            christmasSeasonOver(appNow())
        ? L10n.supporterChristmasAfterSeason
        : settings.christmasTheme
            ? L10n.supporterChristmasHintOn
            : L10n.supporterChristmasHintOff;

    return Scaffold(
      appBar: AppBar(
        title: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(L10n.sectionAppearance),
        ),
      ),
      body: CenteredContent(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppTokens.spaceLg,
              AppTokens.spaceSm, AppTokens.spaceLg, AppTokens.space2xl),
          children: [
            SectionHeading(L10n.appearanceTextTitle),
            GlassTile(
              translucentFill: false,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(L10n.language, style: AppTokens.labelStrong),
                  const SizedBox(height: 8),
                  GlassSegment(
                    count: 2,
                    selectedIndex: settings.language == 'en' ? 1 : 0,
                    onSelected: (i) => notifier.setLanguage(i == 0 ? 'zh' : 'en'),
                    itemBuilder: (i, selected) => Text(
                      i == 0 ? '中文' : 'English',
                      // 基线 13px：未选中 w500、选中 w700。按 spec 走 copyWith。
                      style: AppTokens.labelSecondary.copyWith(
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  // 字号四档（设计 §3）：**这是全 app 唯一的字号来源** ——
                  // 根部那层 `MediaQuery` 已经把系统报上来的 `textScaler` 整个换掉了。
                  Text(L10n.fontSize, style: AppTokens.labelStrong),
                  const SizedBox(height: 8),
                  GlassSegment(
                    count: AppFontSize.values.length,
                    selectedIndex: settings.fontSize.index,
                    onSelected: (i) =>
                        notifier.setFontSize(AppFontSize.values[i]),
                    itemBuilder: (i, selected) => FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        // 英文那几档**特意取短**（`XL` 而不是 `Extra large`）：
                        // 320dp 上四格每格只有约 48dp 可用。
                        //
                        // 外面那层 `FittedBox(scaleDown)` 是护栏逼出来的：
                        // `Standard` 在 320dp@英文下比格子宽 4px，`GlassSegment`
                        // 会**静默裁掉**那 4px —— 按设计 §2 的第 2 档降级：缩，不省略。
                        [
                          L10n.fontSmall,
                          L10n.fontStandard,
                          L10n.fontLarge,
                          L10n.fontExtraLarge,
                        ][i],
                        // 基线 13px：未选中 w500、选中 w700。按 spec 走 copyWith。
                        style: AppTokens.labelSecondary.copyWith(
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SectionHeading(L10n.appearanceMaterialTitle),
            GlassTile(
              translucentFill: false,
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  // v0.15.21（真机 C7）：开关的 48dp 命中光晕靠外层透传层穿出紧 Row
                  //（行高 = 文字两行 ≈ 40 < 48），落在玻璃卡 16dp 内边距里。
                  HitTargetPassthrough(
                    child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(L10n.liquidGlass,
                                style: AppTokens.labelStrong),
                            const SizedBox(height: AppTokens.gapHair),
                            Text(
                                // 低内存机器上这一档被 `!lowEndDevice` 挡掉：
                                // 开关置灰 + 换一句说明。**不能让它看着能开、
                                // 开了什么也不发生**（spec §1：回落并说明原因）。
                                lowEndDevice
                                    ? L10n.liquidGlassUnsupportedHint
                                    : L10n.liquidGlassHint,
                                style: AppTokens.microText
                                    .copyWith(color: AppTokens.inkMuted(context))),
                          ],
                        ),
                      ),
                      GlassSwitch(
                        value: settings.liquidGlass,
                        enabled: !lowEndDevice,
                        onChanged: notifier.setLiquidGlass,
                      ),
                    ],
                  ),
                  ),
                  const SizedBox(height: 16),
                  HitTargetPassthrough(
                    child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(L10n.hapticFeedback,
                                style: AppTokens.labelStrong),
                            const SizedBox(height: AppTokens.gapHair),
                            Text(L10n.hapticFeedbackHint,
                                style: AppTokens.microText
                                    .copyWith(color: AppTokens.inkMuted(context))),
                          ],
                        ),
                      ),
                      GlassSwitch(
                        value: settings.hapticsEnabled,
                        onChanged: notifier.setHapticsEnabled,
                      ),
                    ],
                  ),
                  ),
                ],
              ),
            ),
            if (settings.supporterUnlocked) ...[
              const SizedBox(height: 16),
              SectionHeading(L10n.supporterLooksTitle),
              // 与「我的」页的入口行同一个配方（GlassTile + ListTile + 右箭头）。
              GlassTile(
                translucentFill: false,
                padding: EdgeInsets.zero,
                child: GlassPressable(
                  child: ListTile(
                    leading: const Icon(AppIcons.christmasTree),
                    title: Text(L10n.supporterChristmasTitle),
                    subtitle: Text(christmasHint),
                    trailing: const Icon(AppIcons.chevronNext),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => const SupporterScreen()),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
