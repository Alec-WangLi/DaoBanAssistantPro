// app/lib/features/calendar/overlay_schedules_section.dart
//
// 排班管理页里的「叠加排班表」一节：支持者专属功能（默认关闭）。
//
// 只有 `overlayFeatureActiveProvider` 为真时才渲染 —— 未解锁 / 开关关着时，
// 这一节整个不出现，管理页与从前一字不差；已经配置好的叠加行留在库里，
// 重新打开开关立即恢复（不删配置）。
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../../core/design_tokens.dart';
import '../../core/l10n.dart';
import '../../core/widgets/glass_action_button.dart';
import '../../core/widgets/glass_dialog.dart';
import '../../core/widgets/glass_field.dart';
import '../../core/widgets/glass_input.dart';
import '../../core/widgets/glass_pickers.dart';
import '../../core/widgets/glass_pressable.dart';
import '../../core/widgets/glass_snackbar.dart';
import '../../core/widgets/glass_switch.dart';
import '../../core/widgets/glass_value_row.dart';
import '../../core/widgets/section_heading.dart';
import '../../core/glass/glass.dart';
import '../../data/app_repository.dart';
import '../../domain/shift_rotation.dart';
import '../alarm/alarm_service.dart';
import 'schedule_span_label.dart';
import 'shift_color_picker.dart';

class OverlaySchedulesSection extends ConsumerWidget {
  const OverlaySchedulesSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(overlayFeatureActiveProvider)) {
      return const SizedBox.shrink();
    }
    final rows =
        ref.watch(scheduleOverlaysProvider).valueOrNull ?? const <ScheduleOverlayRow>[];
    final schedules =
        ref.watch(schedulesProvider).valueOrNull ?? const <ShiftScheduleRow>[];
    final byId = {for (final s in schedules) s.id: s};
    final muted = AppTokens.inkMuted(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeading(L10n.overlaySchedulesTitle),
        GlassTile(
          translucentFill: false,
          margin: const EdgeInsets.only(bottom: AppTokens.spaceMd),
          padding: const EdgeInsets.all(AppTokens.spaceSm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppTokens.spaceSm),
                child: Text(
                  L10n.overlaySchedulesHint,
                  style: AppTokens.microText.copyWith(color: muted),
                ),
              ),
              const SizedBox(height: AppTokens.spaceXs),
              for (var i = 0; i < rows.length; i++)
                _OverlayRow(
                  key: ValueKey('overlay-row-${rows[i].id}'),
                  row: rows[i],
                  schedule: byId[rows[i].scheduleId],
                  canMoveUp: i > 0,
                  canMoveDown: i < rows.length - 1,
                  onMove: (delta) =>
                      _moveOverlay(ref, rows[i].id, delta),
                ),
              if (rows.length < kMaxOverlaySchedules)
                Padding(
                  padding: const EdgeInsets.only(top: AppTokens.spaceXs),
                  child: GlassActionButton(
                    key: const Key('overlay-add-button'),
                    variant: GlassActionVariant.secondary,
                    icon: const Icon(Icons.add_outlined),
                    label: L10n.overlayAdd,
                    onPressed: () => _showOverlayEditor(context, ref),
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      AppTokens.spaceSm, AppTokens.spaceXs, AppTokens.spaceSm, 0),
                  child: Text(
                    L10n.overlayLimitReached,
                    style: AppTokens.microText.copyWith(color: muted),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

Future<void> _moveOverlay(WidgetRef ref, int id, int delta) async {
  final repo = ref.read(appRepositoryProvider);
  await repo.moveScheduleOverlay(id, delta);
  await AlarmService.replanAfterScheduleChange(repo);
}

class _OverlayRow extends ConsumerWidget {
  const _OverlayRow({
    super.key,
    required this.row,
    required this.schedule,
    required this.canMoveUp,
    required this.canMoveDown,
    required this.onMove,
  });

  final ScheduleOverlayRow row;
  final ShiftScheduleRow? schedule;
  final bool canMoveUp;
  final bool canMoveDown;
  final ValueChanged<int> onMove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = schedule?.name ?? '—';
    final label = row.label?.trim();
    final hasLabel = label != null && label.isNotEmpty;
    final parts = <String>[
      if (hasLabel) name,
      spanRangeLabel(row.startDate, row.endDate),
      if (!row.enabled) L10n.overlayDisabled,
    ];
    return GlassPressable(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: AppTokens.spaceSm),
        leading: const Icon(Icons.layers_outlined),
        title: Text(
          hasLabel ? label : name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          parts.join(' · '),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              key: Key('overlay-up-${row.id}'),
              tooltip: L10n.overlayMoveUp,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              iconSize: AppTokens.iconSm,
              onPressed: canMoveUp ? () => onMove(-1) : null,
              icon: const Icon(Icons.keyboard_arrow_up_rounded),
            ),
            IconButton(
              key: Key('overlay-down-${row.id}'),
              tooltip: L10n.overlayMoveDown,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              iconSize: AppTokens.iconSm,
              onPressed: canMoveDown ? () => onMove(1) : null,
              icon: const Icon(Icons.keyboard_arrow_down_rounded),
            ),
            GlassSwitch(
              key: Key('overlay-switch-${row.id}'),
              value: row.enabled,
              onChanged: (v) => _setOverlayEnabled(ref, row, v),
            ),
          ],
        ),
        onTap: () => _showOverlayEditor(context, ref, existing: row),
      ),
    );
  }

  Future<void> _setOverlayEnabled(
      WidgetRef ref, ScheduleOverlayRow row, bool v) async {
    final repo = ref.read(appRepositoryProvider);
    await repo.updateScheduleOverlay(
      row.id,
      label: row.label,
      color: row.color,
      enabled: v,
      startDate: row.startDate,
      endDate: row.endDate,
    );
    await AlarmService.replanAfterScheduleChange(repo);
  }
}

