# 决策与坑 · 工资计算（v0.15.4 起）

> 只读这一节；改工资相关代码前先看这里。范围：`domain/salary_*.dart`、`domain/piece_work.dart`、`domain/statutory_holiday.dart`、`features/salary/`、`AppSettings` 的 `salary*` 字段、`SalaryProcesses` / `SalaryPieceEntries` 两张表。

## 开关与入口

- **支持者专属功能开关，默认关**：prefs 键 `salaryEnabled`，与 `overlaySchedules` 同一条路 —— `AppSettings.salaryEnabled`、`salaryFeatureActive = supporterUnlocked && salaryEnabled`、模块级 `salaryFeatureActive`（给非 Riverpod 路径读）、`salaryFeatureActiveProvider`（界面读）。**关掉只是不显示，不清配置**（`salaryConfig` / `salaryDayOverrides` 留在 prefs）；`resetToDefaults` 才复位。
- **计件录入有两个入口**（v0.15.6 二期）：工资页「计薪记录 → 记一笔」，以及日历单日「调整班次」面板里的「记一件」（`ShiftOverrideIntent.piece`，`Key('shift-override-piece')`，`showShiftOverridePicker(showPieceAction: true)`）。显示条件写死在 `calendar_screen.dart` 的 `adjustDays`：`days.length == 1 && ref.read(salaryFeatureActiveProvider) && parseSalaryConfig(appSettingsProvider.salaryConfigJson).mode == SalaryPayMode.piece`；多天区间不显示（记录属于某一天）。点「记一件」走 `_addPieceEntry`：读 `pieceProcessesProvider.future`，空工序只 `showGlassSnack(salaryProcessEmpty)`；否则 `showSalaryPieceSheet(initialDay: day, processes: ...)` → `addPieceEntry` → `Haptics.commit()` → 「已记录」。**不重排闹钟**（计件记录不影响当天归哪套）。改这块时 `calendar_piece_entry_test` 与 `shift_override_picker_test` 盯着「关着 / 非计件时面板不变」。
- **入口只两处**：统计页 `StatsPeriodHeader` 下方的 `SalaryEntryCard`（仅 `salaryFeatureActiveProvider` 为真时渲染；未配置显示引导文案，已配置显示当月应发）；支持者页「支持者功能」里的开关卡（`Key('supporter-salary-switch')`，与「附加排班」并列）和打开后的「打开工资计算」行（`Key('supporter-salary-open')`）。
- **改动支持者页卡序时要顺手改测试**：`supporter_screen_test` 与 `christmas_celebration_test` 的「圣诞外观开关」会被新卡挤到首屏之外，已改为 `scrollUntilVisible`。新插一张卡都先跑这两条。

## 计薪口径（与国标 / 常见做法对齐，别再改回去）

- **小时工资折算只有一处**：`hourlyWageCentsOf`（`salary_tax.dart`）→ `hourlyFromBaseCents`（`salary_config.dart`），`base × 6000 ÷ (计薪天数百分之一天 × 日标准分钟)`，默认 21.75 天 × 480 分钟。全 app（含反推时薪、日薪加班折算）都用它。
- **金额全程用分（`int`）**：按分钟汇总完再 `salaryRoundDiv` 半进位取整一次到分；不允许先按天取整再相加（会差几毛）。`salaryRoundDiv` 对负数也对半进位。
- **月薪制**：基本工资 + 固定补贴 + 月度补贴 + 其他加项。工作日超日标准的部分按 150%、休息日按 200%、法定节假日按 300%（`holidayTotalMode=false` 另付 300%；`true` 合计 300% 即只补 200%）。**明细里基本工资 / 固定补贴 0 不加行**。每班扣休息分钟从工时里扣（扣完少于 0 按 0）。请假只在工作日扣（年假默认 0%、事假 100%、病假 / 其他可调）。
- **调休抵扣**：先抵工作日加班、再抵休息日加班、**法定节假日不抵**；抵不完的记 `uncoveredCompMinutes` 并出「调休未抵完」提示，**不扣工资**。
- **综合工时**（`comprehensive=true`）：工作日正常 + 工作日加班 + 休息日工时合并，超过月标准（默认 9920 分 = 165h20m）的部分按工作日倍率；休息日不单独 200%；**法定节假日单独 300%、不并入超额比较**。
- **时薪制**：日标准内 100%、超出按工作日倍率；休息日 200%、法定日 300%（不读 `holidayTotalMode`）；有排班按排班工时，没排班按当天补记工时。**日薪制**：出勤一天拿一天，工作日超时按加班、休息日不另加、法定日合计补到 300%；`baseCents = 日薪 × 出勤天`。
- **计件制**：按工序聚合（同工序多条合并为一行），单价用写入时的快照；忽略 0 件。工序被删后记录仍保留、显示快照名。
- **夜班津贴**：按班（`nightShifts`）或按小时（`nightMinutes` 的实际工时）。只有带夜班标记且出勤的班才算。
- **社保公积金**（个人）：默认养老 8% / 医疗 2% / 失业 0.5% / 公积金 12%（基点），基数默认当月应发、可手填；可设基数下限 / 上限（0 表示不限）。当月没开社保时不算。
- **个税**：累计预扣。累计应纳税所得额 = 本年此前各月应发 + 当月应发 − 5000 × 月数 − 此前各月社保公积金（按月应发算） − 当月社保公积金 − 专项附加 × 月数；7 级综合所得税率表（`cumulativeTaxCents`）；当月税 = 累计应纳税额 − 已预扣（`taxPriorWithheldCents` 可填年中启用的此前已预扣），小于 0 按 0。`taxContextForMonth` 对四种计薪方式都生效（时薪 / 日薪 / 计件有多个收入月时也要累计）。
- **法定节假日**：`domain/statutory_holiday.dart`（内置 holiday_table 的法定日集合 + 放假区间 / 调休上班日）；`salaryDayKindOf` 五层优先级：手动覆盖 > 法定日 > 放假区间非工作日归休息日 > 调休上班日 / 周末 > 排班；空白表（跟随法定节假日）按法定判。**跨零点夜班整段归上班开始那天**，跨月也不拆。

