// app/lib/core/widgets/shift_name_picker.dart
//
// 「按班次」的多选 chip 块：班次 chips + 缺名提示 + 匹配口径说明。
//
// 重复待办（`RecurringRulePicker`）与自定义闹钟弹窗共用这一件。叠加二期起选项
// 带方案身份（`ShiftChoice`）：chip 上显示「方案 · 班次」，选中的是限定引用键；
// 旧规则里存下的纯班次名仍按同名匹配全部轨道，在界面上以「全部方案」chip 保留，
// 用户不动它就不改口径。
import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../../domain/shift_ref.dart';
import '../design_tokens.dart';
import 'glass_choice_chip.dart';

class ShiftNamePicker extends StatelessWidget {
  const ShiftNamePicker({
    super.key,
    required this.selected,
    required this.choices,
    required this.onChanged,
  });

  /// 已选引用键（旧纯名字或 `shiftRefKey()` 限定键）。
  final List<String> selected;

  /// 当前排班链上从今天起还可能生效的班次（`ScheduleChain.shiftChoicesFrom`）。
  final List<ShiftChoice> choices;

  final ValueChanged<List<String>> onChanged;

  void _toggleChoice(ShiftChoice c) {
    final key = c.refKey;
    final next = [...selected];
    if (next.contains(key)) {
      if (next.length == 1) return;
      next.remove(key);
    } else {
      // 改选限定班次时，把同名旧口径引用顺手升级掉，避免一条规则里同一个班次
      // 同时以「任意方案」和「指定方案」出现两份。
      if (isQualifiedShiftRef(key)) {
        next.removeWhere((k) =>
            !isQualifiedShiftRef(k) && shiftRefName(k) == c.shift.name);
      }
      next.add(key);
    }
    onChanged(next);
  }

  void _toggleKey(String key) {
    final next = [...selected];
    if (next.contains(key)) {
      if (next.length == 1) return;
      next.remove(key);
    } else {
      next.add(key);
    }
    onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final choiceKeys = {for (final c in choices) c.refKey};
    final choiceNames = {for (final c in choices) c.shift.name};
    final missing = shiftRefsMissing(selected, choices);
    final muted = AppTokens.inkMuted(context);
    final error = Theme.of(context).colorScheme.error;
    final legacy = [
      for (final k in selected)
        if (!isQualifiedShiftRef(k) && choiceNames.contains(k)) k,
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppTokens.spaceSm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (choices.isNotEmpty || missing.isNotEmpty || legacy.isNotEmpty)
            Wrap(
              spacing: AppTokens.spaceSm,
              runSpacing: AppTokens.spaceSm,
              children: [
                for (final c in choices)
                  GlassChoiceChip(
                    label: c.label,
                    color: Color(c.shift.color),
                    selected: selected.contains(c.refKey),
                    onTap: () => _toggleChoice(c),
                  ),
                // 旧规则里存下的纯班次名（未限定方案）：仍然生效，显示成独立
                // chip 让用户一眼看出它还是「全部方案」口径，点掉可移除。
                for (final k in legacy)
                  GlassChoiceChip(
                    label: L10n.shiftRuleLegacy(shiftRefName(k)),
                    color: AppTokens.inkMuted(context),
                    selected: true,
                    onTap: () => _toggleKey(k),
                  ),
                // 选过、但当前排班链里找不到的引用：错误色显示，附缺名提示。
                for (final k in selected)
                  if (!choiceKeys.contains(k) &&
                      !(!isQualifiedShiftRef(k) &&
                          choiceNames.contains(k)))
                    GlassChoiceChip(
                      label: _missingLabel(k),
                      color: error,
                      selected: true,
                      onTap: () => _toggleKey(k),
                    ),
              ],
            ),
          if (choices.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppTokens.spaceXs),
              child: Text(
                L10n.shiftRuleNoSchedule,
                style: AppTokens.microText.copyWith(color: muted),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(top: AppTokens.spaceXs),
            child: Text(
              L10n.shiftRuleHint,
              style: AppTokens.microText.copyWith(color: muted),
            ),
          ),
          // 落点规则：用户最容易被「夜班的 0 点提醒落在哪天」绊住（v0.12.5
          // 真机反馈），所以选到这一档就把判据写在这儿。
          Padding(
            padding: const EdgeInsets.only(top: AppTokens.spaceXs),
            child: Text(
              L10n.shiftAnchorHint,
              style: AppTokens.microText.copyWith(color: muted),
            ),
          ),
          if (missing.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppTokens.spaceXs),
              child: Text(
                L10n.shiftRuleMissing(missing),
                style: AppTokens.microText.copyWith(color: error),
              ),
            ),
        ],
      ),
    );
  }

  String _missingLabel(String key) {
    final sid = shiftRefScheduleId(key);
    final name = shiftRefName(key);
    return sid == null ? name : '$name (#$sid)';
  }
}
