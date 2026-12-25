// app/lib/domain/day_extra.dart
//
// 日级「请假 / 加班」的值类型 —— 按方案（层）记，同一天不同方案各一份。
//
// 一天（同一方案下）各最多一条：请假与加班可以同时存在（上午请假、晚上加班是
// 正常排法）。日期键 `day` 是自 epoch 天数；方案键 `scheduleId` 指
// `shift_schedule_rows.id`（主线用当天所属方案，叠加轨用它自己那套方案）。
//
// 请假类型存的是**键**而不是下标：
//  · 内置五类用固定英文键（`annual` / `personal` / …），换语言、加类型都不会串；
//  · 自定义类型存成 `custom:<名字>`，名字跟着**记录本身**走 —— 用户以后把那个
//    类型从选择列表里删掉，历史记录仍然显示得出当时写的是什么，不会变成空白。
//
// 备注也是按行存的（请假一行、加班一行各一份）：同一天上午请假、晚上加班时，
// 两件事的说明本来就不是一句话。

/// `day → scheduleId → DayExtra`（只含实际存在的行）。
typedef DayExtrasByDay = Map<int, Map<int, DayExtra>>;

/// `day → scheduleId → 备注`。
typedef DayNotesByDay = Map<int, Map<int, String>>;

/// 取某天某方案的请假 / 加班记录；没有返回 null。
DayExtra? dayExtraOn(DayExtrasByDay extras, int day, int? scheduleId) =>
    scheduleId == null ? null : extras[day]?[scheduleId];

/// 取某天某方案的调班备注；没有返回 null。
String? dayNoteOn(DayNotesByDay notes, int day, int? scheduleId) =>
    scheduleId == null ? null : notes[day]?[scheduleId];

/// 把按天的嵌套记录摊成「day → scheduleId → 请假分钟数」。
///
/// 闹钟排定只需要「那一轨那天整日请假没有」这一判据，不需要备注 / 类型，
/// 所以在边界处收窄成最小信息量，避免排定层依赖整个 [DayExtra]。
Map<int, Map<int, int>> leaveMinutesByLane(DayExtrasByDay extras) {
  final out = <int, Map<int, int>>{};
  for (final day in extras.entries) {
    for (final lane in day.value.entries) {
      final m = lane.value.leaveMinutes;
      if (m > 0) {
        (out[day.key] ??= <int, int>{})[lane.key] = m;
      }
    }
  }
  return out;
}

/// 两天/两套方案合并成界面用的单一 [DayExtra]（同一天多轨都请假时取合计）。
/// [DayExtra.leaveKind] 取第一条有类型的记录。给日历格子角标这类「只问有没有」
/// 的场景用；信息卡逐轨各自显示，不合并。
DayExtra mergeDayExtras(Iterable<DayExtra> items) {
  var leave = 0, overtime = 0, days = 0;
  String? kind, leaveNote, overtimeNote;
  for (final e in items) {
    leave += e.leaveMinutes;
    overtime += e.overtimeMinutes;
    days += e.effectiveLeaveDays;
    kind ??= e.leaveKind;
    if (leaveNote == null && (e.leaveNote?.isNotEmpty ?? false)) {
      leaveNote = e.leaveNote;
    }
    if (overtimeNote == null && (e.overtimeNote?.isNotEmpty ?? false)) {
      overtimeNote = e.overtimeNote;
    }
  }
  return DayExtra(
    leaveMinutes: leave,
    overtimeMinutes: overtime,
    leaveKind: kind,
    leaveNote: leaveNote,
    overtimeNote: overtimeNote,
    leaveDays: days,
  );
}

/// 日级记录的种类。
enum DayExtraKind { leave, overtime }

/// 内置请假类型的键。顺序就是选择条里的顺序。
const List<String> kBuiltInLeaveKindKeys = <String>[
  'annual',
  'personal',
  'sick',
  'compensatory',
  'other',
];

/// 自定义类型的存储前缀。
const String kCustomLeaveKindPrefix = 'custom:';

/// 统计里「没选类型」那一档的键（v0.13.17 之前的旧记录都落在这里）。
const String kUnspecifiedLeaveKind = 'unspecified';

/// 把用户起的名字编成库里存的那个键。
String customLeaveKindKey(String name) => '$kCustomLeaveKindPrefix$name';

/// 从键里取回自定义类型的名字；内置类型或空值返回 null。
String? customLeaveKindName(String? key) {
  if (key == null || !key.startsWith(kCustomLeaveKindPrefix)) return null;
  return key.substring(kCustomLeaveKindPrefix.length);
}

