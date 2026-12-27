// app/lib/features/salary/salary_sheets.dart
//
// 工资计算的三个录入弹层（v0.15.4）：
//   · 时薪 / 日薪：某天补记工时（写进 `ShiftDayExtras` 的加班行，与日历共用同一条
//     记录；日薪制里「出勤一天」就是记一条等于日标准工时的时长）；
//   · 计件：某天某工序记件数（写进 `SalaryPieceEntries`，单价取工序当前单价做
//     快照；改已有记录只改件数与备注）；
//   · 日期性质覆盖：某天手动指定工作日 / 休息日 / 法定节假日（写进 prefs 的
//     `salaryDayOverrides`）。
//
// 三个弹层都走 `showGlassSheet` + `GlassSheetPanel`（把手只有外壳那一处，见
// `glass_sheet_handle_guard_test`）；备注框按 `viewInsets.bottom` 整块顶起（AGENTS
// 第 6 条：底部弹层里的输入框只夹高度没用）。
import 'package:flutter/material.dart';

import '../../core/app_icons.dart';
import '../../core/design_tokens.dart';
import '../../core/l10n.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/glass_action_button.dart';
import '../../core/widgets/glass_choice_chip.dart';
import '../../core/widgets/glass_dialog.dart';
import '../../core/widgets/glass_field.dart';
import '../../core/widgets/glass_input.dart';
import '../../core/widgets/glass_pickers.dart';
import '../../core/widgets/glass_pill.dart';
import '../../core/widgets/glass_sheet_header.dart';
import '../../core/widgets/glass_sheet_panel.dart';
import '../../core/widgets/glass_value_row.dart';
import '../../domain/piece_work.dart';
import '../../domain/salary_calc.dart';

/// 时薪 / 日薪补记弹层的结果：`clear` = 清掉当天记录；否则是分钟数与备注。
class SalaryTimeResult {
  const SalaryTimeResult.minutes(this.minutes, {this.note}) : clear = false;
  const SalaryTimeResult.clear()
      : minutes = 0,
        clear = true,
        note = null;
  final int minutes;
  final String? note;
  final bool clear;
}

/// 弹出「补记工时」弹层。返回 null = 取消。
Future<SalaryTimeResult?> showSalaryTimeSheet(
  BuildContext context, {
  required DateTime day,
  int existingMinutes = 0,
  String? existingNote,
  bool dailyMode = false,
  int standardMinutes = 480,
}) {
  return showGlassSheet<SalaryTimeResult>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => _SalaryTimeSheet(
      initialDay: day,
      existingMinutes: existingMinutes,
      existingNote: existingNote,
      dailyMode: dailyMode,
      standardMinutes: standardMinutes,
    ),
  );
}

class _SalaryTimeSheet extends StatefulWidget {
  const _SalaryTimeSheet({
    required this.initialDay,
    required this.existingMinutes,
    required this.existingNote,
    required this.dailyMode,
    required this.standardMinutes,
  });

  final DateTime initialDay;
  final int existingMinutes;
  final String? existingNote;
  final bool dailyMode;
  final int standardMinutes;

  @override
  State<_SalaryTimeSheet> createState() => _SalaryTimeSheetState();
}

class _SalaryTimeSheetState extends State<_SalaryTimeSheet> {
  late int _minutes;
  late final TextEditingController _noteCtrl;

