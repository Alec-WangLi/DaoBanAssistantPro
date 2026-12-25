import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

// 迁移里要用 `dayNumber`（自 epoch 天数）—— 时段的边界一律按它比。
import '../domain/shift_rotation.dart';

part 'app_database.g.dart';

/// 排班方案表（一套轮换周期 + 班组）。
class ShiftScheduleRows extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  DateTimeColumn get anchorDate => dateTime()();
  BoolColumn get isCurrent => boolean().withDefault(const Constant(false))();

  // 班组（四班两倒 = 4 个班错开）
  IntColumn get teamCount => integer().withDefault(const Constant(4))();
  TextColumn get teamNames =>
      text().withDefault(const Constant('一班,二班,三班,四班'))();
  IntColumn get ourTeamIndex => integer().withDefault(const Constant(0))();

  // 每个班组相对基准日的**天数偏移**（逗号分隔，如 "0,1,2,3"）。
  // 第 i 组在某天的周期下标 = (目标日 − 基准日 + offsets[i]) mod 周期长度。
  TextColumn get teamOffsets => text().withDefault(const Constant(''))();

  /// 这套方案走**按月锚定**吗（每月 1 号归零，见 `domain/monthly_pattern.dart`）。
  ///
  /// **它是模式唯一的判据** —— 别用「段表空不空」或「周期空不空」去猜：切换模式
  /// 不丢数据，所以两边可以同时非空。老库升上来时恒为 0，行为与升级前逐字相同。
  BoolColumn get monthly => boolean().withDefault(const Constant(false))();

  /// 各班组在**按月切法里的段偏移**（逗号分隔，长度与 [teamCount] 一致）。
  ///
  /// **单位是「段」，不是天** —— 因此与 [teamOffsets] 分开成两列，而不是让同一列
  /// 的含义随 [monthly] 变（那会逼着读代码的人先去别处查标志位）。
  TextColumn get teamSegOffsets => text().withDefault(const Constant(''))();
}

/// 时间线上的一段：**这套方案从哪天到哪天生效**（多排班表按日期衔接）。
///
/// 段独立成表（而不是方案行上的两列）是为了让**一套方案出现在多段上** ——
/// 「9 月临时换成别的班表、之后换回来」那种排法需要它，而「一套方案只有一对
/// 起止」表达不了（v0.9.12 的两列就是这样，迁移时才发现装不下）。
///
/// **表名带 `Rows` 后缀**：drift 按表名生成行类，表叫 `ScheduleSpans` 就会生成
/// `ScheduleSpan`、与领域层那个撞名（`ShiftClassRows` → `ShiftClassRow`、
/// `RecurringSeriesRows` 是同一回事）。
///
/// **段与段不许重叠**（一个人一天不可能有两套班）：由界面在保存前拦下，
/// 迁移也把历史数据规整成不重叠的。解析某天时因此至多命中一段。
class ScheduleSpanRows extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// 指向 `shift_schedule_rows.id`。
  IntColumn get scheduleId => integer()();

  /// 起点（**闭区间**，纯日期，`dateOnly` 口径）；null = 不限起点。
  DateTimeColumn get startDate => dateTime().nullable()();

  /// 终点（**闭区间**）；null = 一直持续。
  DateTimeColumn get endDate => dateTime().nullable()();
}

/// 班次定义表：一个班次只定义一次（属于某套排班方案）。
class ShiftClassRows extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get scheduleId => integer()();
  IntColumn get order => integer()();
  TextColumn get name => text()();

  /// 日历格子里的 1~2 字简称；为空时按名称推断。
  TextColumn get abbr => text().nullable()();
  IntColumn get startMinute => integer().nullable()();
  IntColumn get endMinute => integer().nullable()();
  BoolColumn get isRest => boolean().withDefault(const Constant(false))();

  /// 算不算夜班（统计页「夜班天数」的唯一判据）。
  ///
  /// 不从名字或「跨不跨午夜」推断：24 小时值班也跨午夜。内置模板按角色自动标，
  /// 用户自建班次在编辑器里手动开；老库升级后一律 0。
  BoolColumn get isNight => boolean().withDefault(const Constant(false))();
  IntColumn get color => integer().withDefault(const Constant(0xFF5B7FFF))();
  BoolColumn get alarmEnabled => boolean().withDefault(const Constant(false))();
  // `alarm_minute` 在 v10 迁进 `ShiftClassAlarms` 后从本表删掉了（见 onUpgrade
  // 的 `from < 10` 分支与 TableMigration）—— 不留死列，免得下一个人从两个来源里
  // 挑错那个。
}

/// 周期序列表：第 N 天用哪个班次定义。
class ShiftCycleRows extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get scheduleId => integer()();
  IntColumn get order => integer()();
  IntColumn get classId => integer()();
}

/// 按月切法表：**每月的第 [startDay] 天起**改用 [classId] 那个班次定义。
///
/// 与 [ShiftCycleRows] 同形（有序 + 指到班次定义），差别只在 [startDay] 的含义：
/// 周期表那一列是「周期内第几天」，这里的是「每月的第几天」。**两列都存 `classId`
/// 而不是 `classes` 下标** —— 下标会随编辑器里增删班次而挪，而库里的行不能跟着挪。
///
/// 只有起始日、没有结束日：一段一直管到下一段的起始日，最后一段管到月底。于是
/// 「空档」与「重叠」在结构上不可能出现。
///
/// **表名带 `Rows` 后缀**：drift 按表名生成行类，表叫 `ScheduleMonthSegments` 就会
/// 生成 `ScheduleMonthSegment` —— 那正好是 `domain/monthly_pattern.dart` 里的
/// 值类型名（`ShiftClassRows` → `ShiftClassRow` 是同一回事）。带后缀之后生成的
/// 行类叫 `ScheduleMonthSegmentRow`，两个名字不撞。
class ScheduleMonthSegmentRows extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get scheduleId => integer()();
  IntColumn get order => integer()();

  /// 每月的第几天起（1..31）。第一段恒为 1。
  IntColumn get startDay => integer()();

  /// 指到 `shift_class_rows.id`。
  IntColumn get classId => integer()();
}

