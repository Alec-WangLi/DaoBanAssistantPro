// app/lib/features/salary/salary_ai_preview.dart
//
// AI 填写助手的「解析预览」卡（v0.15.8）：
//   · 将要修改的字段：逐行勾选（默认全选），非零 → 0 / 开 → 关 的行标提醒；
//   · AI 也给出了、与当前设置相同：折叠只读，避免错误默认值被「没变化」藏住；
//   · AI 的说明 / 假设：折叠只读（不再混进「没认出的行」）；
//   · 没认出的行 / 无效的值：只放真正未知的键与非法值。
// 抽成独立 widget 以便单测与视觉工装直接渲染。
import 'package:flutter/material.dart';

import '../../core/app_icons.dart';
import '../../core/design_tokens.dart';
import '../../core/glass/glass.dart';
import '../../core/l10n.dart';
import '../../core/widgets/glass_action_button.dart';
import '../../core/widgets/glass_pressable.dart';
import '../../domain/salary_ai_assistant.dart';

class SalaryAiPreview extends StatefulWidget {
  const SalaryAiPreview({
    super.key,
    required this.result,
    required this.selectedKeys,
    required this.onToggle,
    required this.onApply,
  });

  final SalaryAiImportResult result;
  final Set<String> selectedKeys;
  final ValueChanged<String> onToggle;
  final VoidCallback onApply;

  @override
  State<SalaryAiPreview> createState() => _SalaryAiPreviewState();
}

class _SalaryAiPreviewState extends State<SalaryAiPreview> {
  bool _showUnchanged = false;
  bool _showNotes = false;

  Widget _tile(List<Widget> children) => GlassTile(
        translucentFill: false,
        padding: const EdgeInsets.all(AppTokens.spaceLg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      );

  Widget _foldHeader({
    required Key key,
    required String title,
    required bool expanded,
    required VoidCallback onTap,
  }) {
    final muted = AppTokens.inkMuted(context);
    return GlassPressable(
      key: key,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppTokens.spaceXs),
        child: Row(
          children: [
            Expanded(
              child: Text(title,
                  style: AppTokens.labelStrong.copyWith(color: muted)),
            ),
            const SizedBox(width: AppTokens.spaceSm),
            Text(
              expanded ? L10n.salaryAiShowLess : L10n.salaryAiShowMore,
              style: AppTokens.microText.copyWith(color: muted),
            ),
            const SizedBox(width: AppTokens.spaceXs),
            Icon(
              expanded ? AppIcons.expandLess : AppIcons.expandMore,
              size: AppTokens.iconSm,
              color: muted,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final muted = AppTokens.inkMuted(context);
    final primary = Theme.of(context).colorScheme.primary;
    final error = Theme.of(context).colorScheme.error;
    final r = widget.result;
    final selectedCount =
        r.changes.where((c) => widget.selectedKeys.contains(c.key)).length;
    final tiles = <Widget>[];

    // ① 将要修改的字段（可勾选）。
    tiles.add(_tile([
      Text(L10n.salaryAiChangesTitle, style: AppTokens.labelStrong),
      const SizedBox(height: AppTokens.spaceXs),
      if (r.changes.isEmpty)
        Text(L10n.salaryAiNoChanges,
            style: AppTokens.microText.copyWith(color: muted))
      else ...[
        Text(
          L10n.salaryAiSelectedSummary(selectedCount, r.changes.length),
          style: AppTokens.microText.copyWith(color: muted),
        ),
        const SizedBox(height: AppTokens.spaceSm),
        for (final c in r.changes)
          GlassPressable(
            key: Key('salary-ai-row-${c.key}'),
            onTap: () => widget.onToggle(c.key),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppTokens.spaceXs),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    widget.selectedKeys.contains(c.key)
                        ? AppIcons.checkBoxChecked
                        : AppIcons.checkBoxUnchecked,
                    size: AppTokens.iconMd,
                    color: widget.selectedKeys.contains(c.key)
                        ? primary
                        : muted,
                  ),
                  const SizedBox(width: AppTokens.spaceSm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          L10n.salaryAiChangeLine(
                              c.label, c.oldValue, c.newValue),
                          style: AppTokens.rowSecondary,
                        ),
                        if (c.needsConfirm) ...[
                          const SizedBox(height: AppTokens.gapHair),
                          Text(
                            L10n.salaryAiNeedsConfirm,
                            style: AppTokens.microText.copyWith(color: error),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: AppTokens.spaceMd),
        GlassActionButton(
          key: const Key('salary-ai-apply'),
          variant: GlassActionVariant.primary,
          label: L10n.salaryAiApply,
          icon: const Icon(AppIcons.confirm),
          onPressed: selectedCount == 0 ? null : widget.onApply,
        ),
      ],
    ]));

    // ② AI 也给出了、与当前设置相同（折叠只读）。
    if (r.unchanged.isNotEmpty) {
      tiles.add(_tile([
        _foldHeader(
          key: const Key('salary-ai-unchanged-toggle'),
          title: L10n.salaryAiUnchangedTitle,
          expanded: _showUnchanged,
          onTap: () => setState(() => _showUnchanged = !_showUnchanged),
        ),
        if (_showUnchanged) ...[
          const SizedBox(height: AppTokens.spaceSm),
          for (final c in r.unchanged)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppTokens.gapHair),
              child: Text(
                L10n.salaryAiSameLine(c.label, c.newValue),
                style: AppTokens.rowSecondary.copyWith(color: muted),
              ),
            ),
        ],
      ]));
    }

    // ③ AI 的说明 / 假设（折叠只读）。
    if (r.notes.isNotEmpty) {
      tiles.add(_tile([
        _foldHeader(
          key: const Key('salary-ai-notes-toggle'),
          title: L10n.salaryAiNotesTitle,
          expanded: _showNotes,
          onTap: () => setState(() => _showNotes = !_showNotes),
        ),
        if (_showNotes) ...[
          const SizedBox(height: AppTokens.spaceSm),
          for (final line in r.notes)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppTokens.gapHair),
              child: Text(line,
                  style: AppTokens.microText.copyWith(color: muted)),
            ),
        ],
      ]));
    }

    // ④ 没认出的键 / 非法值。
    if (r.ignored.isNotEmpty) {
      tiles.add(_tile([
        Text(L10n.salaryAiIgnoredTitle, style: AppTokens.labelStrong),
        const SizedBox(height: AppTokens.spaceXs),
        for (final line in r.ignored)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppTokens.gapHair),
            child: Text(line,
                style: AppTokens.microText.copyWith(color: muted)),
          ),
      ]));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < tiles.length; i++) ...[
          if (i > 0) const SizedBox(height: AppTokens.spaceMd),
          tiles[i],
        ],
      ],
    );
  }
}