## 日期性质覆盖与读流程

- `salaryDayOverrides`（prefs JSON）：`{"<dayNumber>":"workday|restday|statutoryHoliday"}`，用 `salaryDayOverridesFromJson` / `salaryDayOverridesToJson` 容错读写（坏键忽略、空串为空表）。
- **工资结果全部现算**，不落表：`salaryForCalendarMonth` 现算个税累计上下文再 `salaryFor`；年视图 12 个月 `combineSalaryResults`（明细按「是否减项 + 标签」合并，`days` 也合并）。
- **计薪记录（时薪 / 日薪）复用 `ShiftDayExtras` 的加班行**（与日历共表）；日薪制「出勤一天」= 记一条等于日标准工时的加班行，日薪制里出了排班也算出勤。
- **`SalaryReverseHourlySheet` 自己经 `ref.read(provider.future)` 读排班与补记**：设置页可能不经工资页直接打开，此时 `activeScheduleProvider` 未被别处 watch 过，同步 `ref.read(...).valueOrNull` 拿到 null（v0.15.4 测试实测）。**日期性质覆盖也要一起读**（`appSettingsProvider.salaryDayOverridesJson` → `salaryDayOverridesFromJson` → `dayOverrides:`）：v0.15.4 漏传，真机上把 12/22 覆盖成法定节假日后，反推时薪仍按 150% 算（¥6.73 而不是 ¥5.60），与工资页对不上；v0.15.5 已修，`salary_settings_test` 有一条用例盯着。
- **年视图里「这段时间没有…记录」只在整段期间都没记录时才提示**：`_salaryPiece` / 时薪 / 日薪是**逐月**加这些提示的，`combineSalaryResults` 原来做并集，于是 12 月记了计件、1–11 月空月的提示会带上来（v0.15.4 真机实测弹在顶部）。v0.15.5 在合并后对 `salaryWarnNoHours` / `salaryWarnNoDays` / `salaryWarnNoPieces` 三条做「只要有一个月没有这条提示就删掉」。
- **设置页表单的回填**：`AppSettingsNotifier._load()` 是异步的，设置页首帧拿到的 `initialConfig` 是默认值；`SalarySettingsForm.didUpdateWidget` 在 `initialConfig` 变化且 `_cfg == oldWidget.initialConfig`（用户还没保存过）时重建控制器。控制器字段不能声明成 `late final`（恢复默认 / 回填要重新赋值，否则 `LateInitializationError`）。

## 坑

- **表单字段的单位放 `suffixText`，不放标签里**：`GlassField` 的标签是 `maxLines: 1` + 省略号；「基数下限（元，0 不限）」这类长标签在 320 宽 / 大字号 / 英文下会被截（`text_fit_guard` 实测）。工时与社保倍率行改为两行排或整行，别三列并排塞英文长标签。
- **计件明细副标题**：「`3 件 · 合计 ¥7.50`」（`salaryPieceDetail`）。原来只写「3 件 · ¥7.50」，与行尾金额重复又容易被读成单价（v0.15.4 真机实测后于 v0.15.5 改写）。
- **导出/明细行的顺序**：月薪先基本工资、固定补贴，再加班 / 夜班 / 请假 → `finishSalary` 末尾追社保 / 公积金 / 个税 / 其他扣项；`salary_calc_test` 里多处按 `lines.single` / `lines.last` 断言，改顺序要同步。
- **CSV 导出**：UTF-8 BOM + `\r\n`、RFC4180 转义（含逗号 / 引号 / 换行时整格加引号并把 `"` 写成 `""`）、扣款项写负数、表头跟 `L10n.locale`；走 `BackupIo.saveTempFile`（SAF），文件写临时目录再保存。
- **`showGlassSheet` 调用点挪文件会撞 `glass_sheet_handle_guard_test`**：它按文件数 `showGlassSheet<` 与 `GlassSheetPanel(`，二者必须在同一个文件里配对；弹层工厂函数（`showSalaryProcessSheet` / `showSalaryReverseHourlySheet`）放 `salary_piece_reverse_sheets.dart`，调用方只调工厂。
- **part 文件里的方法不能调 `setState`（protected）**：`salary_settings_sections.dart` 是 part，经 `_setState` 转发；`build` 必须留在类体（`salary_settings_form.dart`），extension 不能 override。
- **E14**：`salary_screen.dart`（~780 行）再长就继续往 `salary_cards.dart` / `salary_widgets.dart` 拆；`salary_settings_form.dart` / `salary_settings_sections.dart` / `salary_sheets.dart` / `salary_piece_reverse_sheets.dart` 各自都留了余量。
- **视觉工装屏单**：`111_salary_empty`、`112_salary_month`、`113_salary_hourly`、`114_salary_piece`、`115_salary_settings`、`116_supporter_salary_on`；`screenExtraPrefs` 里注入 `supporterUnlocked` / `salaryEnabled` / `salaryConfig`（三种计薪各一份 JSON 样本）。注意 `115` 若从 prefs 读配置要看 `didUpdateWidget` 回填是否生效。
