// app/lib/features/salary/salary_template_wizard.dart
//
// 工资通用模板向导（2026-12-24，批次 2 Task 2.3）：三步 —— 选模板 → 填核心
// （最少 1 项）→ 本月预览 → 保存写 prefs 回工资页。
//
// 口径与契约：
//   · 选模板这一步只决定「结构性默认」（`applySalaryTemplate`），金额全部保留；
//     综合工时须勾「单位已获批」才能继续，倒班不默认综合工时；
//   · 工厂计时先选用工性质（非全日制 / 劳务派遣 / 平台零工），决定社保与个税口径；
//   · 取消 / 返回不改配置；预览用当前排班 / 补记 / 覆盖 / 计件现算，没有排班如实提示；
//   · 不写真实工资数字（示例全部虚构）。
import 'dart:convert' show jsonEncode;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../../core/design_tokens.dart';
import '../../core/glass/glass.dart';
import '../../core/l10n.dart';
import '../../core/widgets/centered_content.dart';
import '../../core/widgets/glass_action_button.dart';
import '../../core/widgets/glass_choice_chip.dart';
import '../../core/widgets/glass_field.dart';
import '../../core/widgets/glass_input.dart';
import '../../core/widgets/glass_pressable.dart';
import '../../core/widgets/glass_snackbar.dart';
import '../../core/widgets/glass_switch.dart';
import '../../data/app_repository.dart';
import '../../domain/day_extra.dart';
import '../../domain/piece_work.dart';
import '../../domain/salary_calc.dart';
import '../../domain/salary_config.dart';
import '../../domain/salary_templates.dart';
import '../../state/app_settings.dart';

class SalaryTemplateWizardScreen extends ConsumerStatefulWidget {
  const SalaryTemplateWizardScreen({
    super.key,
    this.initialConfig,
    this.initialStep = 0,
    this.initialTemplate,
  });

  /// 从设置页「更换模板」进入时带上的当前配置；为空则从 prefs 读。
  final SalaryConfig? initialConfig;

  /// 只给视觉工装用的起始步（0 选模板 / 1 填核心 / 2 预览）。
  @visibleForTesting
  final int initialStep;

  /// 只给视觉工装用的预选模板（正常路径不传）。
  @visibleForTesting
  final String? initialTemplate;

  @override
  ConsumerState<SalaryTemplateWizardScreen> createState() =>
      _SalaryTemplateWizardScreenState();
}

