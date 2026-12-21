// app/lib/features/salary/salary_settings_screen.dart
//
// 工资设置页（v0.15.4）：AppBar + 滚动容器 + [SalarySettingsForm]。
// 表单本体（分组字段、校验、恢复默认、工序表、反推时薪）拆在 `salary_widgets.dart`，
// 为的是把本屏留在 E14 的 800 行以内。
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design_tokens.dart';
import '../../core/l10n.dart';
import '../../core/widgets/centered_content.dart';
import '../../domain/salary_config.dart';
import '../../state/app_settings.dart';
import 'salary_settings_form.dart';

class SalarySettingsScreen extends ConsumerWidget {
  const SalarySettingsScreen({super.key, this.initialConfig});

  /// 从工资页进入时带上的当前配置（省一次 prefs 读）；为空则从 provider 读。
  final SalaryConfig? initialConfig;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cfg = initialConfig ??
        parseSalaryConfig(
            ref.watch(appSettingsProvider.select((s) => s.salaryConfigJson)));
    return Scaffold(
      appBar: AppBar(
        title: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(L10n.salarySettingsTitle),
        ),
      ),
      body: CenteredContent(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppTokens.spaceLg,
              AppTokens.spaceSm, AppTokens.spaceLg, AppTokens.space3xl),
          children: [
            SalarySettingsForm(
              initialConfig: cfg,
              // 保存成功 → 关掉设置页（调用方是一只 Future 链上的 pop，
              // 这里只关心「本页先 pop 一次」）。
              onSaved: () => Navigator.of(context).maybePop(),
            ),
          ],
        ),
      ),
    );
  }
}
