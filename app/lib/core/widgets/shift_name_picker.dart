// app/lib/core/widgets/shift_name_picker.dart
//
// 「按班次」的多选 chip 块：班次 chips + 缺名提示 + 匹配口径说明。
//
// 重复待办（`RecurringRulePicker`）与自定义闹钟弹窗共用这一件 —— 这段原先内联在
// `recurring_fields.dart` 里，抄第二份必然走样（chips 的色块、缺名红 chip、
// 「不许清空最后一项」的语义、口径说明都是用户会对照着看的）。抽件不改行为：
// 重复待办那一侧的输出与从前逐字一致。
import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../../domain/shift_rotation.dart';
import '../design_tokens.dart';
import 'glass_choice_chip.dart';

/// [selected] 是已选班次名（`ShiftClass.name`）；[choices] 是当前排班链上
/// 从今天起还可能生效的班次（`ScheduleChain.classChoicesFrom`）。
///
/// **点掉最后一个已选项不生效**：空名字的规则一条都不生成、闹钟永远不响，而
/// 界面上完全看不出异常。缺名（选过但当前表里找不到）保留为错误色 chip，让用户
/// 知道选的是哪一条并可以删掉它。
class ShiftNamePicker extends StatelessWidget {
  const ShiftNamePicker({
    super.key,
    required this.selected,
    required this.choices,
    required this.onChanged,
  });

  final List<String> selected;
  final List<ShiftClass> choices;
  final ValueChanged<List<String>> onChanged;

  void _toggle(String name) {
    final next = [...selected];
    if (next.contains(name)) {
      if (next.length == 1) return;
      next.remove(name);
    } else {
      next.add(name);
    }
    onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final choiceNames = {for (final c in choices) c.name};
    final missing = [
      for (final n in selected)
        if (!choiceNames.contains(n)) n,
    ];
    final muted = AppTokens.inkMuted(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppTokens.spaceSm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (choices.isNotEmpty || missing.isNotEmpty)
            Wrap(
              spacing: AppTokens.spaceSm,
              runSpacing: AppTokens.spaceSm,
              children: [
                for (final c in choices)
                  GlassChoiceChip(
                    label: c.name,
                    color: Color(c.color),
                    selected: selected.contains(c.name),
                    onTap: () => _toggle(c.name),
                  ),
                // 选过、但当前排班表里找不到的班次也要显示出来（否则用户不知道
                // 自己选的是哪一条），用错误色 + 缺名提示一起说清楚。
                for (final n in missing)
                  GlassChoiceChip(
                    label: n,
                    color: Theme.of(context).colorScheme.error,
                    selected: true,
                    onTap: () => _toggle(n),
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
                style: AppTokens.microText
                    .copyWith(color: Theme.of(context).colorScheme.error),
              ),
            ),
        ],
      ),
    );
  }
}