class _SalaryTemplateWizardScreenState
    extends ConsumerState<SalaryTemplateWizardScreen> {
  late SalaryConfig _base;
  late int _step;
  String _template = '';
  SalaryEmploymentType _employment = SalaryEmploymentType.partTime;
  bool _approved = false;
  bool _socialTax = true;
  bool _saving = false;
  late TextEditingController _basicCtrl;
  late TextEditingController _socialBaseCtrl;
  late TextEditingController _hourlyCtrl;
  late TextEditingController _bonusCtrl;

  @override
  void initState() {
    super.initState();
    final prefsBase = parseSalaryConfig(
        ref.read(appSettingsProvider).salaryConfigJson);
    _base = widget.initialConfig ?? prefsBase;
    _step = widget.initialStep;
    final init = widget.initialTemplate ?? _base.templateId;
    _template = kSalaryTemplateIds.contains(init) ? init : '';
    if (_base.templateId == 'timed' &&
        _base.employmentType != SalaryEmploymentType.none) {
      _employment = _base.employmentType;
    }
    _socialTax = !_base.isConfigured || _base.socialEnabled || _base.taxEnabled;
    _basicCtrl = TextEditingController(
        text: _base.basicCents > 0 ? _yuanText(_base.basicCents) : '');
    _socialBaseCtrl = TextEditingController(
        text: _base.socialBaseMode == SocialBaseMode.manual &&
                _base.socialBaseManualCents > 0
            ? _yuanText(_base.socialBaseManualCents)
            : '');
    _hourlyCtrl = TextEditingController(
        text: _base.hourlyRateCents > 0
            ? _yuanText(_base.hourlyRateCents)
            : '');
    _bonusCtrl = TextEditingController(
        text: _base.bonusCents > 0 ? _yuanText(_base.bonusCents) : '');
  }

  static String _yuanText(int cents) {
    final v = cents / 100;
    return v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(2);
  }

  @override
  void dispose() {
    _basicCtrl.dispose();
    _socialBaseCtrl.dispose();
    _hourlyCtrl.dispose();
    _bonusCtrl.dispose();
    super.dispose();
  }

  /// 空串 = 0（可选字段）；非法输入返回 null 由调用处提示。
  int? _parseOptional(TextEditingController c) {
    final t = c.text.trim();
    if (t.isEmpty) return 0;
    return parseYuanToCents(t);
  }

  bool get _needsApproval => _template == 'comprehensive';

  bool get _canNextFirst =>
      _template.isNotEmpty && (!_needsApproval || _approved);

  void _next() {
    if (_step == 0) {
      if (!_canNextFirst) {
        showGlassSnack(context, L10n.salaryWizardNeedTemplate,
            icon: Icons.info_outline);
        return;
      }
      setState(() => _step = 1);
      return;
    }
    if (_step == 1) {
      final basic = _parseOptional(_basicCtrl);
      final hourly = _parseOptional(_hourlyCtrl);
      final bonus = _parseOptional(_bonusCtrl);
      final socialBase = _parseOptional(_socialBaseCtrl);
      if (basic == null ||
          hourly == null ||
          bonus == null ||
          socialBase == null) {
        showGlassSnack(context, L10n.salaryWizardInvalid,
            icon: Icons.error_outline);
        return;
      }
      // 与 `SalaryConfig.isConfigured` 对齐：月薪 / 综合 / 绩效都要有基本工资
      // （绩效单独有值不算已配置，否则保存后工资页仍回空态）；计时要有小时时薪。
      final hasAmount = _template == 'timed' ? hourly > 0 : basic > 0;
      if (!hasAmount) {
        showGlassSnack(context, L10n.salaryWizardFillOne,
            icon: Icons.error_outline);
        return;
      }
      setState(() => _step = 2);
    }
  }

  void _back() {
    if (_step == 0) {
      Navigator.of(context).pop(false);
      return;
    }
    setState(() => _step -= 1);
  }

  /// 用当前输入与模板拼出草稿配置（金额字段之外的旧值原样保留）。
  SalaryConfig? _draft({bool reportErrors = false}) {
    final applied = applySalaryTemplate(_base, _template,
        employment: _template == 'timed'
            ? _employment
            : SalaryEmploymentType.none);
    // 「更换模板」里重选同一模板：保留用户自己勾出来的 shownItems（否则
    // 取消过的项会回来、自定义项与按月补扣会被隐藏）；换别的模板才用模板默认。
    final base = _template == _base.templateId
        ? applied.copyWith(shownItems: _base.shownItems)
        : applied;
    final basic = _parseOptional(_basicCtrl);
    final hourly = _parseOptional(_hourlyCtrl);
    final bonus = _parseOptional(_bonusCtrl);
    final socialBaseRaw = _socialBaseCtrl.text.trim();
    // 缴费基数输入框只在标准月薪模板里展示；其它模板只有控制器非空（旧配置
    // 带手动基数）时才读它，避免保存时把旧的手动基数清成 0 / 改成按应发。
    final overrideSocialBase = _template == 'standard' || socialBaseRaw.isNotEmpty;
    final socialBase = overrideSocialBase ? _parseOptional(_socialBaseCtrl) : null;
    if (basic == null ||
        hourly == null ||
        bonus == null ||
        (overrideSocialBase && socialBase == null)) {
      if (reportErrors) {
        showGlassSnack(context, L10n.salaryWizardInvalid,
            icon: Icons.error_outline);
      }
      return null;
    }
    final next = base.copyWith(
      basicCents: _template == 'timed' ? base.basicCents : basic,
      hourlyRateCents: _template == 'timed' ? hourly : base.hourlyRateCents,
      bonusCents: _template == 'performance' ? bonus : base.bonusCents,
      socialBaseManualCents:
          overrideSocialBase ? socialBase : base.socialBaseManualCents,
      socialBaseMode: overrideSocialBase
          ? (socialBase! > 0 ? SocialBaseMode.manual : SocialBaseMode.gross)
          : base.socialBaseMode,
      socialEnabled: _template == 'standard' ? _socialTax : null,
      taxEnabled: _template == 'standard' ? _socialTax : null,
    );
    return next;
  }

  Future<void> _save() async {
    if (_saving) return;
    final draft = _draft(reportErrors: true);
    if (draft == null) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(appSettingsProvider.notifier)
          .setSalaryConfigJson(jsonEncode(draft.toJson()));
      if (!mounted) return;
      showGlassSnack(context, L10n.salaryWizardSaved,
          icon: Icons.check_circle_outline);
      Navigator.of(context).pop(true);
    } catch (_) {
      // 存储失败静默提示并留在本页：向导里的选择还在，用户可重试（E13）。
      if (!mounted) return;
      showGlassSnack(context, L10n.salarySaveFailed,
          icon: Icons.error_outline);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final muted = AppTokens.inkMuted(context);
    return Scaffold(
      appBar: AppBar(
        title: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(L10n.salaryWizardTitle),
        ),
      ),
      body: CenteredContent(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            AppTokens.spaceLg,
            AppTokens.spaceSm,
            AppTokens.spaceLg,
            MediaQuery.paddingOf(context).bottom + AppTokens.space3xl,
          ),
          children: [
            Text(L10n.salaryWizardStep(_step + 1),
                style: AppTokens.labelSecondary.copyWith(color: muted)),
            const SizedBox(height: AppTokens.spaceXs),
            if (_step == 0) ..._buildStepOne(context),
            if (_step == 1) ..._buildStepTwo(context),
            if (_step == 2) ..._buildStepThree(context, muted),
            const SizedBox(height: AppTokens.spaceLg),
            if (_step == 0)
              GlassActionButton(
                key: const Key('salary-wizard-next'),
                variant: GlassActionVariant.primary,
                label: L10n.salaryWizardNext,
                icon: const Icon(Icons.arrow_forward_outlined),
                onPressed: _canNextFirst ? _next : null,
              )
            else if (_step == 1)
              GlassActionButton(
                key: const Key('salary-wizard-next'),
                variant: GlassActionVariant.primary,
                label: L10n.salaryWizardNext,
                icon: const Icon(Icons.arrow_forward_outlined),
                onPressed: _next,
              )
            else
              GlassActionButton(
                key: const Key('salary-wizard-save'),
                variant: GlassActionVariant.primary,
                label: L10n.salaryWizardSave,
                icon: const Icon(Icons.check_outlined),
                onPressed: _saving ? null : _save,
              ),
            const SizedBox(height: AppTokens.spaceMd),
            Center(
              child: GlassActionButton(
                key: Key(_step == 0 ? 'salary-wizard-cancel' : 'salary-wizard-back'),
                label: _step == 0 ? L10n.salaryWizardCancel : L10n.salaryWizardBack,
                onPressed: _back,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── 第 1 步：选模板（T2 再选用工性质；综合工时须勾「已获批」）────────────

  List<Widget> _buildStepOne(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final muted = AppTokens.inkMuted(context);
    return [
      Text(L10n.salaryWizardStep1Title, style: AppTokens.titleStrong),
      const SizedBox(height: AppTokens.gapHair),
      Text(L10n.salaryWizardStep1Hint,
          style: AppTokens.microText.copyWith(color: muted)),
      const SizedBox(height: AppTokens.spaceMd),
      for (final id in kSalaryTemplateIds) ...[
        GlassPressable(
          key: Key('salary-wizard-template-$id'),
          onTap: () => setState(() => _template = id),
          child: GlassTile(
            translucentFill: false,
            padding: const EdgeInsets.all(AppTokens.spaceMd),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  _template == id
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                  size: AppTokens.iconMd,
                  color: _template == id ? primary : muted,
                ),
                const SizedBox(width: AppTokens.spaceSm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(L10n.salaryTemplateName(id),
                          style: AppTokens.labelStrong),
                      const SizedBox(height: AppTokens.gapHair),
                      Text(L10n.salaryTemplateDesc(id),
                          style: AppTokens.microText
                              .copyWith(color: muted)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppTokens.spaceSm),
      ],
      if (_template == 'timed') ...[
        const SizedBox(height: AppTokens.spaceXs),
        Text(L10n.salaryEmploymentLabel, style: AppTokens.labelStrong),
        const SizedBox(height: AppTokens.spaceSm),
        Wrap(
          spacing: AppTokens.spaceSm,
          runSpacing: AppTokens.spaceSm,
          children: [
            for (final e in const [
              SalaryEmploymentType.partTime,
              SalaryEmploymentType.dispatch,
              SalaryEmploymentType.gig,
            ])
              GlassChoiceChip(
                key: Key('salary-wizard-employment-${e.name}'),
                label: L10n.salaryEmploymentName(e.name),
                color: primary,
                selected: _employment == e,
                onTap: () => setState(() => _employment = e),
              ),
          ],
        ),
        const SizedBox(height: AppTokens.spaceSm),
        Text(L10n.salaryEmploymentHint(_employment.name),
            style: AppTokens.microText.copyWith(color: muted)),
      ],
      if (_needsApproval) ...[
        const SizedBox(height: AppTokens.spaceXs),
        GlassPressable(
          key: const Key('salary-wizard-approved'),
          onTap: () => setState(() => _approved = !_approved),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppTokens.spaceSm),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  _approved
                      ? Icons.check_box_outlined
                      : Icons.check_box_outline_blank,
                  size: AppTokens.iconMd,
                  color: _approved ? primary : muted,
                ),
                const SizedBox(width: AppTokens.spaceSm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(L10n.salaryWizardApproved,
                          style: AppTokens.labelStrong),
                      const SizedBox(height: AppTokens.gapHair),
                      Text(L10n.salaryWizardApprovedHint,
                          style: AppTokens.microText
                              .copyWith(color: muted)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ];
  }

  // ── 第 2 步：填核心（最少 1 项）─────────────────────────────────────────

  List<Widget> _buildStepTwo(BuildContext context) {
    final muted = AppTokens.inkMuted(context);
    return [
      Text(L10n.salaryWizardStep2Title, style: AppTokens.titleStrong),
      const SizedBox(height: AppTokens.gapHair),
      Text(
          _template == 'timed'
              ? L10n.salaryWizardStep2HintTimed
              : L10n.salaryWizardStep2Hint,
          style: AppTokens.microText.copyWith(color: muted)),
      const SizedBox(height: AppTokens.spaceSm),
      GlassTile(
        translucentFill: false,
        padding: const EdgeInsets.all(AppTokens.spaceLg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(L10n.salaryTemplateName(_template),
                style: AppTokens.labelStrong),
            const SizedBox(height: AppTokens.gapHair),
            Text(L10n.salaryTemplateDesc(_template),
                style: AppTokens.microText.copyWith(color: muted)),
            const SizedBox(height: AppTokens.spaceMd),
            if (_template == 'timed') ...[
              Text(L10n.salaryEmploymentHint(_employment.name),
                  style: AppTokens.microText.copyWith(color: muted)),
              const SizedBox(height: AppTokens.spaceSm),
              _field('salary-wizard-hourly', L10n.salaryWizardHourlyLabel,
                  _hourlyCtrl),
            ] else ...[
              _field('salary-wizard-basic', L10n.salaryBasicSalary,
                  _basicCtrl),
              if (_template == 'standard') ...[
                const SizedBox(height: AppTokens.spaceMd),
                _field('salary-wizard-social-base',
                    L10n.salaryWizardSocialBaseLabel, _socialBaseCtrl),
                const SizedBox(height: AppTokens.spaceSm),
                Row(
                  children: [
                    Expanded(
                      child: Text(L10n.salaryWizardSocialTax,
                          style: AppTokens.labelStrong),
                    ),
                    const SizedBox(width: AppTokens.spaceSm),
                    GlassSwitch(
                      key: const Key('salary-wizard-social-tax'),
                      value: _socialTax,
                      onChanged: (v) => setState(() => _socialTax = v),
                    ),
                  ],
                ),
                const SizedBox(height: AppTokens.gapHair),
                Text(L10n.salaryWizardSocialTaxHint,
                    style: AppTokens.microText.copyWith(color: muted)),
              ],
              if (_template == 'comprehensive') ...[
                const SizedBox(height: AppTokens.spaceSm),
                Text(L10n.salaryWizardComprehensiveHint,
                    style: AppTokens.microText.copyWith(color: muted)),
              ],
              if (_template == 'performance') ...[
                const SizedBox(height: AppTokens.spaceMd),
                _field('salary-wizard-bonus', L10n.salaryWizardBonusLabel,
                    _bonusCtrl),
              ],
            ],
          ],
        ),
      ),
    ];
  }

  Widget _field(String key, String label, TextEditingController ctrl) {
    return GlassField(
      label: label,
      child: TextField(
        key: Key(key),
        controller: ctrl,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textInputAction: TextInputAction.next,
        style: AppTokens.rowPrimary,
        decoration: glassInputDecoration(context).copyWith(prefixText: '¥ '),
      ),
    );
  }

  // ── 第 3 步：本月预览 ────────────────────────────────────────────────────

  List<Widget> _buildStepThree(BuildContext context, Color muted) {
    final draft = _draft();
    final now = appNow();
    final schedules = ref.watch(activeScheduleProvider);
    final chain = schedules.valueOrNull?.chain;
    final extras = ref.watch(dayExtrasProvider).valueOrNull ??
        const <int, Map<int, DayExtra>>{};
    final overrides = salaryDayOverridesFromJson(
        ref.watch(appSettingsProvider.select((s) => s.salaryDayOverridesJson)));
    final pieces = ref.watch(pieceEntriesProvider).valueOrNull ??
        const <PieceEntry>[];
    final result = draft == null
        ? null
        : salaryForCalendarMonth(
            config: draft,
            month: DateTime(now.year, now.month, 1),
            chain: chain,
            extras: extras,
            dayOverrides: overrides,
            pieceEntries: pieces,
          );
    final current = schedules.valueOrNull?.currentDomain;
    // 空白表（跟随法定节假日 / 没排过班）才算无排班：空库会被 seed 成默认轮转。
    final noSchedule = current == null || current.isBlank;
    return [
      Text(L10n.salaryWizardStep3Title, style: AppTokens.titleStrong),
      const SizedBox(height: AppTokens.gapHair),
      Text(L10n.salaryWizardStep3Hint,
          style: AppTokens.microText.copyWith(color: muted)),
      const SizedBox(height: AppTokens.spaceSm),
      GlassTile(
        translucentFill: false,
        padding: const EdgeInsets.all(AppTokens.spaceLg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(L10n.salaryTemplateName(_template),
                style: AppTokens.labelStrong),
            const SizedBox(height: AppTokens.spaceMd),
            _previewRow(
              L10n.salaryWizardPreviewGross,
              result == null ? '—' : formatYuan(result.grossBeforeTaxCents),
              key: const Key('salary-wizard-preview-gross'),
            ),
            if (result != null && result.hasDeductions) ...[
              const SizedBox(height: AppTokens.spaceSm),
              _previewRow(
                L10n.salaryWizardPreviewNet,
                formatYuan(result.netCents),
                key: const Key('salary-wizard-preview-net'),
              ),
            ],
            if (noSchedule) ...[
              const SizedBox(height: AppTokens.spaceMd),
              Text(L10n.salaryWizardNoSchedule,
                  style: AppTokens.microText.copyWith(color: muted)),
            ],
            if (result != null && result.warnings.isNotEmpty) ...[
              const SizedBox(height: AppTokens.spaceSm),
              for (final w in result.warnings) ...[
                const SizedBox(height: AppTokens.gapHair),
                Text('· $w',
                    style: AppTokens.microText.copyWith(color: muted)),
              ],
            ],
          ],
        ),
      ),
    ];
  }

  Widget _previewRow(String label, String value, {Key? key}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Text(label, style: AppTokens.rowSecondary),
        ),
        const SizedBox(width: AppTokens.spaceSm),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              value,
              key: key,
              style: AppTokens.titleStrong
                  .copyWith(fontFeatures: AppTokens.tabularFigures),
            ),
          ),
        ),
      ],
    );
  }
}
