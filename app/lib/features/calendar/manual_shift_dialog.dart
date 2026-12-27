// 「临时加一班」弹窗：某一天临时替班 / 临时支援，不挂任何排班周期。
//
// 一条临时班次只有名字、简称、起止时间、颜色、是否夜班与开始 / 结束两条提醒。
// 保存后它作为 slot 4 的额外轨出现在日历信息卡、统计、CSV、桌面小组件与闹钟页；
// 闹钟页那颗按天开关写回这一条记录的 alarmEnabled。
import 'package:flutter/material.dart';

import '../../core/app_icons.dart';
import '../../core/design_tokens.dart';
import '../../core/hex_color.dart';
import '../../core/l10n.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/glass_action_button.dart';
import '../../core/widgets/glass_dialog.dart';
import '../../core/widgets/glass_field.dart';
import '../../core/widgets/glass_input.dart';
import '../../core/widgets/glass_pickers.dart';
import '../../core/widgets/glass_pressable.dart';
import '../../core/widgets/glass_snackbar.dart';
import '../../core/widgets/glass_switch.dart';
import '../../core/widgets/glass_value_row.dart';
import '../../domain/schedule_chain.dart';
import '../../domain/shift_rotation.dart';
import 'shift_color_picker.dart';

/// 弹窗结果：保存（带填好的 [ManualShift]）或已确认删除。
class ManualShiftEditResult {
  const ManualShiftEditResult.save(ManualShift this.shift) : delete = false;
  const ManualShiftEditResult.delete()
      : shift = null,
        delete = true;

  final ManualShift? shift;
  final bool delete;
}

/// 打开「临时加一班」编辑弹窗；取消 / 点外面返回 null。
Future<ManualShiftEditResult?> showManualShiftDialog(
  BuildContext context, {
  required DateTime day,
  ManualShift? existing,
}) {
  return showGlassDialog<ManualShiftEditResult>(
    context: context,
    builder: (_) => _ManualShiftDialog(day: day, existing: existing),
  );
}

class _ManualShiftDialog extends StatefulWidget {
  const _ManualShiftDialog({required this.day, this.existing});

  final DateTime day;
  final ManualShift? existing;

  @override
  State<_ManualShiftDialog> createState() => _ManualShiftDialogState();
}

class _ManualShiftDialogState extends State<_ManualShiftDialog> {
  // 控制器不提前 dispose：与待办 / 存模板弹窗同一条写法 —— 弹窗退场动画里
  // TextField 还会再读一次。
  late final TextEditingController _nameCtrl =
      TextEditingController(text: widget.existing?.name ?? '');
  late final TextEditingController _abbrCtrl =
      TextEditingController(text: widget.existing?.abbr ?? '');

  late int _start = widget.existing?.startMinute ?? 8 * 60;
  late int _end = (widget.existing?.endMinute ?? 16 * 60) % 1440;
  late int _color = widget.existing?.color ?? 0xFF5B7FFF;
  late bool _isNight = widget.existing?.isNight ?? false;
  late bool _alarmStart = widget.existing?.alarmStart ?? true;
  late bool _alarmEnd = widget.existing?.alarmEnd ?? false;

  String get _endText {
    if (_end == 1440) return formatClock(1440);
    final crosses = _end < _start;
    return crosses
        ? '${L10n.nextDay}${formatClock(_end)}'
        : formatClock(_end);
  }

