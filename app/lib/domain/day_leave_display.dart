// app/lib/domain/day_leave_display.dart
//
// 整天请假的**显示层**判据与展示类（B1）。
//
// 只改「显示什么」，不改数据语义：`shiftOn` / `shiftsOn` 返回的仍是原班次，
// 工资 / 统计 / 闹钟照旧读数据层。四个显示消费者（日历格子、底栏信息卡、
// 桌面小组件、闹钟页「未来 30 天」）统一调这里，避免各写一遍判据写歪。
import '../core/l10n.dart';
import 'day_extra.dart';
import 'shift_rotation.dart';
import 'shift_stats.dart';

/// 整天请假替换后显示的假别色：与 UI 令牌 `AppTokens.chartLeave`
/// （design_tokens.dart:200）同值 `0xFFF2A93B`。domain 层不引 Flutter，故以
/// int 常量重复一份；改色时两处同步。UI 层直接取 `AppTokens.chartLeave`。
const int kLeaveDisplayColor = 0xFFF2A93B;

/// 某轨某天是不是「整天请假」——请假分钟数 >= 该轨班次时长。
///
/// 部分请假不替换；休班 / 算不出时长（无班次、没填起止）不替换 —— 年假落在
/// 休班日（跨天夜班次日「下夜班」）保留「休」胶囊 +「年」标记。
bool isFullDayLeave(ShiftClass? shift, DayExtra? extra) {
  if (shift == null || extra == null) return false;
  if (extra.leaveMinutes <= 0 || shift.isRest) return false;
  final dur = shiftDurationMinutes(shift);
  if (dur == null) return false;
  return extra.leaveMinutes >= dur;
}

/// 整天请假替换后显示的假别名（有类型用类型名，无类型「请假」）。
String leaveDisplayName(DayExtra extra) =>
    L10n.leaveKindLabel(extra.leaveKind) ?? L10n.leave;

/// 整天请假替换后显示的简称（年 / 事 / 病 / 调 / 其 / 自定义首字 / 假）。
String leaveDisplayShort(DayExtra extra) =>
    L10n.leaveKindShort(extra.leaveKind);

/// 整天请假替换后**只用于显示**的班次对象：无起止时间（不画时间、不排闹钟），
/// 颜色走 [kLeaveDisplayColor]。不要拿它去写库或算工资。
ShiftClass leaveDisplayClass(DayExtra extra) => ShiftClass(
      name: leaveDisplayName(extra),
      abbr: leaveDisplayShort(extra),
      isRest: true,
      color: kLeaveDisplayColor,
    );

/// 显示用班次：整天请假时换成 [leaveDisplayClass]，否则原样返回。
ShiftClass displayShiftOf(ShiftClass shift, DayExtra? extra) =>
    isFullDayLeave(shift, extra) ? leaveDisplayClass(extra!) : shift;

/// 显示用颜色：整天请假时换成 [kLeaveDisplayColor]，否则原样返回。
int displayColorOf(int baseColor, ShiftClass shift, DayExtra? extra) =>
    isFullDayLeave(shift, extra) ? kLeaveDisplayColor : baseColor;

