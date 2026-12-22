// app/lib/features/salary/salary_ai_screen.dart
//
// 「AI 填写助手」页（v0.15.7）：复制提示词 → 用户在外部 AI 里对照工资条得到
// 字段行 → 粘回本页 → 「解析预览」核对改动 → 「应用到设置」把配置交回设置表单。
//
// 本页不联网、不落盘：解析纯逻辑在 `domain/salary_ai_assistant.dart`；应用结果
// 只回传给设置表单（由用户核对并点「保存」后才写 prefs）。
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/design_tokens.dart';
import '../../core/glass/glass.dart';
import '../../core/haptics.dart';
import '../../core/l10n.dart';
import '../../core/widgets/centered_content.dart';
import '../../core/widgets/glass_action_button.dart';
import '../../core/widgets/glass_field.dart';
import '../../core/widgets/glass_input.dart';
import '../../core/widgets/glass_snackbar.dart';
import '../../domain/salary_ai_assistant.dart';
import '../../domain/salary_config.dart';

class SalaryAiAssistantScreen extends StatefulWidget {
  const SalaryAiAssistantScreen({super.key, this.initialConfig});

  /// 解析时的基准配置（AI 没提到的字段保留它）。
  final SalaryConfig? initialConfig;

  @override
  State<SalaryAiAssistantScreen> createState() =>
      _SalaryAiAssistantScreenState();
}

class _SalaryAiAssistantScreenState extends State<SalaryAiAssistantScreen> {
  final TextEditingController _pasteCtrl = TextEditingController();
  SalaryAiImportResult? _result;

  @override
  void dispose() {
    _pasteCtrl.dispose();
    super.dispose();
  }

  Future<void> _copyPrompt() async {
    await Clipboard.setData(ClipboardData(text: buildSalaryAiPrompt()));
    if (!mounted) return;
    Haptics.select();
    showGlassSnack(context, L10n.salaryAiCopied, icon: Icons.copy_outlined);
  }

  void _parse() {
    final r = parseSalaryAiReply(
      _pasteCtrl.text,
      base: widget.initialConfig ?? const SalaryConfig(),
    );
    if (!r.hasChanges && r.ignored.isEmpty) {
      setState(() => _result = null);
      showGlassSnack(context, L10n.salaryAiParseFailed,
          icon: Icons.error_outline);
      return;
    }
    Haptics.select();
    setState(() => _result = r);
  }

  void _apply() {
    final r = _result;
    if (r == null || !r.hasChanges) return;
    Haptics.commit();
    Navigator.of(context).pop(r.config);
  }

  @override
  Widget build(BuildContext context) {
    final muted = AppTokens.inkMuted(context);
    final r = _result;
    return Scaffold(
      appBar: AppBar(
        title: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(L10n.salaryAiTitle),
        ),
      ),
      body: CenteredContent(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppTokens.spaceLg,
              AppTokens.spaceSm, AppTokens.spaceLg, AppTokens.space3xl),
          children: [
            _tile([
              Text(L10n.salaryAiIntro,
                  style: AppTokens.microText.copyWith(color: muted)),
              const SizedBox(height: AppTokens.spaceMd),
              GlassActionButton(
                key: const Key('salary-ai-copy'),
                label: L10n.salaryAiCopyPrompt,
                icon: const Icon(Icons.copy_outlined),
                onPressed: _copyPrompt,
              ),
              const SizedBox(height: AppTokens.spaceSm),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.lock_outline,
                      size: AppTokens.iconSm, color: muted),
                  const SizedBox(width: AppTokens.spaceXs),
                  Expanded(
                    child: Text(L10n.salaryAiPrivacy,
                        style: AppTokens.microText.copyWith(color: muted)),
                  ),
                ],
              ),
            ]),
            const SizedBox(height: AppTokens.spaceMd),
            _tile([
              GlassField(
                label: L10n.salaryAiPasteLabel,
                child: TextField(
                  key: const Key('salary-ai-paste-field'),
                  controller: _pasteCtrl,
                  minLines: 6,
                  maxLines: 12,
                  keyboardType: TextInputType.multiline,
                  style: AppTokens.rowPrimary,
                  decoration: glassInputDecoration(context).copyWith(
                    hintText: L10n.salaryAiPasteHint,
                    hintMaxLines: 3,
                  ),
                ),
              ),
              const SizedBox(height: AppTokens.spaceMd),
              GlassActionButton(
                key: const Key('salary-ai-parse'),
                label: L10n.salaryAiParse,
                icon: const Icon(Icons.fact_check_outlined),
                onPressed: _parse,
              ),
            ]),
            if (r != null) ...[
              const SizedBox(height: AppTokens.spaceMd),
              _resultTile(r),
            ],
          ],
        ),
      ),
    );
  }

  Widget _tile(List<Widget> children) => GlassTile(
        translucentFill: false,
        padding: const EdgeInsets.all(AppTokens.spaceLg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      );

  Widget _resultTile(SalaryAiImportResult r) {
    final muted = AppTokens.inkMuted(context);
    return _tile([
      Text(L10n.salaryAiChangesTitle, style: AppTokens.labelStrong),
      const SizedBox(height: AppTokens.spaceSm),
      if (r.changes.isEmpty)
        Text(L10n.salaryAiNoChanges,
            style: AppTokens.microText.copyWith(color: muted))
      else
        for (final c in r.changes)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppTokens.spaceXs),
            child: Text(
              L10n.salaryAiChangeLine(c.label, c.oldValue, c.newValue),
              style: AppTokens.rowSecondary,
            ),
          ),
      if (r.ignored.isNotEmpty) ...[
        const SizedBox(height: AppTokens.spaceMd),
        Text(L10n.salaryAiIgnoredTitle, style: AppTokens.labelStrong),
        const SizedBox(height: AppTokens.spaceXs),
        for (final line in r.ignored)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppTokens.gapHair),
            child: Text(line,
                style: AppTokens.microText.copyWith(color: muted)),
          ),
      ],
      if (r.hasChanges) ...[
        const SizedBox(height: AppTokens.spaceMd),
        GlassActionButton(
          key: const Key('salary-ai-apply'),
          variant: GlassActionVariant.primary,
          label: L10n.salaryAiApply,
          icon: const Icon(Icons.check_outlined),
          onPressed: _apply,
        ),
      ],
    ]);
  }
}