  void _save() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      showGlassSnack(context, L10n.manualShiftNeedsName,
          icon: AppIcons.info);
      return;
    }
    final abbr = _abbrCtrl.text.trim();
    Navigator.of(context).pop(ManualShiftEditResult.save(ManualShift(
      day: dayNumber(widget.day),
      name: name,
      abbr: abbr.isEmpty ? null : abbr,
      startMinute: _start,
      endMinute: _end,
      color: _color,
      isNight: _isNight,
      alarmStart: _alarmStart,
      alarmEnd: _alarmEnd,
      alarmEnabled: widget.existing?.alarmEnabled ?? true,
    )));
  }

  Future<void> _pickStart() async {
    final picked = await showGlassTimePicker(
      context,
      initialTime: TimeOfDay(hour: _start ~/ 60, minute: _start % 60),
    );
    if (picked != null && mounted) {
      setState(() => _start = picked.hour * 60 + picked.minute);
    }
  }

  Future<void> _pickEnd() async {
    final clock = _end % 1440;
    final picked = await showGlassTimePicker(
      context,
      initialTime: TimeOfDay(hour: clock ~/ 60, minute: clock % 60),
    );
    if (picked != null && mounted) {
      setState(() => _end = picked.hour * 60 + picked.minute);
    }
  }

  Future<void> _pickColor() async {
    final picked = await showShiftColorPicker(
      context,
      current: _color,
      title: L10n.manualShiftColor,
      sampleLabel: _abbrCtrl.text.trim().isEmpty ? null : _abbrCtrl.text.trim(),
    );
    if (picked != null && mounted) setState(() => _color = picked);
  }

  /// 删除前的二次确认。
  ///
  /// 确认框叠在编辑弹窗之上：点「取消」只关确认框并回到编辑弹窗（保留已改的
  /// 名称 / 时间 / 开关），点「删除」才把编辑弹窗一起关掉并带回删除结果。
  /// 之前是编辑弹窗先关、日历页再弹确认框，导致取消后直接回到日历 —— 用户
  /// 2026-12-17 真机点测时反馈「取消后想留在编辑弹窗」。
  Future<void> _confirmDelete() async {
    final typed = _nameCtrl.text.trim();
    final name =
        typed.isNotEmpty ? typed : (widget.existing?.name ?? '');
    final confirmed = await showGlassDialog<bool>(
      context: context,
      builder: (confirmContext) => GlassDialog(
        title: L10n.deleteManualShiftTitle,
        content: Text(L10n.deleteManualShiftContent(name)),
        actions: [
          GlassActionButton(
            key: const Key('manual-shift-delete-cancel'),
            onPressed: dialogCloser(confirmContext),
            label: L10n.cancel,
          ),
          const SizedBox(width: 8),
          GlassActionButton(
            key: const Key('manual-shift-delete-confirm'),
            variant: GlassActionVariant.danger,
            onPressed: () => Navigator.of(confirmContext).pop(true),
            label: L10n.delete,
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    Navigator.of(context).pop(const ManualShiftEditResult.delete());
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    final muted = AppTokens.inkMuted(context);
    return GlassDialog(
      title: existing == null ? L10n.manualShiftAdd : L10n.manualShiftEdit,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            L10n.monthDayWeekday(widget.day),
            style: AppTokens.microText.copyWith(color: muted),
          ),
          const SizedBox(height: AppTokens.spaceSm),
          GlassField(
            label: L10n.manualShiftName,
            isDense: true,
            child: TextField(
              key: const Key('manual-shift-name'),
              controller: _nameCtrl,
              maxLength: 12,
              decoration: glassInputDecoration(context).copyWith(
                hintText: L10n.manualShiftNameHint,
                counterText: '',
              ),
            ),
          ),
          const SizedBox(height: AppTokens.spaceSm),
          GlassField(
            label: L10n.manualShiftAbbr,
            isDense: true,
            child: TextField(
              key: const Key('manual-shift-abbr'),
              controller: _abbrCtrl,
              maxLength: 2,
              decoration: glassInputDecoration(context).copyWith(
                hintText: L10n.manualShiftAbbrHint,
                counterText: '',
              ),
            ),
          ),
          const SizedBox(height: AppTokens.spaceSm),
          Row(
            children: [
              Expanded(
                child: _ManualTimeChip(
                  key: const Key('manual-shift-start'),
                  label: L10n.start,
                  value: formatClock(_start),
                  onTap: _pickStart,
                ),
              ),
              const SizedBox(width: AppTokens.spaceSm),
              Expanded(
                child: _ManualTimeChip(
                  key: const Key('manual-shift-end'),
                  label: L10n.end,
                  value: _endText,
                  onTap: _pickEnd,
                ),
              ),
            ],
          ),
          if (_end < _start)
            Padding(
              padding: const EdgeInsets.only(top: AppTokens.spaceXs),
              child: Text(L10n.crossesMidnight,
                  style: AppTokens.microText.copyWith(color: muted)),
            ),
          const SizedBox(height: AppTokens.spaceSm),
          GlassValueRow(
            key: const Key('manual-shift-color'),
            label: L10n.manualShiftColor,
            value: formatHexColor(_color),
            onTap: _pickColor,
          ),
          const SizedBox(height: AppTokens.spaceXs),
          _switchRow(
            context,
            key: const Key('manual-shift-night'),
            title: L10n.nightShift,
            subtitle: L10n.nightShiftHint,
            value: _isNight,
            onChanged: (v) => setState(() => _isNight = v),
          ),
          const SizedBox(height: AppTokens.spaceXs),
          _switchRow(
            context,
            key: const Key('manual-shift-alarm-start'),
            title: L10n.manualAlarmStart,
            value: _alarmStart,
            onChanged: (v) => setState(() => _alarmStart = v),
          ),
          _switchRow(
            context,
            key: const Key('manual-shift-alarm-end'),
            title: L10n.manualAlarmEnd,
            value: _alarmEnd,
            onChanged: (v) => setState(() => _alarmEnd = v),
          ),
          Padding(
            padding: const EdgeInsets.only(top: AppTokens.spaceXs),
            child: Text(L10n.manualAlarmHint,
                style: AppTokens.microText.copyWith(color: muted)),
          ),
        ],
      ),
      actions: [
        if (existing != null) ...[
          GlassActionButton(
            key: const Key('manual-shift-delete'),
            variant: GlassActionVariant.danger,
            label: L10n.delete,
            onPressed: _confirmDelete,
          ),
          const SizedBox(width: 8),
        ],
        GlassActionButton(
          onPressed: dialogCloser(context),
          label: L10n.cancel,
        ),
        const SizedBox(width: 8),
        GlassActionButton(
          key: const Key('manual-shift-save'),
          variant: GlassActionVariant.primary,
          label: L10n.save,
          onPressed: _save,
        ),
      ],
    );
  }

  Widget _switchRow(
    BuildContext context, {
    required Key key,
    required String title,
    String? subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    final muted = AppTokens.inkMuted(context);
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppTokens.rowPrimary),
              if (subtitle != null) ...[
                const SizedBox(height: AppTokens.spaceXs),
                Text(subtitle,
                    style: AppTokens.microText.copyWith(color: muted)),
              ],
            ],
          ),
        ),
        GlassSwitch(key: key, value: value, onChanged: onChanged),
      ],
    );
  }
}

/// 时间块：与排班编辑器里的开始 / 结束时间块同一套外观（标签小字在上、值在下）。
class _ManualTimeChip extends StatelessWidget {
  const _ManualTimeChip({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final muted = AppTokens.inkMuted(context);
    return GlassPressable(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(
              horizontal: AppTokens.spaceMd, vertical: AppTokens.spaceSm),
          decoration: BoxDecoration(
            color: primary.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(AppTokens.radiusM),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(label,
                          maxLines: 1,
                          style:
                              AppTokens.rowSecondary.copyWith(color: muted)),
                    ),
                    const SizedBox(height: AppTokens.spaceXs),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(value,
                          maxLines: 1, style: AppTokens.labelStrong),
                    ),
                  ],
                ),
              ),
              AppIcon(AppIcons.time,
                  size: AppTokens.iconMd, color: muted),
            ],
          ),
        ),
      ),
    );
  }
}