/// 是否为内置类型（决定显示时要不要走 L10n）。
bool isBuiltInLeaveKind(String? key) =>
    key != null && kBuiltInLeaveKindKeys.contains(key);

/// 一天年假的分钟数：24 小时（用户口径：年假最少休 24h，一天年假不能拆）。
const int kMinutesPerAnnualLeaveDay = 1440;

/// 年假的请假类型键。
const String kAnnualLeaveKind = 'annual';

/// 年假按「天」计：每个被勾选的日期记 1 天，跨天夜班需同时勾选班次开始日与次日。
bool isAnnualLeaveKind(String? kind) => kind == kAnnualLeaveKind;

/// 年假分钟数 → 天数（向上取整，最少 1 天）。旧记录 720 / 1440 分钟都算 1 天。
int annualLeaveDaysFromMinutes(int minutes) => minutes <= 0
    ? 0
    : (minutes + kMinutesPerAnnualLeaveDay - 1) ~/ kMinutesPerAnnualLeaveDay;

/// 一次请假写入的（分钟数, 年假天数）。null = 这天没有可写的分钟数（跳过）。
///
/// 年假一律按天：不管当天是不是休班 / 有没有班次，都写 1 天 = 1440 分钟
/// （跨天夜班的次日「下夜班」是休班，没有时长，但年假额度照扣）。
/// 其他假别保持原分钟口径：整天 = 当天班次时长，算不出（休班 / 无班次）跳过。
({int minutes, int days})? leaveWriteValues({
  required String? leaveKind,
  required bool isFullDay,
  required int minutes,
  int? shiftMinutes,
}) {
  if (isAnnualLeaveKind(leaveKind)) {
    return (minutes: kMinutesPerAnnualLeaveDay, days: 1);
  }
  final m = isFullDay ? (shiftMinutes ?? 0) : minutes;
  return m > 0 ? (minutes: m, days: 0) : null;
}

class DayExtra {
  const DayExtra({
    this.leaveMinutes = 0,
    this.overtimeMinutes = 0,
    this.leaveKind,
    this.leaveNote,
    this.overtimeNote,
    this.leaveDays = 0,
  });

  /// 请假分钟数；<= 0 视为没有。年假按天存 1440 / 天。
  final int leaveMinutes;

  /// 年假天数（v25 新增列 `days`；0 = 旧记录 / 非年假）。
  final int leaveDays;

  /// 加班分钟数；<= 0 视为没有。
  final int overtimeMinutes;

  /// 请假类型键（见本文件顶部说明）；null = 没选类型（含 v0.13.17 之前的旧记录）。
  final String? leaveKind;

  /// 请假备注（已 trim；空串视为没有）。
  final String? leaveNote;

  /// 加班备注（已 trim；空串视为没有）。
  final String? overtimeNote;

  /// 两样都没有 —— 界面据此不画「假 / 加」标记。
  bool get isEmpty => leaveMinutes <= 0 && overtimeMinutes <= 0;

  /// 年假有效天数：年假记录按 `leaveDays`（旧记录没有则按分钟向上取整、最少
  /// 1 天）；非年假 / 没有请假返回 0。
  int get effectiveLeaveDays {
    if (!isAnnualLeaveKind(leaveKind) || leaveMinutes <= 0) return 0;
    return leaveDays > 0 ? leaveDays : annualLeaveDaysFromMinutes(leaveMinutes);
  }

  /// 这一天有没有任何备注 —— 信息卡据此决定要不要多留一行（见 `info_card_metrics`）。
  bool get hasNote =>
      (leaveNote != null && leaveNote!.isNotEmpty) ||
      (overtimeNote != null && overtimeNote!.isNotEmpty);

  @override
  bool operator ==(Object other) =>
      other is DayExtra &&
      other.leaveMinutes == leaveMinutes &&
      other.overtimeMinutes == overtimeMinutes &&
      other.leaveKind == leaveKind &&
      other.leaveNote == leaveNote &&
      other.overtimeNote == overtimeNote &&
      other.leaveDays == leaveDays;

  @override
  int get hashCode => Object.hash(
      leaveMinutes, overtimeMinutes, leaveKind, leaveNote, overtimeNote,
      leaveDays);

  @override
  String toString() =>
      'DayExtra(leave=$leaveMinutes, overtime=$overtimeMinutes, '
      'kind=$leaveKind, days=$leaveDays, leaveNote=$leaveNote, '
      'overtimeNote=$overtimeNote)';
}