/// 编辑弹窗的返回值：保存成功 / 请求删除（删除还要再走一次确认）。
enum _OverlayEditorAction { saved, delete }

/// 添加 / 编辑一条叠加排班表。
Future<void> _showOverlayEditor(
  BuildContext context,
  WidgetRef ref, {
  ScheduleOverlayRow? existing,
}) async {
  final repo = ref.read(appRepositoryProvider);
  final schedules = await repo.listSchedules();
  final rows = await repo.listScheduleOverlays();
  if (!context.mounted) return;
  if (schedules.isEmpty) {
    showGlassSnack(context, L10n.overlayNoSchedules,
        icon: Icons.info_outline);
    return;
  }

  final usedByOthers = {
    for (final r in rows)
      if (r.id != existing?.id) r.scheduleId,
  };
  final currentId =
      ref.read(activeScheduleProvider).valueOrNull?.currentScheduleId;
  final options = [
    for (final s in schedules)
      if (!usedByOthers.contains(s.id)) s,
  ]..sort((a, b) {
      // 默认优先选「不是当前主方案」的那套：把当前方案叠在自己身上在绝大多数
      // 日子里等于没叠。选项仍保留全部（跨时段时它可能是别的那天的主方案）。
      final ac = a.id == currentId ? 1 : 0;
      final bc = b.id == currentId ? 1 : 0;
      if (ac != bc) return ac.compareTo(bc);
      return a.id.compareTo(b.id);
    });
  if (options.isEmpty) {
    showGlassSnack(context, L10n.overlayLimitReached,
        icon: Icons.info_outline);
    return;
  }

  final action = await showGlassDialog<_OverlayEditorAction>(
    context: context,
    builder: (_) => _OverlayEditorDialog(
      repo: repo,
      existing: existing,
      options: options,
    ),
  );
  if (action == _OverlayEditorAction.saved) {
    await AlarmService.replanAfterScheduleChange(repo);
    return;
  }
  if (action != _OverlayEditorAction.delete ||
      existing == null ||
      !context.mounted) {
    return;
  }

  // 删除确认放在编辑弹窗关掉之后另开一层：不在弹窗里再叠弹窗（路由栈 / 控制器
  // 生命周期容易互相打架）。
  final overlayName = (existing.label?.trim().isNotEmpty ?? false)
      ? existing.label!.trim()
      : (schedules
              .where((s) => s.id == existing.scheduleId)
              .map((s) => s.name)
              .firstOrNull ??
          '');
  final confirmed = await showGlassDialog<bool>(
    context: context,
    builder: (confirmContext) => GlassDialog(
      title: L10n.deleteOverlayTitle,
      content: Text(L10n.deleteOverlayContent(overlayName)),
      actions: [
        GlassActionButton(
          onPressed: dialogCloser(confirmContext),
          label: L10n.cancel,
        ),
        const SizedBox(width: 8),
        GlassActionButton(
          key: const Key('overlay-delete-confirm'),
          variant: GlassActionVariant.danger,
          onPressed: () => Navigator.of(confirmContext).pop(true),
          label: L10n.delete,
        ),
      ],
    ),
  );
  if (confirmed == true) {
    await repo.deleteScheduleOverlay(existing.id);
    await AlarmService.replanAfterScheduleChange(repo);
  }
}

