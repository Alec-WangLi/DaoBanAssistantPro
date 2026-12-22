// app/lib/features/salary/salary_ai_screen.dart
//
// 「AI 填写助手」页（v0.15.7 起，v0.15.8 加逐项勾选与说明分区）：复制提示词 →
// 用户在外部 AI 里对照工资条得到字段行 → 粘回本页 → 「解析预览」逐项勾选并核对
// → 「应用到设置」把勾选后的配置交回设置表单。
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
import '../../domain/salary_ai_brief.dart';
import '../../domain/salary_config.dart';
import 'salary_ai_brief_screen.dart';
import 'salary_ai_preview.dart';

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
  Set<String> _selected = <String>{};

  /// 用户在「填写我的工资资料」页填的补充资料：只保存在本页内存，离开即清空。
  SalaryAiBrief? _brief;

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

  /// 复制提示词 + 分隔线 + 我的资料（没填资料时等同于只复制提示词）。
  Future<void> _copyBundle() async {
    final hasBrief = _brief != null && !_brief!.isEmpty;
    await Clipboard.setData(ClipboardData(text: buildSalaryAiBundleText(_brief)));
    if (!mounted) return;
    Haptics.select();
    showGlassSnack(
      context,
      hasBrief ? L10n.salaryAiCopiedBundle : L10n.salaryAiCopied,
      icon: Icons.copy_outlined,
    );
  }

  Future<void> _openBrief() async {
    final res = await Navigator.of(context).push<SalaryAiBrief>(
      MaterialPageRoute(
        builder: (_) => SalaryAiBriefScreen(
          initialBrief: _brief,
          config: widget.initialConfig,
        ),
      ),
    );
    if (!mounted || res == null) return;
    setState(() => _brief = res);
  }

  void _clearBrief() {
    setState(() => _brief = null);
    showGlassSnack(context, L10n.salaryBriefCleared,
        icon: Icons.delete_outline);
  }

  void _parse() {
    final r = parseSalaryAiReply(
      _pasteCtrl.text,
      base: widget.initialConfig ?? const SalaryConfig(),
    );
    if (!r.hasFields) {
      setState(() {
        _result = null;
        _selected = <String>{};
      });
      showGlassSnack(context, L10n.salaryAiParseFailed,
          icon: Icons.error_outline);
      return;
    }
    Haptics.select();
    setState(() {
      _result = r;
      _selected = r.changes.map((c) => c.key).toSet();
    });
  }

  void _toggle(String key) {
    setState(() {
      if (!_selected.add(key)) _selected.remove(key);
    });
  }

  void _apply() {
    final r = _result;
    if (r == null || _selected.isEmpty) return;
    final base = widget.initialConfig ?? const SalaryConfig();
    final next = r.applySelected(base, _selected);
    Haptics.commit();
    Navigator.of(context).pop(next);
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
              Text(L10n.salaryAiSteps, style: AppTokens.labelStrong),
              const SizedBox(height: AppTokens.spaceMd),
              ..._briefSection(muted),
              const SizedBox(height: AppTokens.spaceMd),
              GlassActionButton(
                key: const Key('salary-ai-copy-bundle'),
                variant: GlassActionVariant.primary,
                label: L10n.salaryAiCopyBundle,
                icon: const Icon(Icons.copy_all_outlined),
                onPressed: _copyBundle,
              ),
              const SizedBox(height: AppTokens.spaceSm),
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
                  Icon(Icons.lightbulb_outline,
                      size: AppTokens.iconSm, color: muted),
                  const SizedBox(width: AppTokens.spaceXs),
                  Expanded(
                    child: Text(L10n.salaryAiTip,
                        style: AppTokens.microText.copyWith(color: muted)),
                  ),
                ],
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
              SalaryAiPreview(
                result: r,
                selectedKeys: _selected,
                onToggle: _toggle,
                onApply: _apply,
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// 「我的工资资料」入口 / 摘要（有资料时显示生成好的文本 + 再编辑 / 清空）。
  List<Widget> _briefSection(Color muted) {
    final brief = _brief;
    if (brief == null) {
      return [
        GlassActionButton(
          key: const Key('salary-ai-brief-open'),
          label: L10n.salaryAiBriefOpen,
          icon: const Icon(Icons.edit_note_outlined),
          onPressed: _openBrief,
        ),
      ];
    }
    final text = buildSalaryAiBriefText(brief);
    return [
      Row(
        children: [
          Expanded(
            child: Text(L10n.salaryBriefSummaryTitle,
                style: AppTokens.labelStrong),
          ),
          Icon(Icons.lock_outline, size: AppTokens.iconSm, color: muted),
        ],
      ),
      if (text.isNotEmpty) ...[
        const SizedBox(height: AppTokens.spaceXs),
        Text(text, style: AppTokens.microText.copyWith(color: muted)),
      ],
      const SizedBox(height: AppTokens.spaceXs),
      Text(L10n.salaryBriefMemoryNote,
          style: AppTokens.microText.copyWith(color: muted)),
      const SizedBox(height: AppTokens.spaceSm),
      Wrap(
        spacing: AppTokens.spaceSm,
        runSpacing: AppTokens.spaceSm,
        children: [
          GlassActionButton(
            key: const Key('salary-ai-brief-open'),
            label: L10n.salaryAiBriefEdit,
            icon: const Icon(Icons.edit_outlined),
            onPressed: _openBrief,
          ),
          GlassActionButton(
            key: const Key('salary-ai-brief-clear'),
            variant: GlassActionVariant.danger,
            label: L10n.clear,
            icon: const Icon(Icons.delete_outline),
            onPressed: _clearBrief,
          ),
        ],
      ),
    ];
  }

  Widget _tile(List<Widget> children) => GlassTile(
        translucentFill: false,
        padding: const EdgeInsets.all(AppTokens.spaceLg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      );
}