/// 班次闹钟表：一个班次可以挂多条联动闹钟（上限 `maxAlarmsPerShift`）。
///
/// **不设自增 id**：没有任何东西引用单条闹钟（「按天关闹钟」是按天、不是按闹钟；
/// 模板不存身份），所以它跟 [ShiftDayOverrides] 不是一类东西 —— 那边要稳定 id
/// 是因为覆盖要指得住班次定义。别为了对称给它加 id。
///
/// `order` 是用户在编辑页里的顺序，**同时也是原生 id 里的「序号」**
/// （见 `AlarmService._shiftDaysHorizon`）。总开关在 [ShiftClassRows.alarmEnabled]
/// 上 —— 关掉开关**不清空**这里的时间（用户手滑关一下不该丢配置）。
class ShiftClassAlarms extends Table {
  IntColumn get classId => integer()();
  IntColumn get order => integer()();
  IntColumn get minute => integer()();
  TextColumn get label => text().nullable()();

  /// 触发锚点：0 = 固定钟点（[minute] 是钟面值），1 = 上班那一刻，2 = 下班那一刻。
  ///
  /// 老数据 / 老模板一律 0，与升级前逐条相同。用整数存而不是新表：每条闹钟
  /// 本来就只活在这一行上，锚点只是它自己的属性。
  IntColumn get anchor => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {classId, order};
}

/// 日程事件表。
class ScheduleEvents extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text()();
  DateTimeColumn get date => dateTime()();
  IntColumn get timeMinute => integer().nullable()();
  IntColumn get advanceRemindMinutes => integer().nullable()();
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();

  /// 到点是否走**闹钟**那条链路（全屏 + 循环铃声），而不是只弹一条通知。
  ///
  /// 与 [advanceRemindMinutes] 耦合：闹钟要有可响的时点，所以「不设提醒」的待办
  /// 不可能开着闹钟（界面上这两者联动，见 `schedule_screen.dart`）。
  BoolColumn get alarmEnabled => boolean().withDefault(const Constant(false))();

  /// 重复待办：这条行是哪个系列的**某一次**（null = 一次性待办）。
  ///
  /// 不反过来在系列上存「当前行 id」—— 那是个要在新建 / 顺延 / 删除 / 跳过四条
  /// 路径上保持同步的指针，漏一条就指向一条不存在的行。而「当前那一条 = 这个系列
  /// 里未完成的那一条」是从数据本身推出来的，天然自愈。
  IntColumn get seriesId => integer().nullable()();

  DateTimeColumn get createdAt => dateTime()();
}

/// 自定义闹钟表（独立于排班）。
class CustomAlarms extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get hour => integer()();
  IntColumn get minute => integer()();

  /// 0=一次性，1=每天，2=每周，3=按班次（看 [shiftNames]）。
  ///
  /// 这里那个默认值 1 是**建表时的**，与界面无关：界面新建时一律显式传值
  /// （v0.9.6 起新建默认 0=一次性，见 `alarm_screen.dart` 的 `_showAlarmDialog`），
  /// 只有绕开 `addCustomAlarm` 直接插行才会用到它。改它要动 schema 版本与迁移，
  /// 没必要 —— 别把这两个默认值当成一处。
  IntColumn get repeatType => integer().withDefault(const Constant(1))();

  /// 一次性闹钟的日期（repeatType=0 时用）。
  DateTimeColumn get onceDate => dateTime().nullable()();

  /// 每周重复的星期几位掩码（1<<(weekday-1)），repeatType=2 时用。
  IntColumn get weekdays => integer().withDefault(const Constant(0))();

  /// 可选标题（如「起床」「大休出门」）。空串 = 没设，界面回落「自定义闹钟」。
  ///
  /// 与 `RecurringSeriesRows.title` 同为非空文本、默认空串：老库加列时由默认值
  /// 兜底，读的地方不用处理 null。
  TextColumn get title => text().withDefault(const Constant(''))();

  /// 按班次重复（repeatType=3）选中的班次**名字**列表（JSON 数组，与
  /// `RecurringSeriesRows.shiftNames` 同一格式）。
  ///
  /// **按名字匹配不是偷懒**：班次 id 每套方案各自的、换表就全变；用户说的
  /// 「每次上夜班」在换了一套排班表之后仍应指同一件事，只要新表里有同名班次。
  TextColumn get shiftNames => text().nullable()();

  BoolColumn get enabled => boolean().withDefault(const Constant(true))();
}

/// 班次闹钟「按天覆盖」表：用户可对某一天单独开关**主轨**（主方案）的班次闹钟。
///
/// [day] 为纯日期自 epoch 的天数（UTC），作主键；[enabled] 覆盖该天主轨班次类型
/// 默认的 alarmEnabled。无记录 = 跟随班次类型默认设置。
///
/// 叠加排班轨（slot 1..N）的按天开关存在 [ShiftOverlayAlarmOverrides]：同一天
/// 可以有主轨 + 多条叠加轨，各自独立开关，不能共用一个「整天」口径。
class ShiftAlarmOverrides extends Table {
  IntColumn get day => integer()();
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {day};
}

/// 叠加排班轨的「按天覆盖」表：对某条叠加轨的某一天单独开关班次闹钟。
///
/// 复合主键 `{overlayId, day}`：`overlayId` 指 `schedule_overlay_rows.id`
/// （不是方案 id —— 同一天可能叠了多套方案，每条叠加各自独立）。删除叠加、
/// 删除被叠加的方案或清空重置时连带清掉。无记录 = 跟随班次类型默认设置。
///
/// 为什么不复用 [ShiftAlarmOverrides] 加一列：那张表以 `day` 为唯一主键，
/// v20 以前的用户记录只有「天」一个维度，语义上就是主轨的覆盖；另起一张表可让
/// 老数据原样保留、旧版本升级不改变主轨行为。
class ShiftOverlayAlarmOverrides extends Table {
  IntColumn get overlayId => integer()();
  IntColumn get day => integer()();
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {overlayId, day};
}

/// 按天改班表：用户对某一天单独指定班次（换班 / 请假覆盖）。
///
/// 复合主键 `{scheduleId, day}`，覆盖**跟着方案走** —— 切到别的方案时这套覆盖
/// 不生效（「这天是什么班」整个都变了），删方案时连带删掉。
///
/// [day] 与 [ShiftAlarmOverrides.day] 同一个口径：纯日期自 epoch 的天数，
/// 由 `dayNumber()` 计算。[classId] 指向 `shift_class_rows.id`。
///
/// **与 [ShiftAlarmOverrides] 有意不一致**：那张表是全局的（只有 `day` 一个主键），
/// 因为它表达的是「那天别响」，跨方案也说得通；本表表达的是「那天上哪个班」，
/// 必然依附于某套方案的班次定义。别顺手把两者统一。
class ShiftDayOverrides extends Table {
  IntColumn get scheduleId => integer()();
  IntColumn get day => integer()();
  IntColumn get classId => integer()();