class _OverlayEditorDialog extends StatefulWidget {
  const _OverlayEditorDialog({
    required this.repo,
    required this.existing,
    required this.options,
  });

  final AppRepository repo;
  final ScheduleOverlayRow? existing;
  final List<ShiftScheduleRow> options;

  @override
  State<_OverlayEditorDialog> createState() => _OverlayEditorDialogState();
}

class _OverlayEditorDialogState extends State<_OverlayEditorDialog> {
  late ShiftScheduleRow _picked;
  late final TextEditingController _labelCtrl;
  DateTime? _startDate;
  DateTime? _endDate;
  int? _color;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _picked = existing == null
        ? widget.options.first
        : widget.options.firstWhere(
            (s) => s.id == existing.scheduleId,
            orElse: () => widget.options.first,
          );
    _labelCtrl = TextEditingController(text: existing?.label ?? '');
    _startDate = existing?.startDate;
    _endDate = existing?.endDate;
    _color = existing?.color;
  }

  @override
  void dispose() {
    _labelCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final existing = widget.existing;
    if (_startDate != null &&
        _endDate != null &&
        dayNumber(_endDate!) < dayNumber(_startDate!)) {
      showGlassSnack(context, L10n.overlayRangeInvalid,
          icon: Icons.info_outline);
      return;
    }
    final label = _labelCtrl.text.trim();
    try {
      if (existing == null) {
        await widget.repo.addScheduleOverlay(
          scheduleId: _picked.id,
          label: label.isEmpty ? null : label,
          color: _color,
          startDate: _startDate,
          endDate: _endDate,
        );
      } else {
        await widget.repo.updateScheduleOverlay(
          existing.id,
          scheduleId: _picked.id,
          label: label.isEmpty ? null : label,
          color: _color,
          startDate: _startDate,
          endDate: _endDate,
          enabled: existing.enabled,
        );
      }
    } on StateError catch (e) {
      if (mounted) {
        final msg = e.message == 'overlay_duplicate'
            ? L10n.overlayDuplicate
            : e.message == 'overlay_schedule_missing'
                ? L10n.overlayNoSchedules
                : L10n.overlayLimitReached;
        showGlassSnack(context, msg, icon: Icons.info_outline);
      }
      return;
    }
    if (mounted) {
      Navigator.of(context).pop(_OverlayEditorAction.saved);
    }
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    return GlassDialog(
      title: existing == null
          ? L10n.overlayEditorAddTitle
          : L10n.overlayEditorEditTitle,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GlassValueRow(
            key: const Key('overlay-schedule-row'),
            label: L10n.overlayScheduleLabel,
            value: _picked.name,
            onTap: () async {
              final chosen = await showGlassOptionPicker<ShiftScheduleRow>(
                context,
                title: L10n.overlayScheduleLabel,
                options: widget.options,
                labelOf: (s) => s.name,
                selected: _picked,
              );
              if (chosen != null && mounted) setState(() => _picked = chosen);
            },
          ),
          const SizedBox(height: AppTokens.spaceSm),
          GlassField(
            label: L10n.overlayLabelField,
            isDense: true,
            child: TextField(
              key: const Key('overlay-label-field'),
              controller: _labelCtrl,
              maxLength: 12,
              decoration: glassInputDecoration(context).copyWith(
                hintText: L10n.overlayLabelHint,
                counterText: '',
              ),
            ),
          ),
          const SizedBox(height: AppTokens.spaceSm),
          GlassValueRow(
            key: const Key('overlay-color-row'),
            label: L10n.overlayColorLabel,
            value: _color == null
                ? L10n.overlayColorFollowShift
                : '#${(_color! & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}',
            mutedValue: _color == null,
            onTap: () async {
              final chosen = await showShiftColorPicker(
                context,
                current: _color ?? 0xFF5B7FFF,
                title: L10n.overlayColorLabel,
              );
              if (chosen != null && mounted) setState(() => _color = chosen);
            },
            trailing: _color == null
                ? null
                : IconButton(
                    key: const Key('overlay-color-clear'),
                    onPressed: () => setState(() => _color = null),
                    icon: const Icon(Icons.close_outlined),
                    iconSize: AppTokens.iconSm,
                    color: AppTokens.inkMuted(context),
                  ),
          ),
          const SizedBox(height: AppTokens.spaceSm),
          _overlayDateRow(
            context,
            key: const Key('overlay-from-row'),
            label: L10n.spanFrom,
            value: _startDate,
            emptyText: L10n.spanUnbounded,
            onChanged: (d) => setState(() => _startDate = d),
          ),
          const SizedBox(height: AppTokens.spaceSm),
          _overlayDateRow(
            context,
            key: const Key('overlay-to-row'),
            label: L10n.spanTo,
            value: _endDate,
            emptyText: L10n.spanForever,
            onChanged: (d) => setState(() => _endDate = d),
          ),
        ],
      ),
      actions: [
        if (existing != null) ...[
          GlassActionButton(
            key: const Key('overlay-delete-button'),
            variant: GlassActionVariant.danger,
            label: L10n.delete,
            onPressed: () =>
                Navigator.of(context).pop(_OverlayEditorAction.delete),
          ),
          const SizedBox(width: 8),
        ],
        GlassActionButton(
          onPressed: dialogCloser(context),
          label: L10n.cancel,
        ),
        const SizedBox(width: 8),
        GlassActionButton(
          key: const Key('overlay-save-button'),
          variant: GlassActionVariant.primary,
          label: L10n.save,
          onPressed: _save,
        ),
      ],
    );
  }
}

Widget _overlayDateRow(
  BuildContext context, {
  Key? key,
  required String label,
  required DateTime? value,
  required String emptyText,
  required ValueChanged<DateTime?> onChanged,
}) {
  final muted = AppTokens.inkMuted(context);
  return GlassValueRow(
    key: key,
    label: label,
    value: value == null ? emptyText : L10n.monthDay(value),
    mutedValue: value == null,
    onTap: () async {
      final picked = await showGlassDatePicker(
        context,
        initialDate: value ?? dateOnly(appNow()),
      );
      if (picked != null) onChanged(picked);
    },
    trailing: value == null
        ? null
        : IconButton(
            onPressed: () => onChanged(null),
            icon: const Icon(Icons.close_outlined),
            iconSize: AppTokens.iconSm,
            color: muted,
          ),
  );
}
