// app/lib/features/salary/salary_screen.dart
//
// 工资计算页（v0.15.4，支持者功能）：按月 / 按年看某段期间估算的应发、到手、
// 明细、工时概览与计算口径；时薪 / 日薪 / 计件另列「计薪记录」，点一条可改。
//
// 数据全部现算（`domain/salary_calc.dart` 的 `salaryForCalendarMonth`），不落
// 结果表；排班、请假加班、法定节假日、逐日覆盖与计件记录都是唯一来源。配置与
// 逐日覆盖在 `appSettingsProvider` 里（prefs JSON），计件记录在 Drift 两张表里。
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/clock.dart';
import '../../core/design_tokens.dart';
import '../../core/glass/glass.dart';
import '../../core/haptics.dart';
import '../../core/l10n.dart';
import '../../core/widgets/centered_content.dart';
import '../../core/widgets/glass_action_button.dart';
import '../../core/widgets/glass_dialog.dart';
import '../../core/widgets/glass_loading.dart';
import '../../core/widgets/glass_pickers.dart';
import '../../core/widgets/glass_pressable.dart';
import '../../core/widgets/glass_snackbar.dart';
import '../../data/app_repository.dart';
import '../../domain/day_extra.dart';
import '../../domain/piece_work.dart';
import '../../domain/salary_calc.dart';
import '../../domain/salary_config.dart';
import '../../domain/salary_export.dart';
import '../../domain/schedule_chain.dart';
import '../../domain/shift_rotation.dart';
import '../../state/app_settings.dart';
import '../backup/backup_io.dart';
import '../stats/stats_period_header.dart';
import '../stats/stats_section_header.dart';
import 'salary_sheets.dart';
import 'salary_cards.dart';
import 'salary_reconcile_cards.dart';
import 'salary_settings_screen.dart';
import 'salary_widgets.dart';

class SalaryScreen extends ConsumerStatefulWidget {
  const SalaryScreen({super.key, this.initialYearMode = false});

  /// 打开时直接进年视图 —— 只给视觉工装的屏单用。生产路径从月视图进。
  @visibleForTesting
  final bool initialYearMode;

  @override
  ConsumerState<SalaryScreen> createState() => _SalaryScreenState();
}

class _SalaryScreenState extends ConsumerState<SalaryScreen> {
  late DateTime _month;
  late int _year;
  late bool _yearMode;

  @override
  void initState() {
    super.initState();
    final n = appNow();
    _month = DateTime(n.year, n.month, 1);
    _year = n.year;
    _yearMode = widget.initialYearMode;
  }

  DateTime get _periodFrom => _yearMode ? DateTime(_year, 1, 1) : _month;
  DateTime get _periodTo =>
      _yearMode ? DateTime(_year, 12, 31) : DateTime(_month.year, _month.month + 1, 0);

  void _setPeriod({DateTime? month, int? year}) {
    final changed = year != null ? year != _year : month != _month;
    if (!changed) return;
    setState(() {
      if (year != null) {
        _year = year;
      } else {
        _month = month!;
      }
    });
    Haptics.select();
  }

  void _prev() {
    if (_yearMode) {
      _setPeriod(year: _year - 1);
    } else {
      _setPeriod(month: DateTime(_month.year, _month.month - 1, 1));
    }
  }

  void _next() {
    if (_yearMode) {
      _setPeriod(year: _year + 1);
    } else {
      _setPeriod(month: DateTime(_month.year, _month.month + 1, 1));
    }
  }

  void _today() {
    final n = appNow();
    final month = DateTime(n.year, n.month, 1);
    if (month == _month && n.year == _year) return;
    setState(() {
      _month = month;
      _year = n.year;
    });
    Haptics.select();
  }

  Future<void> _pickMonth() async {
    final picked = await showGlassMonthPicker(context, initialMonth: _month);
    if (!mounted || picked == null) return;
    _setPeriod(month: DateTime(picked.year, picked.month, 1));
  }

  Future<void> _pickYear() async {
    final picked = await showGlassYearPicker(context, initialYear: _year);
    if (!mounted || picked == null) return;
    _setPeriod(year: picked);
  }

  void _switchMode(int index) {
    setState(() {
      _yearMode = index == 1;
      if (_yearMode) _year = _month.year;
    });
  }