  @override
  Set<Column> get primaryKey => {scheduleId, day};
}

/// 日级「请假 / 加班」：**按方案（层）记**，同一天不同方案各一份。
///
/// [scheduleId] 指 `shift_schedule_rows.id`：主轨记当天所属方案的 id，叠加轨记
/// 它自己那套方案。老库迁移时按当天解析出的主方案 id 回填；没有当前方案的夹具
/// 落到哨兵 0（不参与任何轨道的匹配）。
///
/// 主键 `{scheduleId, day, kind}`：同一方案一天最多一条请假 + 一条加班（上午请假、
/// 晚上加班是正常排法）。`minutes` 是分钟数，<= 0 视为没有（写入侧直接删行）。
class ShiftDayExtras extends Table {
  IntColumn get scheduleId => integer().withDefault(const Constant(0))();
  IntColumn get day => integer()();
  IntColumn get kind => integer()();
  IntColumn get minutes => integer()();

  /// 请假类型**键**（见 `domain/day_extra.dart` 顶部）：内置五类用英文键，
  /// 自定义存 `custom:<名字>`。加班行这一列恒为 null。
  ///
  /// 存键而不是外键表：类型是「写这条记录时的事实」，用户以后删掉自定义类型，
  /// 历史记录也得照样读得出来 —— 外键会把它变成空白。
  TextColumn get leaveKind => text().nullable()();

  /// 备注（请假 / 加班各自一行各一份）。v17 新增。
  TextColumn get note => text().nullable()();

  /// 年假天数（v25 新增）：年假按天计，每个被勾选的日期 1 天（分钟列写 1440）；
  /// 旧记录 / 非年假为 0。
  IntColumn get days => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {scheduleId, day, kind};
}

/// 按天「调班备注」：给被单独调过的那一天写一句说明（「跟张三换了班」）。
///
/// **独立成表，不往 [ShiftDayExtras] 里加第三种 kind**：那张表的 `minutes`
/// 必填，而请假 / 加班分钟数要进统计口径 —— 混进来会把工时算错。
///
/// 与 [ShiftDayExtras] 一样按方案（层）记：同一天主轨与叠加轨可以各有各的调班
/// 备注（例如只给兼职那层写「跟李四换班」）。
class ShiftDayNotes extends Table {
  IntColumn get scheduleId => integer().withDefault(const Constant(0))();
  IntColumn get day => integer()();

  /// 备注正文（已 trim；写入侧空串直接删行）。
  TextColumn get note => text()();

  @override
  Set<Column> get primaryKey => {scheduleId, day};
}

/// 「我的模板」表：把一套方案的**结构**（班次定义 + 周期 + 班组错位）存成快照，
/// 新建排班时可以再选它。见 `domain/schedule_template.dart`（那边的值类型与
/// 编解码是纯函数，可直接单测）。
///
/// 为什么整块存进一列而不是像方案那样拆成三张表：模板是只读快照 —— 没有按字段
/// 查询、没有跨表引用、也不与任何行共享身份，拆表只会多两张表和一套装配代码。
/// （方案那边拆表是因为**按天改班的覆盖要引用稳定的 classId**，模板没有这个需求。）
class CustomTemplates extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();

  /// 班次定义数组（JSON；见 `encodeTemplateClasses`）。**不含班次 id**。
  TextColumn get classes => text()();

  /// 周期下标序列（逗号分隔；见 `encodeTemplateCycle`）。
  TextColumn get cycle => text()();

  IntColumn get teamCount => integer()();

  /// 班组错位（逗号分隔）。保存时已归一化成「我们班组在第 0 位、错位 0」。
  TextColumn get teamOffsets => text()();

  /// 这套模板走按月锚定吗。默认 0 —— 老模板读回来一律还是周期模板。
  BoolColumn get monthly => boolean().withDefault(const Constant(false))();

  /// 按月切法（`startDay:classIndex` 逗号分隔）。**存的是下标**，与 [cycle] 同一
  /// 条约定：模板里的班次没有稳定身份（见 [classes]）。
  TextColumn get monthSegments => text().withDefault(const Constant(''))();

  /// 班组的**段**偏移（逗号分隔）。与 [teamOffsets] 一样已归一化。
  TextColumn get teamSegOffsets => text().withDefault(const Constant(''))();

  /// 组合模板：跟主方案一起保存的叠加排班配置（JSON，见 `encodeTemplateOverlays`）。
  ///
  /// v23 新增；老模板的行由默认空串兜底，读回来就是「没有叠加」的普通模板。
  TextColumn get overlays => text().withDefault(const Constant(''))();

  DateTimeColumn get createdAt => dateTime()();
}

/// 手动「临时加一班」表：不挂任何周期，按天一条。
///
/// [day] 是自 epoch 的天数（UTC 纯日期口径，与 `dayNumber` 同），作主键；因此
/// 同一天最多一条临时班次。整张表只在支持者「叠加排班表」功能打开时装配进
/// 排班链（见 `assembleSchedules`），关掉开关数据保留、日历与闹钟不读。
///
/// 不放 `ShiftClassRows`：临时班次没有方案行也没有周期，单独一张小表让「删除
/// 方案 / 清周期」这些操作完全不碰它；开始 / 结束提醒是两条布尔，合成单班次时
/// 转成上下班锚点闹钟（见 `domain/schedule_chain.dart` 的 `ManualShift`）。
class ShiftManualShiftRows extends Table {
  IntColumn get day => integer()();
  TextColumn get name => text()();
  TextColumn get abbr => text().nullable()();
  IntColumn get startMinute => integer()();
  IntColumn get endMinute => integer()();
  IntColumn get color => integer().withDefault(const Constant(0xFF5B7FFF))();
  BoolColumn get isNight => boolean().withDefault(const Constant(false))();
  BoolColumn get alarmStart => boolean().withDefault(const Constant(true))();
  BoolColumn get alarmEnd => boolean().withDefault(const Constant(false))();
  BoolColumn get alarmEnabled => boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {day};
}

