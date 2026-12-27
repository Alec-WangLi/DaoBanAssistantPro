// app/lib/features/salary/salary_piece_reverse_sheets.dart
//
// 工资设置页的两个独立弹层（v0.15.4）：工序编辑（名称 + 单价）与「反推时薪」
// （输入已发加班费，按本月工作日加班分钟与倍率反推时薪）。从 `salary_sheets.dart`
// 拆出来是为了守住 E14 的 800 行。
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design_tokens.dart';
import '../../core/l10n.dart';
import '../../core/widgets/glass_action_button.dart';
import '../../core/widgets/glass_dialog.dart';
import '../../core/widgets/glass_field.dart';
import '../../core/widgets/glass_input.dart';
import '../../core/widgets/glass_sheet_header.dart';
import '../../core/widgets/glass_sheet_panel.dart';
import '../../domain/piece_work.dart';
import '../../data/app_repository.dart';
import '../../domain/salary_calc.dart';
import '../../domain/salary_config.dart';
import '../../state/app_settings.dart';

/// 工序编辑弹层：返回 (名称, 单价分) 或 null。
class SalaryProcessSheet extends StatefulWidget {
  const SalaryProcessSheet({super.key, this.existing});
  final PieceProcess? existing;

  @override
  State<SalaryProcessSheet> createState() => SalaryProcessSheetState();
}

