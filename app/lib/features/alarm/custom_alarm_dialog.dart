// app/lib/features/alarm/custom_alarm_dialog.dart
//
// 新建 / 编辑自定义闹钟弹窗。
//
// 从 `alarm_screen.dart` 的 `_showAlarmDialog` 拆出（文件已超 E14 的 800 行线），
// 改成 `ConsumerStatefulWidget`：标题输入要持有并释放 `TextEditingController`，
// 重复方式切档要补默认（每周补今天星期、按班次补当天/第一个班次），校验提示要
// 留在本层 state —— 塞进 `StatefulBuilder` 会把 controller 生命周期与错误状态
// 一起搞乱。
//
// 这里只写「表单 + 落库 + 重排」：显示层与排期的规则在 `domain/custom_alarm_rule.dart`，
// 排期在 `AlarmService._customAlarmRequests`。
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
import '../../core/widgets/glass_segment.dart';
import '../../core/widgets/glass_value_row.dart';
import '../../core/widgets/glass_weekday_picker.dart';
import '../../core/widgets/shift_name_picker.dart';
import '../../data/app_repository.dart';
import '../../domain/custom_alarm_rule.dart';
import '../../domain/shift_ref.dart';
import '../../domain/shift_rotation.dart';
import 'alarm_service.dart';

/// 打开新建（[alarm] 为 null）或编辑自定义闹钟的弹窗。
///
/// [shiftChoices] 是当前排班链上从今天起还可能生效的班次（`shiftChoicesFrom`，
/// 带方案身份）；[fallbackShiftName] 是今天我们班组的班次名（切到「按班次」时
/// 的默认选项）。
Future<void> showCustomAlarmDialog(
  BuildContext context, {
  CustomAlarm? alarm,
  required List<ShiftChoice> shiftChoices,
  required String? fallbackShiftName,
}) {
  return showGlassDialog<void>(
    context: context,
    builder: (_) => CustomAlarmDialog(
      alarm: alarm,
      shiftChoices: shiftChoices,
      fallbackShiftName: fallbackShiftName,
    ),
  );
}

class CustomAlarmDialog extends ConsumerStatefulWidget {
  const CustomAlarmDialog({
    super.key,
    this.alarm,
    required this.shiftChoices,
    required this.fallbackShiftName,
  });

  final CustomAlarm? alarm;
  final List<ShiftChoice> shiftChoices;
  final String? fallbackShiftName;

  @override
  ConsumerState<CustomAlarmDialog> createState() => _CustomAlarmDialogState();
}

class _CustomAlarmDialogState extends ConsumerState<CustomAlarmDialog> {
  late final TextEditingController _titleCtrl;
  late TimeOfDay _time;
  late int _repeatType;
  late DateTime _onceDate;
  late int _weekdays;
  late List<String> _shiftNames;
  String? _validation;

