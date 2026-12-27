// app/lib/features/salary/salary_widgets.dart
//
// 工资页与设置页共用的「计算口径」可展开卡（v0.15.4）。
// 设置表单本体在 `salary_settings_form.dart`。
import 'package:flutter/material.dart';

import '../../core/app_icons.dart';
import '../../core/app_motion.dart';
import '../../core/app_sizes.dart';
import '../../core/design_tokens.dart';
import '../../core/glass/glass.dart';
import '../../core/l10n.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/glass_pressable.dart';
import '../../domain/salary_calc.dart';
import '../../domain/salary_config.dart';

/// 带正负号的金额文本：+¥200 / -¥200 / ¥0（对账差额共用，E19 唯一一处）。
String formatSignedYuan(int cents) =>
    cents > 0 ? '+${formatYuan(cents)}' : formatYuan(cents);

/// 「计算口径」可展开卡：默认收起，点开后逐条列规则 + 免责声明。
class SalaryMethodCard extends StatefulWidget {
  const SalaryMethodCard({super.key, required this.config});

  final SalaryConfig config;

  @override
  State<SalaryMethodCard> createState() => _SalaryMethodCardState();
}

class _SalaryMethodCardState extends State<SalaryMethodCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final config = widget.config;
    final muted = AppTokens.inkMuted(context);
    final hourly = hourlyWageCentsOf(config);
    final lines = L10n.salaryMethodLines.split('\n');
    return GlassTile(
      padding: const EdgeInsets.all(AppTokens.spaceLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GlassPressable(
            onTap: () => setState(() => _open = !_open),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                  minHeight: AppSizes.tapTargetMin), // D15 48
              child: Row(
                key: const Key('salary-method-toggle'),
                children: [
                  AppIcon(AppIcons.info,
                      size: AppTokens.iconSm, color: muted),
                  const SizedBox(width: AppTokens.gapIconText),
                  Expanded(
                    child: Text(L10n.salaryMethodTitle,
                        style: AppTokens.titleStrong),
                  ),
                  const SizedBox(width: AppTokens.spaceSm),
                  AnimatedRotation(
                    turns: _open ? 0.5 : 0,
                    duration: AppMotion.durFast,
                    child: AppIcon(AppIcons.expandMore,
                        size: AppTokens.iconSm, color: muted),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppTokens.spaceXs),
          Text(
            '${L10n.salaryHourlyWageHintLabel}：${L10n.salaryHourlyWagePreview(hourly)}',
            style: AppTokens.microText.copyWith(color: muted),
          ),
          if (_open) ...[
            const SizedBox(height: AppTokens.spaceSm),
            for (final line in lines)
              Padding(
                padding: const EdgeInsets.only(top: AppTokens.spaceXs),
                child: Text('· $line',
                    style: AppTokens.microText.copyWith(color: muted)),
              ),
            const SizedBox(height: AppTokens.spaceSm),
            Text(L10n.salaryUncoveredComp,
                style: AppTokens.microText.copyWith(color: muted)),
            const SizedBox(height: AppTokens.spaceXs),
            Text(L10n.salaryMethodDisclaimer,
                style: AppTokens.microText.copyWith(color: muted)),
          ],
        ],
      ),
    );
  }
}