  @override
  void initState() {
    super.initState();
    final fallback = widget.dailyMode ? widget.standardMinutes : 480;
    _minutes = widget.existingMinutes > 0 ? widget.existingMinutes : fallback;
    _noteCtrl = TextEditingController(text: widget.existingNote ?? '');
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  void _step(int delta) => setState(() {
        _minutes = (_minutes + delta).clamp(30, 1440);
      });

  SalaryTimeResult _result() {
    final note = _noteCtrl.text.trim();
    return SalaryTimeResult.minutes(_minutes,
        note: note.isEmpty ? null : note);
  }

  @override
  Widget build(BuildContext context) {
    final muted = AppTokens.inkMuted(context);
    final primary = Theme.of(context).colorScheme.primary;
    final quick = widget.dailyMode
        ? <(int, String)>[
            (widget.standardMinutes, L10n.salaryDaysLabel),
            ((widget.standardMinutes ~/ 2).clamp(30, 1440), L10n.halfDay),
            (120, L10n.durationText(120)),
          ]
        : <(int, String)>[
            (240, L10n.durationText(240)),
            (480, L10n.durationText(480)),
            (600, L10n.durationText(600)),
            (720, L10n.durationText(720)),
          ];
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: GlassSheetPanel(
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GlassSheetHeader(
                title: L10n.salaryAddRecord,
                subtitle: L10n.monthDayWeekday(widget.initialDay),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(AppTokens.spaceLg,
                      AppTokens.spaceSm, AppTokens.spaceLg, AppTokens.spaceLg),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(L10n.salaryTimeHint,
                          style: AppTokens.microText.copyWith(color: muted)),
                      const SizedBox(height: AppTokens.spaceMd),
                      Wrap(
                        spacing: AppTokens.spaceSm,
                        runSpacing: AppTokens.spaceSm,
                        children: [
                          for (final (m, label) in quick)
                            GlassChoiceChip(
                              label: label,
                              color: primary,
                              selected: _minutes == m,
                              onTap: () => setState(() => _minutes = m),
                            ),
                        ],
                      ),
                      const SizedBox(height: AppTokens.spaceLg),
                      Row(
                        children: [
                          GlassPill(
                            onTap: () => _step(-30),
                            child: const AppIcon(AppIcons.remove),
                          ),
                          Expanded(
                            child: Center(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  widget.dailyMode &&
                                          _minutes == widget.standardMinutes
                                      ? L10n.salaryDaysLabel
                                      : L10n.durationText(_minutes),
                                  style: AppTokens.sectionTitle,
                                ),
                              ),
                            ),
                          ),
                          GlassPill(
                            onTap: () => _step(30),
                            child: const AppIcon(AppIcons.add),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppTokens.spaceLg),
                      GlassField(
                        label: L10n.note,
                        child: TextField(
                          controller: _noteCtrl,
                          maxLength: 40,
                          maxLines: 1,
                          textInputAction: TextInputAction.done,
                          style: AppTokens.rowPrimary,
                          decoration: glassInputDecoration(context)
                              .copyWith(counterText: ''),
                        ),
                      ),
                      const SizedBox(height: AppTokens.spaceLg),
                      Wrap(
                        alignment: WrapAlignment.end,
                        spacing: AppTokens.spaceSm,
                        runSpacing: AppTokens.spaceSm,
                        children: [
                          if (widget.existingMinutes > 0)
                            GlassActionButton(
                              variant: GlassActionVariant.danger,
                              label: L10n.clear,
                              onPressed: () => Navigator.pop(
                                  context, const SalaryTimeResult.clear()),
                            ),
                          GlassActionButton(
                            variant: GlassActionVariant.primary,
                            label: L10n.confirm,
                            onPressed: () =>
                                Navigator.pop(context, _result()),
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

/// 计件弹层的结果。
class SalaryPieceResult {
  const SalaryPieceResult({
    required this.day,
    required this.process,
    required this.count,
    this.note,
  });
  final DateTime day;

  /// 新记录用选中的工序；编辑已有记录时传 null（不动名称与单价快照）。
  final PieceProcess? process;
  final int count;
  final String? note;
}

/// 弹出计件记录弹层。返回 null = 取消。
Future<SalaryPieceResult?> showSalaryPieceSheet(
  BuildContext context, {
  required DateTime initialDay,
  required List<PieceProcess> processes,
  PieceEntry? existing,
}) {
  return showGlassSheet<SalaryPieceResult>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => _SalaryPieceSheet(
      initialDay: initialDay,
      processes: processes,
      existing: existing,
    ),
  );
}

class _SalaryPieceSheet extends StatefulWidget {
  const _SalaryPieceSheet({
    required this.initialDay,
    required this.processes,
    required this.existing,
  });

  final DateTime initialDay;
  final List<PieceProcess> processes;
  final PieceEntry? existing;

  @override
  State<_SalaryPieceSheet> createState() => _SalaryPieceSheetState();
}

class _SalaryPieceSheetState extends State<_SalaryPieceSheet> {
  late DateTime _day;
  int? _processIndex;
  late int _count;
  late final TextEditingController _noteCtrl;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _day = e != null
        ? DateTime.fromMillisecondsSinceEpoch(
            e.day * Duration.millisecondsPerDay,
            isUtc: true)
        : widget.initialDay;
    _count = e?.count ?? 1;
    _noteCtrl = TextEditingController(text: e?.note ?? '');
    if (e == null && widget.processes.isNotEmpty) _processIndex = 0;
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDay() async {
    final picked = await showGlassDatePicker(context, initialDate: _day);
    if (picked != null && mounted) setState(() => _day = picked);
  }

  void _step(int delta) => setState(() {
        _count = (_count + delta).clamp(1, 99999);
      });

  void _submit() {
    final e = widget.existing;
    final note = _noteCtrl.text.trim();
    if (e != null) {
      Navigator.pop(
        context,
        SalaryPieceResult(
          day: _day,
          process: null,
          count: _count,
          note: note.isEmpty ? null : note,
        ),
      );
      return;
    }
    final idx = _processIndex;
    if (idx == null || idx < 0 || idx >= widget.processes.length) return;
    Navigator.pop(
      context,
      SalaryPieceResult(
        day: _day,
        process: widget.processes[idx],
        count: _count,
        note: note.isEmpty ? null : note,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final muted = AppTokens.inkMuted(context);
    final primary = Theme.of(context).colorScheme.primary;
    final e = widget.existing;
    final unitPrice = e != null
        ? e.unitPriceCents
        : (_processIndex != null
            ? widget.processes[_processIndex!].unitPriceCents
            : 0);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: GlassSheetPanel(
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GlassSheetHeader(
                title: e != null ? L10n.salaryEditRecord : L10n.salaryAddRecord,
                subtitle: e != null
                    ? e.processName
                    : (widget.processes.isEmpty
                        ? null
                        : L10n.monthDayWeekday(_day)),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(AppTokens.spaceLg,
                      AppTokens.spaceSm, AppTokens.spaceLg, AppTokens.spaceLg),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (e == null &&
                          widget.processes.isEmpty) ...[
                        Text(L10n.salaryProcessEmpty,
                            style: AppTokens.rowSecondary
                                .copyWith(color: muted)),
                      ] else ...[
                        if (e == null) ...[
                          GlassValueRow(
                            key: const Key('salary-piece-day'),
                            label: L10n.salaryDate,
                            value: L10n.monthDayWeekday(_day),
                            onTap: _pickDay,
                          ),
                          const SizedBox(height: AppTokens.spaceMd),
                          Text(L10n.salaryProcess,
                              style: AppTokens.labelSecondary
                                  .copyWith(color: muted)),
                          const SizedBox(height: AppTokens.spaceXs),
                          Wrap(
                            spacing: AppTokens.spaceSm,
                            runSpacing: AppTokens.spaceSm,
                            children: [
                              for (var i = 0;
                                  i < widget.processes.length;
                                  i++)
                                GlassChoiceChip(
                                  label: widget.processes[i].name,
                                  color: primary,
                                  selected: _processIndex == i,
                                  onTap: () =>
                                      setState(() => _processIndex = i),
                                ),
                            ],
                          ),
                          const SizedBox(height: AppTokens.spaceLg),
                        ],
                        Text(L10n.salaryCount(_count),
                            textAlign: TextAlign.center,
                            style: AppTokens.labelSecondary
                                .copyWith(color: muted)),
                        const SizedBox(height: AppTokens.spaceXs),
                        Row(
                          children: [
                            GlassPill(
                              key: const Key('salary-piece-minus'),
                              onTap: () => _step(-1),
                              child: const AppIcon(AppIcons.remove),
                            ),
                            Expanded(
                              child: Center(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text('$_count',
                                      key: const Key('salary-piece-count'),
                                      style: AppTokens.sectionTitle),
                                ),
                              ),
                            ),
                            GlassPill(
                              key: const Key('salary-piece-plus'),
                              onTap: () => _step(1),
                              child: const AppIcon(AppIcons.add),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppTokens.spaceSm),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              L10n.salaryAmountPreview,
                              style: AppTokens.labelSecondary
                                  .copyWith(color: muted),
                            ),
                            const SizedBox(width: AppTokens.spaceSm),
                            Text(
                              formatYuan(unitPrice * _count),
                              key: const Key('salary-piece-amount'),
                              style: AppTokens.labelStrong.copyWith(
                                  fontFeatures: AppTokens.tabularFigures),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppTokens.spaceMd),
                        GlassField(
                          label: L10n.salaryNoteOptional,
                          child: TextField(
                            controller: _noteCtrl,
                            maxLength: 40,
                            maxLines: 1,
                            textInputAction: TextInputAction.done,
                            style: AppTokens.rowPrimary,
                            decoration: glassInputDecoration(context)
                                .copyWith(counterText: ''),
                          ),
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
                          if (e != null || widget.processes.isNotEmpty)
                            GlassActionButton(
                              key: const Key('salary-piece-save'),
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

/// 日期性质覆盖弹层的结果：`clear` = 清掉这天的覆盖。
class SalaryOverrideResult {
  const SalaryOverrideResult(this.day, this.kind) : clear = false;
  const SalaryOverrideResult.clear(this.day)
      : kind = null,
        clear = true;
  final DateTime day;
  final SalaryDayKind? kind;
  final bool clear;
}

/// 弹出「日期性质覆盖」弹层。返回 null = 取消。
Future<SalaryOverrideResult?> showSalaryOverrideSheet(
  BuildContext context, {
  required DateTime initialDay,
  SalaryDayKind? initialKind,
}) {
  return showGlassSheet<SalaryOverrideResult>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => _SalaryOverrideSheet(
      initialDay: initialDay,
      initialKind: initialKind,
    ),
  );
}

class _SalaryOverrideSheet extends StatefulWidget {
  const _SalaryOverrideSheet({
    required this.initialDay,
    required this.initialKind,
  });

  final DateTime initialDay;
  final SalaryDayKind? initialKind;

  @override
  State<_SalaryOverrideSheet> createState() => _SalaryOverrideSheetState();
}

class _SalaryOverrideSheetState extends State<_SalaryOverrideSheet> {
  late DateTime _day;
  late SalaryDayKind _kind;

  @override
  void initState() {
    super.initState();
    _day = widget.initialDay;
    _kind = widget.initialKind ?? SalaryDayKind.workday;
  }

  Future<void> _pickDay() async {
    final picked = await showGlassDatePicker(context, initialDate: _day);
    if (picked != null && mounted) setState(() => _day = picked);
  }

  @override
  Widget build(BuildContext context) {
    final muted = AppTokens.inkMuted(context);
    final primary = Theme.of(context).colorScheme.primary;
    String labelOf(SalaryDayKind k) => switch (k) {
          SalaryDayKind.workday => L10n.salaryDayKindWorkday,
          SalaryDayKind.restday => L10n.salaryDayKindRest,
          SalaryDayKind.statutoryHoliday => L10n.salaryDayKindStatutory,
        };
    return GlassSheetPanel(
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GlassSheetHeader(title: L10n.salaryOverridesTitle),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(AppTokens.spaceLg,
                    AppTokens.spaceSm, AppTokens.spaceLg, AppTokens.spaceLg),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(L10n.salaryDayKindOverrideHint,
                        style: AppTokens.microText.copyWith(color: muted)),
                    const SizedBox(height: AppTokens.spaceMd),
                    GlassValueRow(
                      key: const Key('salary-override-day'),
                      label: L10n.salaryDate,
                      value: L10n.monthDayWeekday(_day),
                      onTap: _pickDay,
                    ),
                    const SizedBox(height: AppTokens.spaceMd),
                    Text(L10n.salaryOverrideDayKind,
                        style:
                            AppTokens.labelSecondary.copyWith(color: muted)),
                    const SizedBox(height: AppTokens.spaceXs),
                    Wrap(
                      spacing: AppTokens.spaceSm,
                      runSpacing: AppTokens.spaceSm,
                      children: [
                        for (final k in SalaryDayKind.values)
                          GlassChoiceChip(
                            key: Key('salary-override-kind-${k.name}'),
                            label: labelOf(k),
                            color: k == SalaryDayKind.statutoryHoliday
                                ? AppTokens.holiday
                                : primary,
                            selected: _kind == k,
                            onTap: () => setState(() => _kind = k),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppTokens.spaceLg),
                    Wrap(
                      alignment: WrapAlignment.end,
                      spacing: AppTokens.spaceSm,
                      runSpacing: AppTokens.spaceSm,
                      children: [
                        if (widget.initialKind != null)
                          GlassActionButton(
                            variant: GlassActionVariant.danger,
                            label: L10n.clear,
                            onPressed: () => Navigator.pop(
                                context, SalaryOverrideResult.clear(_day)),
                          ),
                        GlassActionButton(
                          key: const Key('salary-override-save'),
                          variant: GlassActionVariant.primary,
                          label: L10n.confirm,
                          onPressed: () => Navigator.pop(
                              context, SalaryOverrideResult(_day, _kind)),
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
    );
  }
}