/// 重复待办表（「每周三开会」这类）。
///
/// 存的是**系列定义**，不是一个一个实例：某一个具体日子由
/// `domain/recurring_todo.dart` 的规则现算，只有「当前这一次」会落到
/// `schedule_events` 里一行（挂 `series_id`）。这样：
///  - 列表里永远只有当前这一次（用户的诉求是「到点才出现」）；
///  - 提醒的号可以按**系列 id** 来发（`40000 + id`），与「越攒越多的行号」脱钩。
///
/// **表名带 `Rows` 后缀是有意的**：drift 会按表名生成一个行类，表叫
/// `RecurringTodos` 就会生成 `RecurringTodo`，与领域层那个 `RecurringTodo`
/// 撞名（`ShiftClassRows` → `ShiftClassRow` vs 领域层的 `ShiftClass` 是同一回事，
/// 那条后缀就是为这个加的）。
class RecurringSeriesRows extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text()();

  /// 分钟自午夜；空 = 全天。
  IntColumn get timeMinute => integer().nullable()();

  /// 提醒档位；空 = 不提醒。语义与 `ScheduleEvents.advanceRemindMinutes` 一致。
  IntColumn get advanceRemindMinutes => integer().nullable()();

  BoolColumn get alarmEnabled => boolean().withDefault(const Constant(false))();

  /// 0 = 每天，1 = 每周（看 [weekdays]），2 = 每月（看 [monthDays]），
  /// 3 = 按班次（看 [shiftNames]）。
  IntColumn get repeatType => integer().withDefault(const Constant(0))();

  /// 每周：`1 << (weekday - 1)`，周一 = 1。与 `CustomAlarms.weekdays` 同一约定。
  IntColumn get weekdays => integer().withDefault(const Constant(0))();

  /// 每月：1..31 的**位掩码**（`1 << (day - 1)`，与 [weekdays] 同一套路）。
  /// 该月没有这一天时取该月最后一天；多个选中日夹到月末后会去重。
  ///
  /// v15 之前这里是单日的 `month_day`，那一版的行在迁移里换算成掩码。
  IntColumn get monthDays => integer().withDefault(const Constant(0))();

  /// 按班次：选中的班次**名字**列表（JSON 数组），按名字匹配 —— 换排班表后只要
  /// 新表里有同名班次就继续生效。空 / null = 未选。
  TextColumn get shiftNames => text().nullable()();

  /// 首次生效日（纯日期，`dateOnly` 口径）。这一天之前不产生任何发生日。
  DateTimeColumn get startDate => dateTime()();

  /// 「这次不要了」记到哪天为止（自 epoch 天数，与 `dayNumber` 同口径）。
  ///
  /// 没有它就会出现「删不掉」：在列表里删掉当前那条之后，生成器一看「没有未完成
  /// 的行、而这次的发生日还在今天之前」，下一次打开 App 又把它补出来。
  IntColumn get skipThrough => integer().nullable()();

  /// 停用：不再生成、不再顺延、不再排提醒；**已经出现的那条留着**（那是用户还没
  /// 做的一件事，替他删掉他就再也看不见了）。
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();

  DateTimeColumn get createdAt => dateTime()();
}

/// 「叠加排班表」：在主排班链之外，某套方案在指定日期范围内**额外**生效。
///
/// 独立成表而不再往 [ScheduleSpanRows] 里叠：时段表的「不重叠」是一个人一天
/// 只归一套方案的不变量（v0.9.14 用户拍板）；叠加是用户显式打开的第二层，
/// 不会让主链解析变成多解。主链该怎么算还怎么算，[ScheduleOverlayRows]
/// 只回答「今天还叠加了哪几套、各算第几轨」。
///
/// `scheduleId` 唯一：同一套方案最多叠一轨（防止自己叠自己）。其余排序靠
/// [sortOrder]（小在前），同一时刻多条闹钟的合并顺序也按它来。
class ScheduleOverlayRows extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get scheduleId => integer().unique()();

  /// 展示名；空 = 用方案自己的名字。
  TextColumn get label => text().nullable()();

  /// 展示色（ARGB）；空 = 用班次自己的颜色。
  IntColumn get color => integer().nullable()();

  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  /// 开关：关掉只是不参与当天的叠加（配置保留），不是删除。
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();

  /// 生效区间（**闭区间**、纯日期，`dateOnly` 口径）；null = 不限。
  DateTimeColumn get startDate => dateTime().nullable()();
  DateTimeColumn get endDate => dateTime().nullable()();
}

/// 计件工序表（v24）：名称 + 单价（分/件）+ 排序。计件制的「工序 × 单价」。
///
/// 单价改了对历史记录不生效 —— 计件记录里存的是**写入时的快照**
/// （见 `PieceEntry` / [SalaryPieceEntries]），所以改价只影响之后的记录。
/// 表名带 `Rows` 后缀与全库同一条约定（drift 行类叫 `SalaryProcessRow`）。
class SalaryProcesses extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  IntColumn get unitPriceCents => integer()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}

/// 计件记录表（v24）：「某天、某工序、多少件」一条。
///
/// 和 `ShiftDayExtras` 分家的理由：那张表一天一条、分钟数是主键的一部分；计件
/// 要「一天多条不同工序」且单价存快照。`day` 走 `dayNumber` 口径；`processId`
/// 只作溯源用（工序删了记录仍在，展示靠 `processName`）。
class SalaryPieceEntries extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get processId => integer().nullable()();
  IntColumn get day => integer()();
  TextColumn get processName => text()();
  IntColumn get unitPriceCents => integer()();
  IntColumn get count => integer()();
  TextColumn get note => text().nullable()();
}