class SalaryProcessSheetState extends State<SalaryProcessSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _priceCtrl;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.existing?.name ?? '');
    final p = widget.existing?.unitPriceCents ?? 0;
    _priceCtrl = TextEditingController(
        text: p > 0
            ? (p % 100 == 0
                ? '${p ~/ 100}'
                : (p / 100).toStringAsFixed(2))
            : '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _priceCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameCtrl.text.trim();
    final price = parseYuanToCents(_priceCtrl.text);
    if (name.isEmpty) {
      setState(() => _error = L10n.salaryProcessName);
      return;
    }
    if (price == null || price <= 0) {
      setState(() => _error = L10n.salaryInvalidNumber(L10n.salaryProcessPrice));
      return;
    }
    Navigator.pop(context, (name, price));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: GlassSheetPanel(
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GlassSheetHeader(
                title: widget.existing == null
                    ? L10n.salaryProcessAdd
                    : L10n.salaryProcessEdit,
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(AppTokens.spaceLg,
                      AppTokens.spaceSm, AppTokens.spaceLg, AppTokens.spaceLg),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      GlassField(
                        label: L10n.salaryProcessName,
                        child: TextField(
                          key: const Key('salary-process-name'),
                          controller: _nameCtrl,
                          maxLength: 20,
                          maxLines: 1,
                          style: AppTokens.rowPrimary,
                          decoration: glassInputDecoration(context)
                              .copyWith(counterText: ''),
                        ),
                      ),
                      const SizedBox(height: AppTokens.spaceMd),
                      GlassField(
                        label: L10n.salaryProcessPrice,
                        child: TextField(
                          key: const Key('salary-process-price'),
                          controller: _priceCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          textInputAction: TextInputAction.done,
                          style: AppTokens.rowPrimary,
                          decoration: glassInputDecoration(context)
                              .copyWith(prefixText: '¥ '),
                        ),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: AppTokens.spaceSm),
                        Text(_error!,
                            style: AppTokens.microText
                                .copyWith(color: AppTokens.dangerInk(context))),
                      ],
                      const SizedBox(height: AppTokens.spaceLg),
                      Wrap(
                        alignment: WrapAlignment.end,
                        spacing: AppTokens.spaceSm,
                        runSpacing: AppTokens.spaceSm,
                        children: [
                          GlassActionButton(
                            label: L10n.cancel,
                            onPressed: () => Navigator.pop(context),
                          ),
                          GlassActionButton(
                            key: const Key('salary-process-save'),
                            variant: GlassActionVariant.primary,
                            label: L10n.confirm,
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

/// 弹出「工序编辑」弹层。返回 `(名称, 单价分)`；取消返回 null。
Future<(String, int)?> showSalaryProcessSheet(
  BuildContext context, {
  PieceProcess? existing,
}) {
  return showGlassSheet<(String, int)?>(
    context: context,
    isScrollControlled: true,
    builder: (_) => SalaryProcessSheet(existing: existing),
  );
}

/// 反推时薪弹层：输入已发加班费（元），按本月工作日加班分钟与倍率反推时薪。
class SalaryReverseHourlySheet extends ConsumerStatefulWidget {
  const SalaryReverseHourlySheet({
    super.key,
    required this.config,
    required this.month,
  });

  final SalaryConfig config;
  final DateTime month;

  @override
  ConsumerState<SalaryReverseHourlySheet> createState() =>
      SalaryReverseHourlySheetState();
}

class SalaryReverseHourlySheetState
    extends ConsumerState<SalaryReverseHourlySheet> {
  final TextEditingController _paidCtrl = TextEditingController();
  String? _error;
  int? _derived;

  @override
  void dispose() {
    _paidCtrl.dispose();
    super.dispose();
  }

  Future<void> _compute() async {
    final paid = parseYuanToCents(_paidCtrl.text);
    if (paid == null || paid <= 0) {
      setState(() {
        _error = L10n.salaryReverseInvalid;
        _derived = null;
      });
      return;
    }
    final from = DateTime.utc(widget.month.year, widget.month.month, 1);
    final to = DateTime.utc(widget.month.year, widget.month.month + 1, 0);
    // 排班 / 补记由 provider 现读：设置页可能不经工资页直接打开（此时
    // `activeScheduleProvider` 还没被别处 watch 过，同步 `ref.read` 拿到 null），
    // 所以等 `.future` 第一次吐值。
    final chain = (await ref.read(activeScheduleProvider.future))?.chain;
    final extras = await ref.read(dayExtrasProvider.future);
    // 日期性质覆盖也要带上，否则跟工资页算出来的加班时长对不上。
    final overrides = salaryDayOverridesFromJson(
        ref.read(appSettingsProvider).salaryDayOverridesJson);
    if (!mounted) return;
    final facts = salaryDayFactsFor(
      config: widget.config,
      from: from,
      to: to,
      chain: chain,
      extras: extras,
      dayOverrides: overrides,
    );
    final hourly = reverseHourlyFromOvertime(
      config: widget.config,
      paidOvertimeCents: paid,
      facts: facts,
    );
    if (hourly == null || hourly <= 0) {
      setState(() {
        _error = L10n.salaryReverseNeedPeriod;
        _derived = null;
      });
      return;
    }
    setState(() {
      _error = null;
      _derived = hourly;
    });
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
                title: L10n.salaryReverseTitle,
                subtitle: L10n.yearMonth(widget.month),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(AppTokens.spaceLg,
                      AppTokens.spaceSm, AppTokens.spaceLg, AppTokens.spaceLg),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(L10n.salaryReverseHint,
                          style: AppTokens.microText.copyWith(color: muted)),
                      const SizedBox(height: AppTokens.spaceMd),
                      GlassField(
                        label: L10n.salaryReverseOvertimePaid,
                        child: TextField(
                          key: const Key('salary-reverse-paid'),
                          controller: _paidCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          textInputAction: TextInputAction.done,
                          style: AppTokens.rowPrimary,
                          decoration: glassInputDecoration(context)
                              .copyWith(prefixText: '¥ '),
                        ),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: AppTokens.spaceSm),
                        Text(_error!,
                            style: AppTokens.microText
                                .copyWith(color: AppTokens.dangerInk(context))),
                      ],
                      if (_derived != null) ...[
                        const SizedBox(height: AppTokens.spaceMd),
                        Row(
                          children: [
                            Expanded(
                              child: Text(L10n.salaryReverseResult,
                                  style: AppTokens.labelSecondary
                                      .copyWith(color: muted)),
                            ),
                            Text(
                              L10n.salaryHourlyWagePreview(_derived!),
                              key: const Key('salary-reverse-result'),
                              style: AppTokens.titleStrong.copyWith(
                                  fontFeatures: AppTokens.tabularFigures),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: AppTokens.spaceLg),
                      Wrap(
                        alignment: WrapAlignment.end,
                        spacing: AppTokens.spaceSm,
                        runSpacing: AppTokens.spaceSm,
                        children: [
                          GlassActionButton(
                            label: L10n.cancel,
                            onPressed: () => Navigator.pop(context),
                          ),
                          GlassActionButton(
                            key: const Key('salary-reverse-compute'),
                            label: L10n.salaryReverseResult,
                            onPressed: _compute,
                          ),
                          if (_derived != null)
                            GlassActionButton(
                              key: const Key('salary-reverse-apply'),
                              variant: GlassActionVariant.primary,
                              label: L10n.salaryReverseApply,
                              onPressed: () =>
                                  Navigator.pop(context, _derived),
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

/// 弹出「反推时薪」弹层。返回反推出的时薪（分/小时）；取消返回 null。
Future<int?> showSalaryReverseHourlySheet(
  BuildContext context, {
  required SalaryConfig config,
  required DateTime month,
}) {
  return showGlassSheet<int?>(
    context: context,
    isScrollControlled: true,
    builder: (_) => SalaryReverseHourlySheet(config: config, month: month),
  );
}