  @override
  Widget build(BuildContext context) {
    final config = parseSalaryConfig(
        ref.watch(appSettingsProvider.select((s) => s.salaryConfigJson)));
    final overrides = salaryDayOverridesFromJson(
        ref.watch(appSettingsProvider.select((s) => s.salaryDayOverridesJson)));
    final schedules = ref.watch(activeScheduleProvider);
    final extras = ref.watch(dayExtrasProvider).valueOrNull ??
        const <int, Map<int, DayExtra>>{};
    final pieces = ref.watch(pieceEntriesProvider).valueOrNull ??
        const <PieceEntry>[];
    final processes = ref.watch(pieceProcessesProvider).valueOrNull ??
        const <PieceProcess>[];
    final chain = schedules.valueOrNull?.chain;
    final loading = schedules.isLoading && chain == null;

    SalaryResult result;
    List<SalaryResult>? yearMonths;
    if (_yearMode) {
      yearMonths = <SalaryResult>[
        for (var m = 1; m <= 12; m++)
          salaryForCalendarMonth(
            config: config,
            month: DateTime.utc(_year, m, 1),
            chain: chain,
            extras: extras,
            dayOverrides: overrides,
            pieceEntries: pieces,
          ),
      ];
      result = combineSalaryResults(yearMonths);
    } else {
      result = salaryForCalendarMonth(
        config: config,
        month: _month,
        chain: chain,
        extras: extras,
        dayOverrides: overrides,
        pieceEntries: pieces,
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(L10n.salaryTitle),
        ),
        actions: [
          IconButton(
            key: const Key('salary-export-button'),
            tooltip: L10n.salaryExportTitle,
            icon: const Icon(Icons.file_download_outlined),
            onPressed: config.isConfigured ? () => _openExport(config, result) : null,
          ),
          IconButton(
            key: const Key('salary-settings-button'),
            tooltip: L10n.salarySettingsTitle,
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                  builder: (_) => SalarySettingsScreen(initialConfig: config)),
            ),
          ),
        ],
      ),
      body: loading
          ? const GlassLoading()
          : CenteredContent(
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  16,
                  8,
                  16,
                  MediaQuery.paddingOf(context).bottom + 24,
                ),
                children: [
                  StatsPeriodHeader(
                    yearMode: _yearMode,
                    title: _yearMode
                        ? L10n.statsYearLabel(_year)
                        : L10n.yearMonth(_month),
                    onModeChanged: _switchMode,
                    onPrev: _prev,
                    onNext: _next,
                    onPickPeriod: _yearMode ? _pickYear : _pickMonth,
                    onExport: () => _openExport(config, result),
                    onToday: _today,
                  ),
                  const SizedBox(height: AppTokens.spaceMd),
                  if (!config.isConfigured)
                    const SalaryNoConfigCard()
                  else ...[
                    SalarySummaryCard(config: config, result: result),
                    if (result.warnings.isNotEmpty) ...[
                      const SizedBox(height: AppTokens.spaceMd),
                      SalaryWarningsCard(result: result),
                    ],
                    const SizedBox(height: AppTokens.spaceMd),
                    if (_yearMode)
                      SalaryYearReconcileCard(
                          year: _year, months: yearMonths!)
                    else
                      SalaryMonthlyChangesCard(
                        year: _month.year,
                        month: _month.month,
                        config: config,
                        estimatedGrossCents: result.grossBeforeTaxCents,
                      ),
                    const SizedBox(height: AppTokens.spaceMd),
                    SalaryLinesCard(
                        result: result, shownItems: config.shownItems),
                    if (config.mode != SalaryPayMode.piece &&
                        result.hoursLines.isNotEmpty &&
                        salaryItemShown(config.shownItems, 'hours')) ...[
                      const SizedBox(height: AppTokens.spaceMd),
                      SalaryHoursCard(result: result),
                    ],
                    if (config.mode == SalaryPayMode.hourly ||
                        config.mode == SalaryPayMode.daily) ...[
                      const SizedBox(height: AppTokens.spaceMd),
                      _timeRecordsCard(context, config, result, extras, chain),
                    ],
                    if (config.mode == SalaryPayMode.piece) ...[
                      const SizedBox(height: AppTokens.spaceMd),
                      _pieceRecordsCard(context, result, processes),
                    ],
                    const SizedBox(height: AppTokens.spaceMd),
                    _overridesCard(context, overrides),
                    const SizedBox(height: AppTokens.spaceMd),
                    SalaryMethodCard(config: config),
                  ],
                ],
              ),
            ),
    );
  }

  // ── 时薪 / 日薪：计薪记录（点一天补记时长 / 出勤） ─────────────────────────

  Widget _timeRecordsCard(
    BuildContext context,
    SalaryConfig config,
    SalaryResult result,
    DayExtrasByDay extras,
    ScheduleChain? chain,
  ) {
    final primary = Theme.of(context).colorScheme.primary;
    final muted = AppTokens.inkMuted(context);
    final daily = config.mode == SalaryPayMode.daily;
    final rows = [
      for (final f in result.days)
        if (f.payCents != 0 || f.extraOvertimeMinutes > 0)
          f,
    ]..sort((a, b) => b.day.compareTo(a.day));
    return GlassTile(
      padding: const EdgeInsets.all(AppTokens.spaceLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StatsSectionHeader(
            icon: Icons.event_note_outlined,
            title: L10n.salaryRecords,
            iconColor: primary,
            trailing: GlassActionButton(
              key: const Key('salary-add-time'),
              label: L10n.salaryAddEntry,
              icon: const Icon(Icons.add_outlined),
              onPressed: () => _addTimeRecord(context, config, extras, chain),
            ),
          ),
          const SizedBox(height: AppTokens.spaceXs),
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppTokens.spaceXs),
              child: Text(
                daily ? L10n.salaryWarnNoDays : L10n.salaryWarnNoHours,
                style: AppTokens.microText.copyWith(color: muted),
              ),
            )
          else
            for (final f in rows)
              _timeRecordRow(context, config, f, extras, chain),
          const SizedBox(height: AppTokens.spaceXs),
          Text(L10n.salaryHoursQuickAdd,
              style: AppTokens.microText.copyWith(color: muted)),
        ],
      ),
    );
  }

  Widget _timeRecordRow(
    BuildContext context,
    SalaryConfig config,
    SalaryDayFact f,
    DayExtrasByDay extras,
    ScheduleChain? chain,
  ) {
    final primary = Theme.of(context).colorScheme.primary;
    final muted = AppTokens.inkMuted(context);
    final extra = _extraOn(extras, chain, f.date);
    final mins = f.totalWorkedMinutes;
    final kindLabel = switch (f.kind) {
      SalaryDayKind.workday => L10n.salaryDayKindWorkday,
      SalaryDayKind.restday => L10n.salaryDayKindRest,
      SalaryDayKind.statutoryHoliday => L10n.salaryDayKindStatutory,
    };
    return GlassPressable(
      key: Key('salary-time-row-${f.day}'),
      onTap: () async {
        final res = await showSalaryTimeSheet(
          context,
          day: f.date,
          existingMinutes: f.extraOvertimeMinutes,
          existingNote: extra?.overtimeNote,
          dailyMode: config.mode == SalaryPayMode.daily,
          standardMinutes: config.dailyStandardMinutes,
        );
        if (!mounted || res == null) return;
        await _applyTimeRecord(res, f.date, chain, f.extraOvertimeMinutes > 0);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppTokens.spaceSm),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${L10n.monthDayWeekday(f.date)} · $kindLabel',
                      style: AppTokens.rowPrimary),
                  const SizedBox(height: AppTokens.gapHair),
                  Text(
                    config.mode == SalaryPayMode.daily
                        ? L10n.salaryDays(1)
                        : L10n.durationText(mins),
                    style: AppTokens.microText.copyWith(color: muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppTokens.spaceSm),
            Text(
              formatYuan(f.payCents),
              style: AppTokens.labelStrong.copyWith(color: primary),
            ),
          ],
        ),
      ),
    );
  }

  DayExtra? _extraOn(DayExtrasByDay extras, ScheduleChain? chain, DateTime d) {
    final n = dayNumber(d);
    final byDay = extras[n];
    if (byDay == null) return null;
    final sid = chain?.scheduleIdOn(d);
    if (sid != null && byDay.containsKey(sid)) return byDay[sid];
    for (final e in byDay.values) {
      if (e.overtimeMinutes > 0) return e;
    }
    return null;
  }

  int _scheduleIdFor(ScheduleChain? chain, DateTime d) =>
      chain?.scheduleIdOn(d) ?? 0;

  Future<void> _addTimeRecord(
    BuildContext context,
    SalaryConfig config,
    DayExtrasByDay extras,
    ScheduleChain? chain,
  ) async {
    final now = dateOnly(appNow());
    final from = _periodFrom;
    final to = _periodTo;
    final inPeriod = !now.isBefore(from) && !now.isAfter(to);
    final day = inPeriod ? now : from;
    final res = await showSalaryTimeSheet(
      context,
      day: day,
      dailyMode: config.mode == SalaryPayMode.daily,
      standardMinutes: config.dailyStandardMinutes,
    );
    if (!mounted || res == null) return;
    await _applyTimeRecord(res, day, chain, false, extras: extras);
  }

  Future<void> _applyTimeRecord(
    SalaryTimeResult res,
    DateTime day,
    ScheduleChain? chain,
    bool hasExisting, {
    DayExtrasByDay extras = const <int, Map<int, DayExtra>>{},
  }) async {
    final repo = ref.read(appRepositoryProvider);
    final n = dayNumber(day);
    final sid = _scheduleIdFor(chain, day);
    if (res.clear) {
      final existingSid = _existingOvertimeSid(extras, n, sid);
      await repo.clearDayExtra(n, DayExtraKind.overtime, scheduleId: existingSid);
    } else {
      await repo.setDayExtra(n, DayExtraKind.overtime, res.minutes,
          scheduleId: sid, note: res.note);
    }
    Haptics.commit();
    if (!mounted) return;
    showGlassSnack(context,
        res.clear ? L10n.salaryRecordDeleted : L10n.salaryRecordSaved,
        icon: Icons.check_circle_outline);
  }

  int _existingOvertimeSid(DayExtrasByDay extras, int day, int fallback) {
    final byDay = extras[day];
    if (byDay == null) return fallback;
    for (final e in byDay.entries) {
      if (e.value.overtimeMinutes > 0) return e.key;
    }
    return fallback;
  }

  // ── 计件：记录列表 + 记一笔 ───────────────────────────────────────────────

  Widget _pieceRecordsCard(
    BuildContext context,
    SalaryResult result,
    List<PieceProcess> processes,
  ) {
    final primary = Theme.of(context).colorScheme.primary;
    final muted = AppTokens.inkMuted(context);
    final entries = result.pieceEntries;
    return GlassTile(
      padding: const EdgeInsets.all(AppTokens.spaceLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StatsSectionHeader(
            icon: Icons.inventory_2_outlined,
            title: L10n.salaryRecords,
            iconColor: primary,
            trailing: GlassActionButton(
              key: const Key('salary-add-piece'),
              label: L10n.salaryAddEntry,
              icon: const Icon(Icons.add_outlined),
              onPressed: () => _addPieceRecord(
                  processes, entries.isEmpty ? null : entries.last.day),
            ),
          ),
          const SizedBox(height: AppTokens.spaceXs),
          if (entries.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppTokens.spaceXs),
              child: Text(
                processes.isEmpty
                    ? L10n.salaryProcessEmpty
                    : L10n.salaryNoRecords,
                style: AppTokens.microText.copyWith(color: muted),
              ),
            )
          else
            for (final e in entries.reversed)
              _pieceRow(context, e, processes),
          if (processes.isEmpty) ...[
            const SizedBox(height: AppTokens.spaceSm),
            GlassActionButton(
              label: L10n.salaryProcessAdd,
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SalarySettingsScreen()),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _pieceRow(
      BuildContext context, PieceEntry e, List<PieceProcess> processes) {
    final muted = AppTokens.inkMuted(context);
    final d = DateTime.fromMillisecondsSinceEpoch(
        e.day * Duration.millisecondsPerDay,
        isUtc: true);
    return GlassPressable(
      key: Key('salary-piece-row-${e.id ?? e.day}'),
      onTap: () async => _editPieceRecord(e, processes),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppTokens.spaceSm),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${L10n.monthDayWeekday(d)} · ${e.processName}',
                      style: AppTokens.rowPrimary),
                  const SizedBox(height: AppTokens.gapHair),
                  Text(
                    '${L10n.salaryCount(e.count)} × ${formatYuan(e.unitPriceCents)}'
                    '${(e.note ?? '').isEmpty ? '' : ' · ${e.note}'}',
                    style: AppTokens.microText.copyWith(color: muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppTokens.spaceSm),
            Text(
              formatYuan(e.amountCents),
              style: AppTokens.labelStrong
                  .copyWith(fontFeatures: AppTokens.tabularFigures),
            ),
            const SizedBox(width: AppTokens.spaceXs),
            IconButton(
              key: Key('salary-piece-delete-${e.id ?? e.day}'),
              tooltip: L10n.delete,
              icon: const Icon(Icons.delete_outline),
              iconSize: AppTokens.iconSm,
              onPressed: () => _deletePieceRecord(e),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addPieceRecord(
      List<PieceProcess> processes, int? lastDay) async {
    if (processes.isEmpty) {
      showGlassSnack(context, L10n.salaryProcessEmpty,
          icon: Icons.info_outline);
      return;
    }
    final now = dateOnly(appNow());
    final from = _periodFrom;
    final to = _periodTo;
    DateTime day;
    if (!now.isBefore(from) && !now.isAfter(to)) {
      day = now;
    } else if (lastDay != null) {
      day = DateTime.fromMillisecondsSinceEpoch(
          lastDay * Duration.millisecondsPerDay,
          isUtc: true);
    } else {
      day = from;
    }
    final res = await showSalaryPieceSheet(
      context,
      initialDay: day,
      processes: processes,
    );
    if (!mounted || res == null) return;
    final p = res.process!;
    await ref.read(appRepositoryProvider).addPieceEntry(PieceEntry(
          processId: p.id,
          day: dayNumber(res.day),
          processName: p.name,
          unitPriceCents: p.unitPriceCents,
          count: res.count,
          note: res.note,
        ));
    Haptics.commit();
    if (!mounted) return;
    showGlassSnack(context, L10n.salaryRecordSaved,
        icon: Icons.check_circle_outline);
  }

  Future<void> _editPieceRecord(PieceEntry e,
      List<PieceProcess> processes) async {
    final res = await showSalaryPieceSheet(
      context,
      initialDay: e.dayToDate,
      processes: processes,
      existing: e,
    );
    if (!mounted || res == null) return;
    await ref
        .read(appRepositoryProvider)
        .updatePieceEntry(e.copyWith(count: res.count, note: res.note));
    Haptics.commit();
    if (!mounted) return;
    showGlassSnack(context, L10n.salaryRecordSaved,
        icon: Icons.check_circle_outline);
  }

  Future<void> _deletePieceRecord(PieceEntry e) async {
    final ok = await showGlassDialog<bool>(
      context: context,
      builder: (dialogContext) => GlassDialog(
        title: L10n.salaryDeleteRecordTitle,
        content: Text(L10n.salaryDeleteRecordBody),
        actions: [
          GlassActionButton(
            label: L10n.cancel,
            onPressed: () => Navigator.pop(dialogContext, false),
          ),
          const SizedBox(width: AppTokens.spaceSm),
          GlassActionButton(
            key: const Key('salary-piece-delete-confirm'),
            variant: GlassActionVariant.danger,
            label: L10n.delete,
            onPressed: () => Navigator.pop(dialogContext, true),
          ),
        ],
      ),
    );
    if (!mounted || ok != true || e.id == null) return;
    await ref.read(appRepositoryProvider).deletePieceEntry(e.id!);
    if (!mounted) return;
    showGlassSnack(context, L10n.salaryRecordDeleted,
        icon: Icons.check_circle_outline);
  }

  // ── 逐日日期性质覆盖 ──────────────────────────────────────────────────────

  Widget _overridesCard(BuildContext context, SalaryDayOverrides overrides) {
    final muted = AppTokens.inkMuted(context);
    final primary = Theme.of(context).colorScheme.primary;
    final fromDay = dayNumber(_periodFrom);
    final toDay = dayNumber(_periodTo);
    final inPeriod = <MapEntry<int, SalaryDayKind>>[
      for (final e in overrides.entries)
        if (e.key >= fromDay && e.key <= toDay) e,
    ]..sort((a, b) => b.key.compareTo(a.key));
    return GlassTile(
      padding: const EdgeInsets.all(AppTokens.spaceLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StatsSectionHeader(
            icon: Icons.tune_outlined,
            title: L10n.salaryOverridesTitle,
            iconColor: primary,
            trailing: GlassActionButton(
              key: const Key('salary-override-add'),
              label: L10n.salaryOverrideAdd,
              icon: const Icon(Icons.add_outlined),
              onPressed: () => _addOverride(overrides),
            ),
          ),
          const SizedBox(height: AppTokens.spaceXs),
          if (inPeriod.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppTokens.spaceXs),
              child: Text(L10n.salaryOverridesEmpty,
                  style: AppTokens.microText.copyWith(color: muted)),
            )
          else
            for (final e in inPeriod)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppTokens.spaceXs),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${L10n.monthDayWeekday(_dateOfDay(e.key))} · '
                        '${_kindLabel(e.value)}',
                        style: AppTokens.rowSecondary,
                      ),
                    ),
                    IconButton(
                      key: Key('salary-override-clear-${e.key}'),
                      tooltip: L10n.clear,
                      iconSize: AppTokens.iconSm,
                      icon: const Icon(Icons.close),
                      onPressed: () => _clearOverride(e.key, overrides),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  DateTime _dateOfDay(int day) => DateTime.fromMillisecondsSinceEpoch(
      day * Duration.millisecondsPerDay,
      isUtc: true);

  String _kindLabel(SalaryDayKind k) => switch (k) {
        SalaryDayKind.workday => L10n.salaryDayKindWorkday,
        SalaryDayKind.restday => L10n.salaryDayKindRest,
        SalaryDayKind.statutoryHoliday => L10n.salaryDayKindStatutory,
      };

  Future<void> _addOverride(SalaryDayOverrides overrides) async {
    final now = dateOnly(appNow());
    final from = _periodFrom;
    final to = _periodTo;
    final day = !now.isBefore(from) && !now.isAfter(to) ? now : from;
    final res = await showSalaryOverrideSheet(
      context,
      initialDay: day,
      initialKind: overrides[dayNumber(day)],
    );
    if (!mounted || res == null) return;
    final next = Map<int, SalaryDayKind>.of(overrides);
    final key = dayNumber(res.day);
    if (res.kind != null) {
      next[key] = res.kind!;
    } else {
      next.remove(key);
    }
    await ref
        .read(appSettingsProvider.notifier)
        .setSalaryDayOverridesJson(salaryDayOverridesToJson(next));
    if (!mounted) return;
    showGlassSnack(context, L10n.salaryOverrideSaved,
        icon: Icons.check_circle_outline);
  }

  Future<void> _clearOverride(int day, SalaryDayOverrides overrides) async {
    final next = Map<int, SalaryDayKind>.of(overrides)..remove(day);
    await ref
        .read(appSettingsProvider.notifier)
        .setSalaryDayOverridesJson(salaryDayOverridesToJson(next));
    if (!mounted) return;
    showGlassSnack(context, L10n.salaryOverrideCleared,
        icon: Icons.check_circle_outline);
  }

  // ── 导出 CSV ──────────────────────────────────────────────────────────────

  Future<void> _openExport(SalaryConfig config, SalaryResult result) async {
    if (!config.isConfigured) {
      showGlassSnack(context, L10n.salaryExportEmpty,
          icon: Icons.info_outline);
      return;
    }
    final from = _periodFrom;
    final to = _periodTo;
    final csv = buildSalaryCsv(
        config: config, result: result, from: from, to: to);
    if (csv.rowCount == 0) {
      showGlassSnack(context, L10n.salaryExportEmpty,
          icon: Icons.info_outline);
      return;
    }
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/${csv.fileName}');
      await file.writeAsString(csv.csv, encoding: utf8);
      final uri = await BackupIo.saveTempFile(
        suggestedName: csv.fileName,
        sourcePath: file.path,
        mime: 'text/csv',
      );
      if (!mounted) return;
      showGlassSnack(
        context,
        uri == null
            ? L10n.exportCancelled
            : '${L10n.exportDone} · ${csv.rowCount}',
      );
    } catch (_) {
      if (!mounted) return;
      showGlassSnack(context, L10n.exportFailed, icon: Icons.error_outline);
    }
  }
}