@DriftDatabase(tables: [
  ShiftScheduleRows,
  ScheduleSpanRows,
  ScheduleOverlayRows,
  ShiftManualShiftRows,
  ShiftClassRows,
  ShiftCycleRows,
  ScheduleMonthSegmentRows,
  ShiftClassAlarms,
  ScheduleEvents,
  CustomAlarms,
  ShiftAlarmOverrides,
  ShiftOverlayAlarmOverrides,
  ShiftDayOverrides,
  ShiftDayExtras,
  ShiftDayNotes,
  CustomTemplates,
  RecurringSeriesRows,
  SalaryProcesses,
  SalaryPieceEntries,
])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(driftDatabase(name: 'shiftassistantpro'));

  /// 测试专用：接外部注入的 QueryExecutor（内存库 / 迁移 fixture）。
  AppDatabase.forTesting(super.e);

  /// 当前 schema 版本（备份导入时用来拒绝「来自更新版本」的库）。
  static const int schemaVersionNumber = 25;

  @override
  int get schemaVersion => schemaVersionNumber;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
        onUpgrade: (m, from, to) async {
          if (from < 25) {
            // 年假按天：`shift_day_extras` 加 `days` 列（默认 0，旧行原样保留）。
            // 表只有 v16 及以后才有（由后面的 `from < 16` 按当前 schema 建，新列
            // 自带）；极简迁移夹具缺表时跳过（照 v22 / v23 的 _tableExists 先例）。
            if (from >= 16 && await _tableExists('shift_day_extras')) {
              await m.addColumn(shiftDayExtras, shiftDayExtras.days);
            }
          }
          if (from < 24) {
            // 工资计算 · 计件：工序表 + 件数记录表（纯新增两张表，一行既有数据都不碰）。
            await m.createTable(salaryProcesses);
            await m.createTable(salaryPieceEntries);
          }
          if (from < 23) {
            // 组合模板的叠加配置列（老模板由默认空串兜底）+ 手动临时班次表。
            //
            // ⚠️ `custom_templates` 只有 v9 及以后才有，而且这个仓库的极简
            // 迁移夹具（v20→v21、v21→v22 等）有的只建了几张表 —— 所以既判
            // 版本、也判表在不在（照 v22 那段 `_tableExists` 的先例）。从 v8 及
            // 更早升上来时表由后面的 `from < 9` 按当前 schema 建，新列自带。
            if (from >= 9 && await _tableExists('custom_templates')) {
              await m.addColumn(customTemplates, customTemplates.overlays);
            }
            await m.createTable(shiftManualShiftRows);
          }
          if (from < 21) {
            // 叠加排班轨的按天闹钟覆盖（纯新增一张表）：老库的主轨按天表不动。
            await m.createTable(shiftOverlayAlarmOverrides);
          }
          if (from < 20) {
            // 叠加排班表（纯新增一张表）+ 班次闹钟锚点列（默认 0 = 固定时刻）。
            //
            // ⚠️ `shift_class_alarms` 只有 v10 及以后才有（由 `from < 10` 那段
            // 按当前 schema 建）—— 从 v9 及更早升上来时这里表还不存在，先判版本；
            // 那种老库的闹钟落在新表里时自带 anchor 默认值。
            await m.createTable(scheduleOverlayRows);
            if (from >= 10) {
              await m.addColumn(shiftClassAlarms, shiftClassAlarms.anchor);
            }
          }
          if (from < 19) {
            // 自定义闹钟加标题 + 按班次的班次名列表：纯新增两列，老行由默认值
            // （title=''、shiftNames=NULL）兜底。⚠️ custom_alarms 只有 v3 及以后
            // 才有（由 `from < 3` 那段按当前 schema 建），从 v2 及更早升上来时
            // 这里表还不存在 —— 必须判版本（同 `from >= 16` / `from >= 6` 的先例）。
            if (from >= 3) {
              await m.addColumn(customAlarms, customAlarms.title);
              await m.addColumn(customAlarms, customAlarms.shiftNames);
            }
          }
          if (from < 18) {
            // 按天调班备注：纯新增一张表，一行既有数据都不碰。
            await m.createTable(shiftDayNotes);
          }
          if (from < 17) {
            // 请假类型 + 备注：纯新增两列。
            //
            // ⚠️ **只有 v16 及以后才有这张表**（它是 `from < 16` 那段建的，而
            // 那段排在**后面**跑）。从 v15 及更早升上来时，表由那段按**当前
            // schema** 建出来，新列自带 —— 这里硬加会抛 `no such table`（照
            // v9→v10「只有 v6 及以后才有 shift_class_rows」的先例）。
            if (from >= 16) {
              await m.addColumn(shiftDayExtras, shiftDayExtras.leaveKind);
              await m.addColumn(shiftDayExtras, shiftDayExtras.note);
            }
          }
          if (from < 16) {
            // 统计页：日级请假 / 加班表 + 班次的「夜班」标记。两样都是纯新增。
            await m.createTable(shiftDayExtras);
            // ⚠️ **只有 v6 及以后才有 `shift_class_rows`**（它是 `from < 6` 那段
            // 建的，而那段排在后面跑）。从 v5 及更早升上来时，表由 `from < 6`
            // 按**当前 schema** 建出来，新列自带默认值 —— 硬加会抛
            // `no such table: shift_class_rows`（照 v9→v10 / v12→v13 两次先例）。
            if (from >= 6) {
              await m.addColumn(shiftClassRows, shiftClassRows.isNight);
            }
          }
          if (from < 15) {
            // 重复待办：每月从「单日」改成「多选几天」（位掩码），并加一列按班次
            // 选择的**班次名字**。旧的 `month_day` 迁完就删（不留死列，照 v10 删
            // `alarm_minute` 的先例）。
            //
            // ⚠️ **必须排在 `from < 11` 之前**（分支按倒序跑），而
            // `recurring_series_rows` 是 `from < 11` 那段才建的 —— 所以先判版本。
            // 从 v10 及更早升上来时，表由 `from < 11` 按**当前 schema** 建出来，
            // 新列自带默认值（照 v9→v10「只有 v6 及以后才有 shift_class_rows」、
            // v12→v13「只有 v12 才有时段两列」两次先例）。
            //
            // ⚠️ **`addColumn` 必须在 `alterTable` 之前**：`TableMigration` 只拷
            // 「新旧表都有的列」，先重建的话 `month_days` 会拿到默认值 0、迁移数据
            // 全丢。
            if (from >= 11) {
              await m.addColumn(
                  recurringSeriesRows, recurringSeriesRows.monthDays);
              await m.addColumn(
                  recurringSeriesRows, recurringSeriesRows.shiftNames);
              // 单日 → 位掩码。dirty 的 month_day（0 / >31）不动，留 0。
              await customStatement(
                'UPDATE recurring_series_rows '
                'SET month_days = (1 << (month_day - 1)) '
                'WHERE repeat_type = 2 AND month_day BETWEEN 1 AND 31',
              );
              // ignore: experimental_member_use
              await m.alterTable(TableMigration(recurringSeriesRows));
            }
          }
          if (from < 14) {
            // 按月排班：**纯新增**，一行既有数据都不碰。
            //
            // ⚠️ **必须排在 `from < 13` 之前**（分支按倒序跑、最新的一版先跑）。
            // 那一段会用 `TableMigration(shiftScheduleRows)` 重建方案表，而
            // `TableMigration` 是按**当前 schema** 重建、按列名拷数据的 —— 先加列，
            // 新列就会带着默认值一起过去；反过来则要面对「刚重建完又 ALTER」的
            // 组合。
            await m.createTable(scheduleMonthSegmentRows);
            await m.addColumn(shiftScheduleRows, shiftScheduleRows.monthly);
            await m.addColumn(
                shiftScheduleRows, shiftScheduleRows.teamSegOffsets);
            // ⚠️ **`custom_templates` 只有 v9 及以后才有**（它是 `from < 9` 那段
            // 建的，而那段排在**后面**跑）。从 v8 及更早升上来时这里它还不存在，
            // 硬加会抛 `no such table: custom_templates` —— 那种老库由 `from < 9`
            // 直接按**当前 schema** 建表，新列自带。所以先判版本再动手（照
            // v9→v10「只有 v6 及以后才有 shift_class_rows」、v12→v13「只有 v12 才
            // 有时段两列」两次先例）。真机上不会现形，只有这个仓库的 v5~v8
            // fixture 会 —— 而它们正是为此存在的。
            //
            // 模板是**三**列（不是两列）。
            if (from >= 9) {
              await m.addColumn(customTemplates, customTemplates.monthly);
              await m.addColumn(customTemplates, customTemplates.monthSegments);
              await m.addColumn(
                  customTemplates, customTemplates.teamSegOffsets);
            }
          }
          if (from < 13) {
            // 排班时段重做：段从「方案行上的两列」搬进**自己的表**，并改成
            // **不许重叠**（v0.9.12 允许重叠、按「起点最晚的赢」解析）。
            await m.createTable(scheduleSpanRows);
            // ⚠️ 那两列是 v12 才加的：从 v11 及更早升上来时这里它们**还不存在**
            // （`from < 12` 那段排在**后面**跑）。那种库从来没有过时段，不需要搬
            // —— 所以先判版本再读列（照 v9→v10 那次「只有 v6 及以后才有
            // shift_class_rows」的先例）。
            if (from >= 12) {
              await _migrateSpansToOwnTable();
            }
            // 删掉那两列（不留死列，照 v10 删 `alarm_minute` 的先例）。
            // ignore: experimental_member_use
            await m.alterTable(TableMigration(shiftScheduleRows));
          }
          if (from < 11) {
            // 重复待办：纯新增一张表 + 给待办加一列可空的 series_id。
            // 两样都不碰既有数据（addColumn 加可空列时老行自动是 null）。
            await m.createTable(recurringSeriesRows);
            await m.addColumn(scheduleEvents, scheduleEvents.seriesId);
          }
          if (from < 10) {
            // 班次闹钟：一个钟点（`alarm_minute` 列）→ 一张表（一组有序闹钟）。
            await m.createTable(shiftClassAlarms);
            // ⚠️ 只有 v6 及以后才有 `shift_class_rows`（它是 `from < 6` 那段建的）。
            // 从 v5 或更早升上来时这一段先跑，那时表还不存在 —— 硬插会
            // 「no such table: shift_class_rows」（`migration_v5_to_v6_test.dart`
            // 正是拦这个的）。那种老库的闹钟由 `from < 6` 那段直接落进新表。
            if (from >= 6) {
              // 条件只看 alarm_minute：**开关关着但时间还留着的行同样要搬** ——
              // 只挑 alarm_enabled = 1 等于把用户配好的时间吞了，界面上看不出来。
              await customStatement(
                'INSERT INTO shift_class_alarms (class_id, "order", minute, label) '
                'SELECT id, 0, alarm_minute, NULL FROM shift_class_rows '
                'WHERE alarm_minute IS NOT NULL',
              );
              // 删掉旧列（重建表）。**id 必须原样带过去** —— shift_cycle_rows 与
              // shift_day_overrides 都指着它，一变就集体指飞（不报错，只是那天
              // 变成别的班）。回归测试在 `migration_v9_to_v10_test.dart`。
              //
              // `TableMigration` 在 drift 里标着 experimental（API 可能变），这里
              // 仍然用它：它按**当前 schema 的生成代码**重建表，列定义不会写歪；
              // 手抄 DDL 那一套（v1→v2 分支那种）更适合已经不在 schema 里的历史表。
              // ignore: experimental_member_use
              await m.alterTable(TableMigration(shiftClassRows));
            }
          }
          if (from < 9) {
            // 「我的模板」（自定义模板）。纯新增一张表，不碰任何既有数据。
            await m.createTable(customTemplates);
          }
          if (from < 8) {
            // 按天改班（换班 / 请假覆盖）。纯新增一张表，不碰任何既有数据。
            await m.createTable(shiftDayOverrides);
          }
          if (from < 7) {
            // 待办的「联动闹钟」开关。默认关 = 保持旧行为（只弹通知）。
            await m.addColumn(scheduleEvents, scheduleEvents.alarmEnabled);
          }
          if (from < 5) {
            await m.createTable(shiftAlarmOverrides);
          }
          if (from < 4) {
            await m.addColumn(shiftScheduleRows, shiftScheduleRows.teamOffsets);
          }
          if (from < 3) {
            await m.createTable(customAlarms);
          }
          if (from < 2) {
            // 1) shift_type_rows 去掉 3 列（提前提醒/贪睡）：重建表
            await customStatement(
                'ALTER TABLE shift_type_rows RENAME TO shift_type_rows_old');
            // 这张历史形态的表已不在当前 schema 里，用原始 DDL 重建
            // （列与 v2~v5 生成代码完全一致），后续 from < 6 才读得到。
            await customStatement(
              'CREATE TABLE IF NOT EXISTS shift_type_rows ('
              'id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, '
              'schedule_id INTEGER NOT NULL, "order" INTEGER NOT NULL, '
              'name TEXT NOT NULL, start_minute INTEGER NULL, '
              'end_minute INTEGER NULL, '
              'is_rest INTEGER NOT NULL DEFAULT 0, '
              'color INTEGER NOT NULL DEFAULT 4284186623, '
              'alarm_enabled INTEGER NOT NULL DEFAULT 0, '
              'alarm_minute INTEGER NULL'
              ')',
            );
            await customStatement(
              'INSERT INTO shift_type_rows (id, schedule_id, "order", name, '
              'start_minute, end_minute, is_rest, color, alarm_enabled, alarm_minute) '
              'SELECT id, schedule_id, "order", name, start_minute, end_minute, '
              'is_rest, color, alarm_enabled, alarm_minute FROM shift_type_rows_old',
            );
            await customStatement('DROP TABLE shift_type_rows_old');

            // 2) shift_schedule_rows 加 3 个班组列
            await m.addColumn(shiftScheduleRows, shiftScheduleRows.teamCount);
            await m.addColumn(shiftScheduleRows, shiftScheduleRows.teamNames);
            await m.addColumn(
                shiftScheduleRows, shiftScheduleRows.ourTeamIndex);
          }
          // 必须最后跑：要读的是上面各分支整理完的 v5 形态表。
          if (from < 6) {
            await m.createTable(shiftClassRows);
            await m.createTable(shiftCycleRows);
            await _migrateRowsToTwoTier();
          }
          // v21 → v22 放在最后跑：老的 `from < 17` / `from < 18` 分支会先给
          // extras 补上 leave_kind / note、把 notes 建出来（按当前 schema 建的
          // 新表已经带 schedule_id，不该再动）。只有**旧 schema 里确实存在的
          // 表**才加列 → 回填 → 重建主键；极简迁移 fixture 缺表时跳过而不是
          // 在 `no such table` 上崩掉。
          if (from < 22) {
            final migrateExtras = from >= 16 &&
                await _tableExists('shift_day_extras');
            final migrateNotes =
                from >= 18 && await _tableExists('shift_day_notes');
            if (migrateExtras) {
              await m.addColumn(shiftDayExtras, shiftDayExtras.scheduleId);
            }
            if (migrateNotes) {
              await m.addColumn(shiftDayNotes, shiftDayNotes.scheduleId);
            }
            if (migrateExtras || migrateNotes) {
              await _migrateDayScopedRows(from,
                  extras: migrateExtras, notes: migrateNotes);
            }
            if (migrateExtras) {
              // ignore: experimental_member_use
              await m.alterTable(TableMigration(shiftDayExtras));
            }
            if (migrateNotes) {
              // ignore: experimental_member_use
              await m.alterTable(TableMigration(shiftDayNotes));
            }
          }
        },
      );

  /// v21 → v22：把日级 extras / notes 的旧行从「全局按天」挪到当天主方案名下。
  ///
  /// 解析规则与 `ScheduleChain._resolve` 同一套：取覆盖那天、起点最晚的段
  /// （起点并列按 id 大者赢）；一个段都没覆盖就落到当前方案；连当前方案都没有
  /// 时落哨兵 0（绝不抛 —— 极老夹具 / 空库升级不该因此失败）。
  ///
  /// 段表只在 `from >= 13` 时存在且已经是 v13 之后的结构（更老的版本由后面的
  /// `from < 13` 分支搬到新表，那时这步已经按当前方案兜底完成回填）。
  Future<bool> _tableExists(String name) async {
    final rows = await customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
      variables: [Variable.withString(name)],
    ).get();
    return rows.isNotEmpty;
  }

  Future<void> _migrateDayScopedRows(int from,
      {required bool extras, required bool notes}) async {
    var fallbackId = 0;
    if (await _tableExists('shift_schedule_rows')) {
      final currentRows = await customSelect(
        'SELECT id FROM shift_schedule_rows WHERE is_current = 1 LIMIT 1',
      ).get();
      if (currentRows.isNotEmpty) fallbackId = currentRows.first.read<int>('id');
    }

    final spans = <({int id, int scheduleId, int? fromDay, int? toDay})>[];
    if (from >= 13 && await _tableExists('schedule_span_rows')) {
      final rows = await customSelect(
        'SELECT id, schedule_id, start_date, end_date FROM schedule_span_rows',
      ).get();
      int? dayOf(int? seconds) => seconds == null
          ? null
          : dayNumber(DateTime.fromMillisecondsSinceEpoch(seconds * 1000,
              isUtc: true));
      for (final r in rows) {
        spans.add((
          id: r.read<int>('id'),
          scheduleId: r.read<int>('schedule_id'),
          fromDay: dayOf(r.read<int?>('start_date')),
          toDay: dayOf(r.read<int?>('end_date')),
        ));
      }
    }

    int primaryOn(int day) {
      ({int id, int scheduleId, int? fromDay, int? toDay})? best;
      for (final s in spans) {
        if (s.fromDay != null && day < s.fromDay!) continue;
        if (s.toDay != null && day > s.toDay!) continue;
        if (best == null) {
          best = s;
          continue;
        }
        final bf = best.fromDay;
        final sf = s.fromDay;
        final later = bf == null
            ? sf != null
            : (sf != null && (sf > bf || (sf == bf && s.id > best.id)));
        if (later) best = s;
      }
      return best?.scheduleId ?? fallbackId;
    }

    Future<void> remap(String table) async {
      final rows = await customSelect('SELECT DISTINCT day FROM $table').get();
      for (final r in rows) {
        final day = r.read<int>('day');
        await customStatement(
          'UPDATE $table SET schedule_id = ? WHERE day = ?',
          [primaryOn(day), day],
        );
      }
    }

    if (extras && await _tableExists('shift_day_extras')) {
      await remap('shift_day_extras');
    }
    if (notes && await _tableExists('shift_day_notes')) {
      await remap('shift_day_notes');
    }
  }

  /// v12 → v13：把方案行上的时段两列，按**旧解析结果等价**重放成一张段表。
  ///
  /// 旧规则是「覆盖那天的段里起点最晚的赢」（并列按 id 大者胜）。这里用
  /// **按边界切 → 逐区间求胜者 → 合并相邻同胜者** 的办法重放它 —— 天然无损，
  /// 不必为「外段被内段截断之后还要接着用」那种形状做特判（那正是段独立成表的
  /// 理由：同一套方案会因此产生**两段**）。
  ///
  /// **日期一律走 `dayNumber`**（自 epoch 天数）：起点为空的段用 −∞ 哨兵、终点为
  /// 空的用 +∞，写回时再换回 null。
  Future<void> _migrateSpansToOwnTable() async {
    // **直接读原始列**：那两列已经从 schema 里删掉了（生成的行类上不再有 getter），
    // 而迁移必须在 `TableMigration` 把它们删掉**之前**读到它们（照 v1→v2 那段用
    // 原始 SQL 读历史表的先例）。
    //
    // drift 把 `DateTime` 存成 unix **秒**，所以读回来是 int。
    final raw = await customSelect(
      'SELECT id, effective_from, effective_to FROM shift_schedule_rows',
    ).get();
    int? dayOf(int? seconds) => seconds == null
        ? null
        : dayNumber(
            DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true));

    final src = <({int id, int? from, int? to})>[];
    for (final r in raw) {
      final id = r.read<int>('id');
      final from = dayOf(r.read<int?>('effective_from'));
      final to = dayOf(r.read<int?>('effective_to'));
      if (from == null && to == null) continue; // 不在时间线上
      src.add((id: id, from: from, to: to));
    }
    src.sort((a, b) => a.id.compareTo(b.id));
    if (src.isEmpty) return;

    // 远比任何真实日期的 dayNumber 小 / 大。
    const int negInf = -1 << 40;
    const int posInf = 1 << 40;
    int lo(({int id, int? from, int? to}) r) => r.from ?? negInf;
    int hi(({int id, int? from, int? to}) r) => r.to ?? posInf;

    // 边界点：每段的起点，以及每段终点的**次日**。
    final points = <int>{};
    for (final r in src) {
      points.add(lo(r));
      if (hi(r) < posInf) points.add(hi(r) + 1);
    }
    final bounds = points.toList()..sort();

    // 逐区间求胜者（全按 v0.9.12 的旧规则）；没人覆盖的区间跳过 ——
    // 那些天本来就归「其余时间」。
    int? winnerOf(int day) {
      ({int id, int? from, int? to})? best;
      for (final r in src) {
        if (day < lo(r) || day > hi(r)) continue;
        // 起点并列时**靠后的赢**（src 按 id 升序，所以 >= 就是「后建的那套赢」）。
        if (best == null || lo(r) >= lo(best)) best = r;
      }
      return best?.id;
    }

    final segs = <({int scheduleId, int from, int to})>[];
    // **循环跑满 bounds.length 轮**：最后一个边界之后还有一段开到 +∞ 的区间
    // （「一直持续」全靠它）—— 写成 `i + 1 < bounds.length` 会把它整段漏掉。
    for (var i = 0; i < bounds.length; i++) {
      final day = bounds[i];
      final end = (i + 1 < bounds.length) ? bounds[i + 1] - 1 : posInf;
      final w = winnerOf(day);
      if (w == null) continue;
      // 与上一段同胜者且**首尾相接** → 并进上一段（这一步就是「接着用」的来源）。
      if (segs.isNotEmpty &&
          segs.last.scheduleId == w &&
          segs.last.to == day - 1) {
        segs[segs.length - 1] = (scheduleId: w, from: segs.last.from, to: end);
      } else {
        segs.add((scheduleId: w, from: day, to: end));
      }
    }

    DateTime? asDate(int n) => (n == negInf || n == posInf)
        ? null
        : DateTime.fromMillisecondsSinceEpoch(
            n * Duration.millisecondsPerDay,
            isUtc: true,
          );
    for (final s in segs) {
      await into(scheduleSpanRows).insert(ScheduleSpanRowsCompanion.insert(
            scheduleId: s.scheduleId,
            startDate: Value(asDate(s.from)),
            endDate: Value(asDate(s.to)),
          ));
    }
  }

  /// v5 → v6：把「每天一行」的班次拆成
  /// 班次定义（shift_class_rows）+ 周期序列（shift_cycle_rows）。
  ///
  /// 字段完全相同的行合并成同一个定义 —— 12 天里 4 个「白班」迁完只剩 1 个。
  Future<void> _migrateRowsToTwoTier() async {
    final rows = await customSelect(
      'SELECT schedule_id, "order", name, start_minute, end_minute, is_rest, '
      'color, alarm_enabled, alarm_minute FROM shift_type_rows '
      'ORDER BY schedule_id, "order"',
    ).get();

    final idBySignature = <String, int>{};
    final definitionsInSchedule = <int, int>{};
    var nextClassId = 1;

    for (final r in rows) {
      final scheduleId = r.read<int>('schedule_id');
      final name = r.read<String>('name');
      final startMinute = r.read<int?>('start_minute');
      final endMinute = r.read<int?>('end_minute');
      final isRest = r.read<int>('is_rest') != 0;
      final color = r.read<int>('color');
      final alarmEnabled = r.read<int>('alarm_enabled') != 0;
      final alarmMinute = r.read<int?>('alarm_minute');
      final order = r.read<int>('order');

      final signature = <Object?>[
        scheduleId,
        name,
        startMinute,
        endMinute,
        isRest,
        color,
        alarmEnabled,
        alarmMinute,
      ].join('|');

      var classId = idBySignature[signature];
      if (classId == null) {
        classId = nextClassId++;
        idBySignature[signature] = classId;
        final orderInList = definitionsInSchedule[scheduleId] ?? 0;
        definitionsInSchedule[scheduleId] = orderInList + 1;
        await customInsert(
          'INSERT INTO shift_class_rows '
          '(id, schedule_id, "order", name, abbr, start_minute, end_minute, '
          'is_rest, color, alarm_enabled) '
          'VALUES (?, ?, ?, ?, NULL, ?, ?, ?, ?, ?)',
          variables: [
            Variable.withInt(classId),
            Variable.withInt(scheduleId),
            Variable.withInt(orderInList),
            Variable.withString(name),
            // ⚠️ Variable.withInt 的形参是非空 int，插可空列必须用
            //    Variable<int>(null) 这种构造，否则编译不过。
            Variable<int>(startMinute),
            Variable<int>(endMinute),
            Variable.withInt(isRest ? 1 : 0),
            Variable.withInt(color),
            Variable.withInt(alarmEnabled ? 1 : 0),
          ],
        );
        // 闹钟落进 v10 那张新表。**`from < 10` 那段排在 `from < 6` 之前**，
        // 所以从 v5 一升上来时新表已经建好了；顺序一颠倒这段就会打到不存在的表上。
        if (alarmMinute != null) {
          await customInsert(
            'INSERT INTO shift_class_alarms (class_id, "order", minute, label) '
            'VALUES (?, 0, ?, NULL)',
            variables: [
              Variable.withInt(classId),
              Variable.withInt(alarmMinute),
            ],
          );
        }
      }

      await customInsert(
        'INSERT INTO shift_cycle_rows (schedule_id, "order", class_id) '
        'VALUES (?, ?, ?)',
        variables: [
          Variable.withInt(scheduleId),
          Variable.withInt(order),
          Variable.withInt(classId),
        ],
      );
    }

    await customStatement('DROP TABLE IF EXISTS shift_type_rows');
  }
}