  @override
  void initState() {
    super.initState();
    final a = widget.alarm;
    _titleCtrl = TextEditingController(text: a?.title ?? '');
    // 默认钟点必须与下面那行日期用同一个时钟（`dateOnly(appNow())`）—— 原先
    // 这里读过 `TimeOfDay.now()`，两个时钟一旦不同步，默认落点就总在「此刻」
    // 之后，`nextOnceDate` 的顺延那一支永远走不到（用例绿着，却什么都没验）。
    final now = TimeOfDay.fromDateTime(appNow());
    _time = TimeOfDay(
        hour: (a?.hour ?? now.hour), minute: (a?.minute ?? now.minute));
    // 默认「一次性」：新建自定义闹钟里绝大多数就是「响这一次」，响过之后
    // `deleteExpiredOnceAlarms` 会把它收走，不用用户自己回来删。编辑既有闹钟时
    // 当然还是读存下来的那个值。
    _repeatType = a?.repeatType ?? customRepeatOnce;
    // 用户选的日期保持原样不动（新建时就是今天）。真正会响的那天由 `_onceAt`
    // 派生 —— 不把顺延结果回写，否则用户把钟点往前调回今天就回不到今天了。
    _onceDate = a?.onceDate ?? dateOnly(appNow());
    _weekdays = a?.weekdays ?? 0;
    if (_repeatType == customRepeatWeekly && _weekdays == 0) {
      _weekdays = 1 << (appNow().weekday - 1);
    }
    _shiftNames = [...decodeShiftNames(a?.shiftNames)];
    if (_repeatType == customRepeatShift && _shiftNames.isEmpty) {
      _seedShiftDefault();
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    super.dispose();
  }

  /// 切到「按班次」而还没选任何班次时：优先今天我们班组的班次，否则第一个可选。
  ///
  /// **空名单的按班次规则一条都不响、界面上也看不出异常**，所以默认必须给出至少
  /// 一个（与重复待办 `RecurringRulePicker` 同一口径）。
  void _seedShiftDefault() {
    final choices = widget.shiftChoices;
    if (choices.isEmpty) return;
    final fallback = widget.fallbackShiftName;
    ShiftChoice? picked;
    if (fallback != null) {
      for (final c in choices) {
        if (c.shift.name == fallback) {
          picked = c;
          break;
        }
      }
    }
    _shiftNames = [(picked ?? choices.first).refKey];
  }

  void _selectRepeat(int i) {
    setState(() {
      _repeatType = i;
      _validation = null;
      if (i == customRepeatWeekly && _weekdays == 0) {
        _weekdays = 1 << (appNow().weekday - 1);
      }
      if (i == customRepeatShift && _shiftNames.isEmpty) {
        _seedShiftDefault();
      }
    });
  }

  DateTime _onceAt() => nextOnceDate(
      now: appNow(), chosen: _onceDate, hour: _time.hour, minute: _time.minute);

  Future<void> _save(VoidCallback close) async {
    // 规则不完整就不落库，并把原因写在弹窗里（不再静默 `return` —— 那会让人
    // 以为按钮坏了）。
    if (_repeatType == customRepeatWeekly && _weekdays == 0) {
      setState(() => _validation = L10n.ruleNeedsWeekday);
      return;
    }
    if (_repeatType == customRepeatShift && _shiftNames.isEmpty) {
      setState(() => _validation = L10n.ruleNeedsShift);
      return;
    }
    final repo = ref.read(appRepositoryProvider);
    final title = _titleCtrl.text.trim();
    // 一次性闹钟的日期在这里**再派生一次**：用户可能开着窗一直没动，那个钟点
    // 已经过去了。写库的必须是「下一次出现」，否则这一条不会响、还会被
    // `deleteExpiredOnceAlarms` 收走。
    final onceAt = _repeatType == customRepeatOnce ? _onceAt() : null;
    final weekdays = _repeatType == customRepeatWeekly ? _weekdays : 0;
    final shiftNames =
        _repeatType == customRepeatShift ? [..._shiftNames] : const <String>[];
    final a = widget.alarm;
    if (a != null) {
      await repo.updateCustomAlarm(
        a,
        hour: _time.hour,
        minute: _time.minute,
        repeatType: _repeatType,
        onceDate: onceAt,
        weekdays: weekdays,
        title: title,
        shiftNames: shiftNames,
      );
    } else {
      await repo.addCustomAlarm(
        hour: _time.hour,
        minute: _time.minute,
        repeatType: _repeatType,
        onceDate: onceAt,
        weekdays: weekdays,
        title: title,
        shiftNames: shiftNames,
      );
    }
    close();
    await AlarmService.rescheduleAll(repo);
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.alarm != null;
    final repeatLabels = [
      L10n.once,
      L10n.daily,
      L10n.weekly,
      L10n.repeatShift,
    ];
    return GlassDialog(
      title: isEdit ? L10n.editAlarm : L10n.newAlarm,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GlassField(
            label: L10n.title,
            child: TextField(
              key: const Key('alarm-title-field'),
              controller: _titleCtrl,
              // 标题有上限：不封顶的话，闹钟页那一行与响铃界面的标题胶囊会被
              // 超长标题撑开。12 字与班次联动闹钟的名称同一档；不显示计数器
              // （窄弹窗里是噪音）。**不 autofocus**：小窗一开就弹键盘会把
              // 时间/重复方式挤出视野，标题本来就是可选字段。
              maxLength: 12,
              maxLines: 1,
              textInputAction: TextInputAction.done,
              decoration: glassInputDecoration(context).copyWith(
                hintText: L10n.alarmTitleHint,
                counterText: '',
              ),
            ),
          ),
          const SizedBox(height: AppTokens.spaceMd),
          GlassValueRow(
            key: const Key('alarm-time-row'),
            label: L10n.time,
            value: _fmt(_time.hour * 60 + _time.minute),
            valueStyle: AppTokens.sectionTitle,
            onTap: () async {
              final p = await showGlassTimePicker(context, initialTime: _time);
              if (p != null) setState(() => _time = p);
            },
          ),
          GlassSegment(
            count: 4,
            selectedIndex: _repeatType,
            onSelected: _selectRepeat,
            itemBuilder: (i, selected) => FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                repeatLabels[i],
                // 基线 13px：未选中 w500、选中 w700。13 档最重的角色是 w600 的
                // labelSecondary，两个分支都由这里显式给字重，按 spec 走 copyWith。
                style: AppTokens.labelSecondary.copyWith(
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (_repeatType == customRepeatOnce)
            GlassValueRow(
              key: const Key('alarm-date-row'),
              label: L10n.date,
              // 这一行写的是**真正会响的那天**（`_onceAt` 派生），不是用户选的
              // 那个原始日期 —— 两者只在「选的那天已经过去」时才不同。
              value: L10n.monthDay(_onceAt()),
              onTap: () async {
                final p = await showGlassDatePicker(
                  context,
                  initialDate: _onceAt(),
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2100),
                );
                if (p != null) setState(() => _onceDate = dateOnly(p));
              },
            ),
          if (_repeatType == customRepeatWeekly)
            // 与重复待办弹窗共用同一个控件（`glass_weekday_picker.dart`）：
            // **触觉也由那个控件自己发**（`Haptics.select()`），这里不许再补一记。
            GlassWeekdayPicker(
              value: _weekdays,
              onChanged: (v) => setState(() {
                _weekdays = v;
                _validation = null;
              }),
            ),
          if (_repeatType == customRepeatShift)
            ShiftNamePicker(
              selected: _shiftNames,
              choices: widget.shiftChoices,
              onChanged: (names) => setState(() {
                _shiftNames = names;
                _validation = null;
              }),
            ),
          if (_validation != null)
            Padding(
              padding: const EdgeInsets.only(top: AppTokens.spaceSm),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  _validation!,
                  key: const Key('alarm-validation'),
                  style: AppTokens.microText
                      .copyWith(color: Theme.of(context).colorScheme.error),
                ),
              ),
            ),
        ],
      ),
      actions: [
        GlassActionButton(
          onPressed: dialogCloser(context),
          label: L10n.cancel,
        ),
        const SizedBox(width: 8),
        GlassActionButton(
          variant: GlassActionVariant.primary,
          onPressed: () async {
            // 关窗回调在 await 之前取好，且只在自己这层还是最上层时才 pop：
            // 连点两次「添加」会插两条自定义闹钟并 pop 两次，第二次 pop 掉的是
            // App 唯一那层路由 = 整屏纯黑（与待办那个 bug 同一形状）。
            final close = dialogCloser(context);
            await _save(close);
          },
          label: isEdit ? L10n.save : L10n.add,
        ),
      ],
    );
  }
}

String _fmt(int minutes) {
  final h = (minutes ~/ 60).toString().padLeft(2, '0');
  final m = (minutes % 60).toString().padLeft(2, '0');
  return '$h:$m';
}
