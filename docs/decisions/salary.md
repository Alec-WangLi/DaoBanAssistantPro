# 决策与坑 · 工资计算（v0.15.4 起；v0.15.7 补字段 / 就地说明 / AI 填写助手；v0.15.8 AI 助手 2.0；v0.15.9 资料模板 / 月度对账；v0.15.10 年终奖提示去重；v0.15.11 资料页第三组自动带入）

> 只读这一节；改工资相关代码前先看这里。范围：`domain/salary_*.dart`、`domain/piece_work.dart`、`domain/statutory_holiday.dart`、`features/salary/`、`AppSettings` 的 `salary*` 字段、`SalaryProcesses` / `SalaryPieceEntries` 两张表。

## 开关与入口

- **支持者专属功能开关，默认关**：prefs 键 `salaryEnabled`，与 `overlaySchedules` 同一条路 —— `AppSettings.salaryEnabled`、`salaryFeatureActive = supporterUnlocked && salaryEnabled`、模块级 `salaryFeatureActive`（给非 Riverpod 路径读）、`salaryFeatureActiveProvider`（界面读）。**关掉只是不显示，不清配置**（`salaryConfig` / `salaryDayOverrides` 留在 prefs）；`resetToDefaults` 才复位。
- **计件录入有两个入口**（v0.15.6 二期）：工资页「计薪记录 → 记一笔」，以及日历单日「调整班次」面板里的「记一件」（`ShiftOverrideIntent.piece`，`Key('shift-override-piece')`，`showShiftOverridePicker(showPieceAction: true)`）。显示条件写死在 `calendar_screen.dart` 的 `adjustDays`：`days.length == 1 && ref.read(salaryFeatureActiveProvider) && parseSalaryConfig(appSettingsProvider.salaryConfigJson).mode == SalaryPayMode.piece`；多天区间不显示（记录属于某一天）。点「记一件」走 `_addPieceEntry`：读 `pieceProcessesProvider.future`，空工序只 `showGlassSnack(salaryProcessEmpty)`；否则 `showSalaryPieceSheet(initialDay: day, processes: ...)` → `addPieceEntry` → `Haptics.commit()` → 「已记录」。**不重排闹钟**（计件记录不影响当天归哪套）。改这块时 `calendar_piece_entry_test` 与 `shift_override_picker_test` 盯着「关着 / 非计件时面板不变」。
- **入口只两处**：统计页 `StatsPeriodHeader` 下方的 `SalaryEntryCard`（仅 `salaryFeatureActiveProvider` 为真时渲染；未配置显示引导文案，已配置显示当月应发）；支持者页「支持者功能」里的开关卡（`Key('supporter-salary-switch')`，与「附加排班」并列）和打开后的「打开工资计算」行（`Key('supporter-salary-open')`）。
- **改动支持者页卡序时要顺手改测试**：`supporter_screen_test` 与 `christmas_celebration_test` 的「圣诞外观开关」会被新卡挤到首屏之外，已改为 `scrollUntilVisible`。新插一张卡都先跑这两条。

## 计薪口径（与国标 / 常见做法对齐，别再改回去）

- **小时工资折算只有一处**：`hourlyWageCentsOf`（`salary_tax.dart`）→ `hourlyFromBaseCents`（`salary_config.dart`），`base × 6000 ÷ (计薪天数百分之一天 × 日标准分钟)`，默认 21.75 天 × 480 分钟。全 app（含反推时薪、日薪加班折算）都用它。
- **金额全程用分（`int`）**：按分钟汇总完再 `salaryRoundDiv` 半进位取整一次到分；不允许先按天取整再相加（会差几毛）。`salaryRoundDiv` 对负数也对半进位。
- **月薪制**：基本工资 + 固定补贴 + 奖金（`bonusCents`，每月固定，经 `addNightAndAllowances` 首行进应发；各月不同用「按月补发 / 补扣」补差额）+ 月度补贴 + 其他加项。工作日超日标准的部分按 150%、休息日按 200%、法定节假日按 300%（`holidayTotalMode=false` 另付 300%；`true` 合计 300% 即只补 200%）。**明细里基本工资 / 固定补贴 0 不加行**。每班扣休息分钟从工时里扣（扣完少于 0 按 0）。请假只在工作日扣（年假默认 0%、事假 100%、病假 / 其他可调）。
- **调休抵扣**：先抵工作日加班、再抵休息日加班、**法定节假日不抵**；抵不完的记 `uncoveredCompMinutes` 并出「调休未抵完」提示，**不扣工资**。
- **综合工时**（`comprehensive=true`）：工作日正常 + 工作日加班 + 休息日工时合并，超过月标准（默认 9920 分 = 165h20m）的部分按工作日倍率；休息日不单独 200%；**法定节假日单独 300%、不并入超额比较**。
- **时薪制**：日标准内 100%、超出按工作日倍率；休息日 200%、法定日 300%（不读 `holidayTotalMode`）；有排班按排班工时，没排班按当天补记工时。**日薪制**：出勤一天拿一天，工作日超时按加班、休息日不另加、法定日合计补到 300%；`baseCents = 日薪 × 出勤天`。
- **计件制**：按工序聚合（同工序多条合并为一行），单价用写入时的快照；忽略 0 件。工序被删后记录仍保留、显示快照名。
- **夜班津贴**：按班（`nightShifts`）或按小时（`nightMinutes` 的实际工时）。只有带夜班标记且出勤的班才算。
- **社保公积金**（个人）：默认养老 8% / 医疗 2% / 失业 0.5% / 公积金 12%（基点），基数默认当月应发、可手填；可设基数下限 / 上限（0 表示不限）。当月没开社保时不算。
- **个税**：累计预扣。累计应纳税所得额 = 本年此前各月应发 + 当月应发 − 5000 × 月数 − 此前各月社保公积金（按月应发算） − 当月社保公积金 −（专项附加 + 其他税前扣除 + 企业年金）× 月数；7 级综合所得税率表（`cumulativeTaxCents`）；当月税 = 累计应纳税额 − 已预扣（`taxPriorWithheldCents` 可填年中启用的此前已预扣），小于 0 按 0。`taxContextForMonth` 对四种计薪方式都生效（时薪 / 日薪 / 计件有多个收入月时也要累计）。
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
- **视觉工装屏单**：`111_salary_empty`、`112_salary_month`、`113_salary_hourly`、`114_salary_piece`、`115_salary_settings`、`116_supporter_salary_on`、`117_salary_ai`（v0.15.7）、`118_salary_ai_preview`（v0.15.8，宿主 `_SalaryAiPreviewHost` 直接渲染 `SalaryAiPreview`，因为预览只在解析后出现、117 拍不到）；`screenExtraPrefs` 里注入 `supporterUnlocked` / `salaryEnabled` / `salaryConfig`（三种计薪各一份 JSON 样本）。注意 `115` 若从 prefs 读配置要看 `didUpdateWidget` 回填是否生效。

## v0.15.7：补齐的结构性字段与口径（2026-12-22）

> **隐私红线**：用户提供过真实工资条用于核对口径，**不得把任何真实数字写进仓库、文档、测试、提示词示例或记忆**；所有示例一律用虚构数字（设置页「示例对照（虚构数字）」与 `salary_ai_assistant_test` 里的数字都是虚构的）。

- **奖金 `bonusCents`**：每月固定，进应发（`draft.bonusCents`，明细行 `salaryLineBonus` 在 `addNightAndAllowances` 里最先加）；四种计薪方式都走 `addNightAndAllowances`，所以时薪 / 日薪 / 计件也能填。某个月奖金不同：把常见月度奖金填在 `bonus`，差额用「按月补发 / 补扣」补。
- **按月补发 / 补扣 `monthAdjustments`**：`Map<int,int>`，键 = `year*100+month`，值 = 分（正补发、负补扣）。
  - prefs JSON 里存成规范字符串 `monthAdjust`：`monthAdjustmentsToJson` 键 `yyyy-MM` 升序、丢 0 与越界；`monthAdjustmentsFromJson` 容错（坏键 / 坏值 / 绝对值 > 99,999,999.99 元逐条丢弃，接受 JSON 字符串或 Map）。
  - `monthAdjustmentInRange(config, fromDay, toDay)` 按**月份与区间有重叠**求和（因此单月视图 / 跨月区间都能带出落在其中的月份）；`finishSalary` 加一行 `salaryLineBackPay`（正）或 `salaryLineBackDeduct`（负，`isDeduction: true`），直接加减应发；四种计薪方式都生效。
- **企业年金 `annuityCents`**：`finishSalary` 在社保 / 公积金之后、个税之前加一条扣款行 `salaryLineAnnuity`（从到手现金里扣，不从应发里扣），同时计入 `cumulativeTaxableCentsFor` 的按月扣除项（既扣现金也减税）。
- **其他税前扣除 `taxOtherMonthlyCents`**：只进 `cumulativeTaxableCentsFor`（按累计月数减），不从工资里扣现金、不单独出行；设置页填在个税分组、社保分组里另有「企业年金」。
- **加班费次月发放 `overtimeNextMonth`**（仅月薪制）：`salaryFor` 在 `mode == monthly && overtimeNextMonth` 时用 `salaryDayFactsFor` 取**上一个自然月**（`from` 前一个日历月 1 日 ~ 月末，跨年照算）的逐日事实作 `overtimeFacts` 传给 `fillMonthlySalary`。`fillMonthlySalary` 里**加班三类分钟、综合工时超额、非综合的调休抵扣**都按 `overtimeFacts` 算；**基本工资、固定补贴、奖金、请假扣款、夜班、出勤天数、`normalWorkedMinutes` / `workMinutes`** 仍按本月 `facts`。注意：只影响 `salaryFor`（含 `salaryForCalendarMonth` 与年视图逐月调用）；月薪制以外不生效。
- **综合工时月标准口径 `monthlyStandardMode`**：`fixed`（默认，用 `monthlyStandardMinutes`，默认 9920 分 = 165h20m）或 `statutoryWorkdays`（`statutoryWorkdaysInMonth` 数当月 `salaryDayKindOf(hasShiftEntry:false, hasWorkingShift:false)` 判为 `workday` 的天数，× `dailyStandardMinutes` 得 `monthlyStdOverride`）。**`overtimeNextMonth` 打开时 `statutoryWorkdays` 取上一个自然月的工作日数**（因为加班工时来自上月排班）。例：2026-11 共 21 个工作日 × 8h = 168h。
- **小时工资整数分子一次算完**：`salaryPayCentsForMinutes(config, minutes, percent)` = `salaryRoundDiv(加班基数 × minutes × percent, 月计薪天数 × 日标准分钟)`（E19 唯一口径）。月薪制的加班 / 请假扣款 / 综合工时超额、时薪制**未填时薪**时的兜底、日薪制工作日超时都用它；小时工资展示仍走 `hourlyWageCentsOf`（整分）。例：5000 元 ÷ 21.75 ÷ 8，1 小时 150% 以前先舍成 28.74 × 1.5 = 43.11 元，现在 43.10 元。**显式填了时薪**（`hourlyRateCents > 0`）仍按整分时薪乘（`rate × minutes × percent ÷ 6000`），因为用户填的就是整分单价。

## v0.15.7：就地说明 / 虚构示例 / AI 填写助手

- **设置页就地提示**：`salary_settings_sections.dart` 的 `_section(title, {hint})` 在标题下画一句 `salaryHint*`；每个分组（工资构成 / 夜班 / 加班 / 工时 / 请假 / 社保 / 个税 / 其他 / 工序 / 按月补发）都有；`_switchRow` 供「加班费次月发放」等开关行复用（标题 + 副标题 + `GlassSwitch`，窄窗不挤）。
- **虚构示例对照**：`L10n.salaryExampleLines`（12 行，数字全部虚构），折叠卡默认收起，`Key('salary-example-toggle')`；**不要**把示例换成任何真实工资条。
- **AI 填写助手（方案二）**：
  - 纯逻辑在 `domain/salary_ai_assistant.dart`：`buildSalaryAiPrompt()` 取 `L10n.salaryAiPrompt`（中英 raw 三引号常量在 `l10n.dart`，末尾注明模板数字为虚构示例）；`parseSalaryAiReply(text, base:)` 返回 `SalaryAiImportResult(config, changes, ignored)`，**不抛异常**。
  - 解析：整段 JSON（或夹在说明里的 `{...}`）优先；否则逐行 `key=value` / `key: value`（容忍围栏、列表符号、反引号 / 加粗、引号、全角冒号、单位 `元/小时`、`%`、中文枚举与开关词）。金额用 `parseYuanToCents`（不接受负，`monthAdjust` 例外：`YYYY-MM:金额` 可负、可多行、0 删除）；百分比 → 基点 ×100、小时 → 分钟 ×60、天 → 百分之一天 ×100。认不出的键与非法值进 `ignored`，与现值相同的不进 `changes`。
  - 界面 `features/salary/salary_ai_screen.dart`（`SalaryAiAssistantScreen`，视觉屏 `117_salary_ai`）：`salary-ai-copy` 复制提示词（`Clipboard.setData`，不联网）、`salary-ai-paste-field` 多行粘贴、`salary-ai-parse` 预览改动与未识别行、`salary-ai-apply` 把配置 `Navigator.pop` 回设置表单。设置页 `_openAiAssistant` 以 `_formConfigDraft()`（表单当前手填值，非法项回退 `_cfg`）为基准，避免把未保存的输入冲掉；应用后只回填表单并提示，**仍需用户点保存才写 prefs**。无改动且无 ignored 时提示 `salaryAiParseFailed` 不出现应用按钮。
  - 隐私：App 不联网；提示词本身只有字段说明、不含用户数字；界面与帮助都提醒工资条属个人隐私、只发给可信 AI。
- **帮助**：`help_content.dart` 第一组在「统计」之后新增「工资计算」小节 4 条（字段对照 / 加班费对不上 / AI 助手 / 社保个税 App 对应）；`help_center_screen.dart` 功能简介新增 `guidePayTitle`（第 12 条），`help_center_test` 的 `_guideTitles` 与 markdown 名单同步。
- **测试**：`salary_config_test` +4、`salary_calc_test` +6、`salary_ai_assistant_test` +8（新文件）、`salary_settings_test` +6；单测 1809 → **1833**（`ci.yml` 同步）；新增视觉屏 `117_salary_ai`（`text_fit_guard` 全尺寸通过）。
- **E14 余量**：`salary_calc.dart` 已 789 行（≤800，再加东西先拆）；`salary_settings_sections.dart` ~752、`salary_ai_assistant.dart` ~756、`salary_settings_form.dart` ~631、`salary_ai_screen.dart` ~198。

## 方案三调研：工资条 → 设置「反推向导」（v0.15.7 只记结论，未实现）

用户在 v0.15.7 提过「方案三可以先记下，看着还不错，不知道可行性高不高」，本轮未写代码，结论如下：

- **难点不在算，在「归类 + 口径」**：每家公司的工资条项目名与组成差异极大（岗位 / 岗技 / 等级工资、绩效、全勤、工龄、上岗、保留、通讯、交通、餐补、夜班津贴、加班费、补发 / 补扣、代扣代缴……），同一项在不同公司可能属于基本工资、固定补贴或其他月度补贴；加班基数可能是基本工资或基本 + 固定；加班费可能当月发或次月发；综合工时月标准可能是固定工时或当月法定工作日 × 8；社保基数可能按应发或固定基数，公积金基数又常与社保不同；企业年金、个税 App 的「本期其他扣除」与专项附加扣除并不都出现在工资条上。App 现在的设计就是「口径全部可调」，没有唯一法定算法，所以反推必然是多解或需要用户确认假设。
- **只靠总额数字反推不可靠**：同一个应发 / 到手可以由多组配置凑出来（如固定补贴 vs 其他补贴、奖金 vs 补发），条件不足、解不唯一；必须结合工资条项目名和个税 App 数据。
- **可做的两种形态**：
  1. **离线引导式向导（规则引擎 + 校验）**：让用户录入或粘贴一个月工资条的项目名与金额、个税 App 的专项附加 / 其他扣除，按关键词字典给出字段映射建议 → 让用户改「归类不对」的行 → 生成候选配置 → **用该月排班重算应发 / 到手 / 个税并与工资条实际数字对照**，差异大时列出最可能的缺口（漏了奖金 / 加班费次月 / 基数不对 / 综合工时口径）。对常见工资结构可行，但需要持续维护项目名词典，遇到非常规公司仍要用户手改；且校验需要该月的排班与请假加班记录、日历法定数据一致，否则差异无法归因。
  2. **只从金额反推**：条件不足、不唯一，不建议作为主打。
- **成本粗估**：先只做「对照校验」（输入工资条各项 → 看 App 算出的应发 / 到手 / 个税与实际差多少，1–2 天）；再做完整向导（项目字典 + 归类步骤 + 校验 + 用例，约 1–2 周，还要加上多套虚构工资条样本做回归）。全程离线可行，不涉及联网与隐私外发。
- **建议**：本次已上线「AI 填写助手 + 就地提示 + 虚构示例 + 帮助」作为更轻的替代（任意工资项目名由外部 AI 理解，用户只在 App 内确认字段）；先看测试版反馈，再决定是否做离线反推向导。若做，优先做第 1 种形态的「校验」部分，再叠加规则词典，不做纯数字反推。

## v0.15.8：AI 填写助手 2.0（提示词 / 解析 / 预览）

背景：旧提示词让 AI 照抄模板里的占位默认值（如 `comprehensive=false`、`overtimeBaseMode=basicPlusFixed`），还把夜班津贴月总额当成每班金额、把工资条个税税额填成专项附加扣除；预览又把说明句混进「没认出的行」、未变字段完全看不见、不能逐项取舍。实测核对后用户拍板「按这个做」。

- **提示词**（`l10n.dart` `_salaryAiPromptZh/_En`）：只写有把握的字段；明确不要照抄占位默认值（0 / false / 150 / 200 / 300 / 21.75 / 165.33 / 8 / 2 / 0.5 / 12）；以「说明：」开头写假设、归属与省略原因，然后一行一个 `key=value`，不出表格；高风险字段逐条给规则（`night` 每班 = 月夜班津贴总额 ÷ 夜班数；`comprehensive` 只在确认或能由加班费验算时写 true，拿不准省略；`monthStandardMode` 只在综合工时且知道口径时写；`overtimeBaseMode` 用「加班费 ÷ 加班小时 ÷ 倍率」对算；`taxSpecial` 只来自个税 App、绝不填工资条税额；`breakMinutes` 拿不准省略；`bonus` 按月 vs `monthAdjust`；社保 / 公积金基数与比例反推；`taxSpecial` / `taxOther` / `annuity` 区分），示例为自洽虚构值（`basic=5000` `fixed=300` `overtimeBaseMode=basic` `night=70` `monthStandardMode=statutoryWorkdays` `comprehensive=true` `taxSpecial=1500` `monthAdjust=2026-11:40`），末尾自查（若有班数 / 夜班数 / 每班时长 / 加班小时，验算加班费与应发合计并与工资条对照）。**提示词仍然不含任何真实用户数字。**
- **解析**（`salary_ai_assistant.dart` + part `salary_ai_parsing.dart`，拆 part 守 E14）：`_extractEntries` 把围栏 / 列表 / 反引号 / 加粗 / 全角冒号处理后再分类 —— 英文键一律当字段候选（未知键进 `ignored`）；中文键中带「说明 / 假设 / 备注 / 注意 / 理由 / 结论 / 解释 / 依据 / 计算 / 自查 / 无法 / 未能 / 未输出 / 省略 / 需要 / 提示」开头、长度 >10、值 >40 字或含句读 / 括号的当 `notes`；其余短中文键与无分隔行分别进 `ignored` / `notes`。`SalaryAiChange` 增 `key` 与 `needsConfirm`；`SalaryAiImportResult` 增 `unchanged`、`notes`、`hasFields`（changes / unchanged / ignored 任一非空；纯聊天仍走 `salaryAiParseFailed`）与 `applySelected(base, selectedKeys)`（逐个执行勾选项的 applier，未勾选项保持 base 原值）。`needsConfirm`：金额字段已有非零值而本次为 0、开关原本开着而本次关掉、比例 / 请假 / 休息分钟原本非零而本次为 0、`monthAdjust` 原本非空而本次清空整组。按月补发整组作为单个变更项（`key='monthadjust'`），applier 用解析后完整 map；与 base 相同则进 `unchanged`。
- **预览**（`features/salary/salary_ai_preview.dart` `SalaryAiPreview`）：① 将要修改的字段逐行 `GlassPressable`（`Key('salary-ai-row-<key>')`）切换勾选，默认全选；摘要 `salaryAiSelectedSummary(selected,total)`，`needsConfirm` 行显示红字 `salaryAiNeedsConfirm`；全部取消时 `salary-ai-apply` 禁用；② 「AI 也给出了、与当前设置相同」折叠只读（`salary-ai-unchanged-toggle`）；③ 「AI 的说明 / 假设」折叠只读（`salary-ai-notes-toggle`）；④ 「没认出的行 / 无效的值」只列表；无改动时显示 `salaryAiNoChanges`。`salary_ai_screen.dart` 持有 `_selected`（解析后默认全部 change key），应用经 `applySelected` 回传设置表单，仍由用户点「保存」落盘。
- **文案**：`salaryAiTip` 建议发提示词时一并说明排班方式 / 本月班数 / 夜班班数 / 每班时长；`salaryHintNight` 写明工资条夜班津贴通常是月总额（每班 = 总额 ÷ 夜班数）；`salaryHintOvertime` 补基数口径；帮助页 FAQ 第 3 条与 `guidePayDesc` 同步；`salaryAiChangeLine` 用「改为 / to」替代 `→`（工装字体缺字形会显示方框）。
- **隐私红线**：用户真实工资条数字不进仓库 / 测试 / 示例 / 注释；测试与视觉屏全用虚构数字。

## v0.15.9：工资资料模板 + 月度浮动项 + 发薪后对账 / 年度对账

背景：v0.15.8 的 AI 导入预览仍需用户口头把工资条、个税 App、排班口径写在提示词旁边，AI 常因缺信息漏字段或猜错；奖金每月浮动却只能改设置默认值（连带改掉别的月份）或写按月补发补扣；发薪后没有把工资条实际数与 App 估算对照并吸收差额的入口。方案定稿见 `docs/superpowers/specs/2026-12-22-salary-monthly-brief-reconcile-design.md`，分两批实现（`16f66f1` 领域层、`a4e7b0e` UI / 测试 / 视觉工装）。**没有新表、没有数据库迁移**（仍 schema 24）。

### 数据模型与 prefs

- `SalaryConfig.monthlyBonusOverrides: Map<int,int>`（键 `YYYYMM`，分）—— 某月实际奖金 / 绩效，**该月有覆盖用覆盖值（可为 0），否则用默认 `bonusCents`**；非负、非法键 / 值丢弃。`yearEndBonuses: Map<int,int>`（键 `YYYYMM`，分）—— 某月年终奖，仅该月生效；非负、非法丢弃；不设默认年终奖。两者沿用 `monthAdjustments` 的 JSON 对象编解码（键为月份字符串）与容错，`copyWith` / `toJson` / `fromJson` / 相等性都覆盖；便捷方法 `monthlyBonusOverrideFor` / `effectiveBonusCentsForMonth` / `yearEndBonusForMonth`。三者互不混用：奖金覆盖管本月奖金、`yearEndBonuses` 管年终奖、`monthAdjustments` 仍专管按月补发 / 补扣。
- 新 prefs（`AppSettings`，与 `salaryConfig` 同级）：`salaryMonthlyActuals`（`{"YYYYMM": 实际应发（分）}`，`kSalaryMonthlyActualsKey`）与 `salaryAnnualActuals`（`{"YYYY": 个税 App 全年收入（分）}`，`kSalaryAnnualActualsKey`），字段 `salaryMonthlyActualsJson` / `salaryAnnualActualsJson` + setter。**整份备份 `encodePrefs` 自动带走**，恢复后经既有 `appSettingsProvider` 读回，无需改备份格式。
- 编解码与容错在 `domain/salary_reconcile.dart`；资料模板在 `domain/salary_ai_brief.dart`。

### 计算口径

- **月度奖金覆盖**：新增共用配方 `addBonusLine`（`salary_modes.dart`，`addNightAndAllowances` 与 `salary_calc.dart` 的计件路径都调它，E19 唯一一处）；不再直接读 `config.bonusCents`，改按 `draft.fromDay..toDay` 命中的月份取「生效奖金」；覆盖生效时明细行 `detail` 为 `L10n.salaryLineBonusOverrideDetail`（「本月覆盖 / Monthly override」）。四种计薪方式都走这条。
- **年终奖**：`finishSalary`（`salary_tax.dart`）在所有计薪方式下都加一行年终奖（> 0 才加），计入应发与累计预扣；`taxEnabled && 年终奖 > 0` 时结果带警告 `salaryWarnYearEndBonusTax`（「年终奖个税暂按并入综合所得估算，未按单独计税」）—— **单独计税留二期**，月卡显示 `salary-year-end-tax-hint`。累计个税 `taxContextForMonth` 逐月调 `salaryFor`，覆盖与年终奖按各自月份自动生效，签名不变。
- **年视图**：`combineSalaryResults` 逐月结果合并，年终奖行合并到「年终奖」标签。

### 对账规则（纯函数在 `salary_reconcile.dart`）

- 月度实际收入保存「应发合计」或个税 App「本期收入」（均为税前，分）；App 估算应发使用 `SalaryResult.grossBeforeTaxCents`。**差额 = 实际 − 估算**：0 保存为「已对上」；≠ 0 时三种处理 —— ① **记入本月奖金 / 绩效**：新覆盖值 = 当前生效奖金 + 差额（< 0 时禁用，提示改用补发补扣）；② **记入补发 / 补扣**：`monthAdjustments[YYYYMM] += 差额`（结果 0 删键）；③ **只记实际收入，不改计算**。
- 年度对账：全年应发取年视图汇总应发；已录月份合计只统计有实际收入的月份并显示未录月份数；可另填个税 App 全年收入（`salaryAnnualActuals`）与全年应发对比；12 个月都录且差额都为 0 时提示「全年已对上」。

### 页面 / 组件 / 视觉工装

- 新 `salary_ai_brief_screen.dart`（`SalaryAiBriefScreen`）：分「1. 工资条 / 2. 个税 App / 3. 排班与口径」三组；空项省略、空分组不出标题；**数据只在页面内存与剪贴板，不写 prefs、不落盘，返回即清空**（界面明示 `salaryBriefPrivacy`）；月份默认上一个自然月。注意用 `1. / 2. / 3.` 而非圈码（工装字体缺 ①②③）；「每班扣休息」留空不写入（填 0 会写入「每班扣休息：0 分钟」）。
- `salary_ai_brief.dart`：`SalaryAiBrief` + `buildSalaryAiBriefText`（中英走 `L10n`，格式 `【工资条 · YYYY年M月】/【个税 App · YYYY年M月】/【排班与口径】`）+ `buildSalaryAiBundleText` = 提示词 + `salaryAiBundleDivider` + 资料文本（无资料只返回提示词）。
- AI 页（`salary_ai_screen.dart`）：顶部步骤改为「1）填写我的工资资料（可选）→ 2）复制提示词和我的资料 → 3）粘回解析预览」；入口 `salary-ai-brief-open`（有资料后变「再编辑我的工资资料」）、`salary-ai-brief-clear`、主按钮 `salary-ai-copy-bundle`「复制提示词和我的资料」、保留 `salary-ai-copy`「只复制提示词」。
- 工资页（`salary_screen.dart`）：月视图插 `SalaryMonthlyChangesCard`（`salary_reconcile_cards.dart`：`salary-month-bonus-row` 本月奖金 / 绩效、`salary-year-end-row` 年终奖、`salary-reconcile-row` 发薪后对账；v0.15.10 起不再有 `salary-year-end-tax-hint`），对应弹层 `showSalaryBonusOverrideSheet` / `showSalaryYearEndBonusSheet`（`salary_bonus_sheets.dart`）与 `showSalaryReconcileSheet`（`salary_reconcile_sheet.dart`）；年视图插 `SalaryYearReconcileCard`（全年应发、已录 / 未录月份、已录差额、`salary-year-income-row` 个税 App 全年收入与差额、全年对上提示），弹层 `showSalaryAnnualIncomeSheet`。均用 `showGlassSheet` + `GlassSheetPanel`。`salary_widgets.dart` 新增 `formatSignedYuan`（`+¥200` / `-¥200` / `¥0`）。
- 设置页：奖金标签改 `salaryDefaultBonusLabel`「默认月度奖金（每月固定才填）」+ `salaryDefaultBonusHint`；保存 / 恢复默认 / AI 应用保留两张新 map（恢复默认清空，与按月补发一致）。`glass_field.dart` 标签 `maxLines: 1 → 2`，长标签在 320 宽 / 特大字号 / 英文下折行不截字（原有短标签一行放得下时不变）。
- 帮助：`help_content.dart` 的 AI 助手 FAQ 改写为「先填我的工资资料 → 再复制提示词和资料」，新增「奖金每月不固定 / 年终奖怎么填」与「发薪后对账」两条 FAQ（工资计算小节 4 → 6 条）；`L10n.guidePayDesc` 同步。提示词本体新增 `monthlyBonus` / `yearEndBonus` 两键及示例（见 `salary_ai_assistant.dart` / `l10n.dart`），旧回复完全兼容。
- 视觉工装（`tool/visual/visual_screens.dart`）：新增 `119_salary_ai_brief`、`120_salary_reconcile`（月卡：有覆盖 + 有差额）、`121_salary_year_reconcile`（年卡）；`screenExtraPrefs` 注入样本 prefs（月份键按 `appNow()` 动态生成；样本全为虚构数字），`visualScrollDown` 加 `119: 2000`；全部走 `text_fit_guard`。
- **二期未做**：年终奖单独计税 / 并入综合所得双算法；个税 App 自动导入（「从排班自动计算班数带入资料」已于 v0.15.11 完成）。
- **隐私红线**：资料页数据只在内存 + 剪贴板，不落盘、不写 prefs；真实工资条数字不进仓库 / 测试 / 示例 / 注释，测试与视觉样本一律虚构。

## v0.15.10：月视图年终奖个税提示去重

真机点验 v0.15.9 时发现：`SalaryMonthlyChangesCard` 在年终奖行下按 `config.taxEnabled` 无条件挂了一行 `salary-year-end-tax-hint`，而 `finishSalary` 已经对「`taxEnabled && yearEnd > 0`」把同一句 `L10n.salaryWarnYearEndBonusTax` 放进 `warnings`（由卡片上方的 `SalaryWarningsCard` 渲染）—— 于是年终奖为 0 时提示仍一直显示，非 0 时上下两处重复。**修复**：删掉月卡行下这块提示，只保留上方警告卡一处；领域层警告条件与文案不变（`salary_calc_test` 仍钉 `warnings`）。`salary_screen_test` 对应断言改为「全页该句只出现 1 次、旧 key 不存在」，并新增「开了个税但本月年终奖为 0 时全页不出现该提示」1 条用例（1888 → 1889）。

## v0.15.11：资料页第三组「排班与口径」自动带入

- 新纯 Dart 件 `domain/salary_ai_brief_auto.dart`：`SalaryBriefAuto` + `deriveSalaryBriefAuto({config, month, chain, extras, dayOverrides})`。排班链按 `ScheduleChain.scheduleOn` 识别当月主方案（相邻同方案合并成段，中途换方案写成「A方案（9月1日–9月15日）、B方案（9月16日–9月30日）」）；周期表写方案名 / 班次顺序（用 `' / '` 分隔，**不用 `→`**——工装字体缺该字形）/ 周期天数 / 各非休息班次起止钟点（`shiftDurationMinutes` + `formatClock`）；按月表写各段起始日与班次；空白表写「跟随法定节假日」；生效中的附加排班在后面加「；附加排班：名称」。
- 班数走 `salaryDayFactsFor`（`workDays` 口径 = `totalWorkedMinutes > 0`，`nightShifts` = `nightShift`），与工资页一致，请假 / 补记 / 逐日覆盖 / 方案链都算在内；**没有排班或只有空白表时班数与时长留空**（不知道不是 0）；多个工作班次时长不同时「每班时长」留空。口径来自 `SalaryConfig`：每班扣休息（>0 才带）、加班费归属、工时制度、综合工时时的月标准口径与固定小时数（分钟 /60 保留两位）、加班基数与自定义金额、社保 / 公积金基数仅在 `socialEnabled && socialBaseMode == manual && socialBaseManualCents > 0` 时带入。
- 页面（`SalaryAiBriefScreen` 改 `ConsumerStatefulWidget`，可带设置页草稿 `config`；`_openBrief` 传 `initialConfig`）：首次打开（无 `initialBrief`）`initState` 调 `_loadAuto(all: true)` 填全部自动项；「再编辑」保留上次值、不自动覆盖；`_pickMonth` 换月后 `_loadAuto(all: false)` 只重算排班方式 / 每班时长 / 上班与夜班班数，**保留**用户手改的配置口径项；第三组顶部加提示行（`salaryBriefAutoHint`）与「重新带入」胶囊（`GlassPill`，key `salary-brief-auto-reload`，`_loadAuto(all: true)` 覆盖全部自动项，但不动工资条 / 个税 App / 奖金发放方式 / 备注）。`_loadSeq` 防并发乱序；排班方式 `maxLength` 120。
- 隐私红线不变：自动带入的排班信息同样只在页面 State 内存里，不写 prefs、不落盘、不联网；切换语言沿用 `L10n` 双语模板。
- 测试：新 `salary_ai_brief_auto_test.dart` 9 条（周期 / 按月 / 空白表 / 无排班 / 多时长 / 中途换方案 / 附加排班 / 请假 / 英文）；`salary_ai_brief_screen_test.dart` 重写 7 条（默认上月自动带入、换月重算保留手改、重新带入、再编辑不覆盖等）；`salary_ai_screen_test.dart` 3 条适配异步自动带入；单测 1889 → **1901**。视觉工装新增 `122_salary_ai_brief_auto`（`makeUniformTwelveHourCurrent` 造 12 小时两班倒，样本全虚构；`text_fit_guard` / `render_screens` 全过）。

## v0.15.14：发薪日 + 桌面「工资 / 工时」卡

> 注：4×2「工资 / 工时」卡已于 2026-12-23 批次 2 并入 4×4 今日卡并下线，死文件 / 死代码已随批次 5 清理删除；本节记录的 `payday` / `workCard` 快照字段、`workMinutes` / `paydayInDays` 与工作块口径仍由今日卡使用。

- **`SalaryConfig.payday`**（1–31；0 = 未设置）：纯 JSON 字段（`salaryConfig` prefs 里的 `payday`），**没有新表、没有迁移**；旧 JSON 没这个键自动读 0，`fromJson` 越界夹到 0..31。规则只在 `domain/salary_widget` 同处的 `paydayDaysLeft`（`widget_snapshot.dart`）：今天就是发薪日返回 0，当月没有该日按当月最后一天（31 → 2 月 28/29、30 天月 30 日），否则数到未来最近一个发薪日；按日烘焙进快照 `days[].paydayInDays`，原生只读数字。
- **设置页「桌面小组件」分组**（`salary_settings_form.dart`）：每月发薪日输入框（留空 = 0，越界 1–31 之外拦下不保存）+「在桌面小组件显示预计工资」开关（prefs `showSalaryOnWidget`，`AppSettings.showSalaryOnWidget`，**默认关**，拨动即写 prefs 并触发桌面重推；不随 `SalaryConfig` 保存/恢复默认清掉）。
- **隐私与支持者闸门**：预计工资（`salaryForCalendarMonth().grossBeforeTaxCents`）只在 `salaryFeatureActive`（支持者解锁 && 工资开关）且 `SalaryConfig.isConfigured` 且 `showSalaryOnWidget` 时才由 `WidgetService.push` 计算并进入快照 `workCard.salaryText`；未开启时 `buildWidgetSnapshot` 也会把传入的估算丢掉 —— 快照 JSON 里不出现任何金额字段。`salaryMonth` 记录生成月份，跨月后原生不再把旧估算当本月显示。
- **口径**：本月累计工时 = `days[].workMinutes` 之和（`shiftStatsFor` 单日口径：正常工时扣请假 + 加班，整天请假不计，跨零点夜班整段归上班开始那天），原生按「当前月、截至今天」求和。
- 测试：`salary_config_test` +3、`widget_snapshot_test` +6、`widget_push_dedup_test` +1、`salary_settings_test` +2、`home_shell_nav_test` +1、新 `widget_work_card_guard_test` +5。

## 工资通用模板（2026-12-24，批次 1 领域层；UI 批次 2 另做）

设计依据见 `docs/superpowers/specs/2026-12-24-salary-template-generalization-design.md`，实施计划见 `docs/superpowers/plans/2026-12-24-salary-template-generalization.md`。**没有新表、没有迁移**（schema 24 不变），新字段全部是 `salaryConfig` JSON 键，旧配置（缺新键）逐字段等于 `const SalaryConfig()`。

### 配置契约（`domain/salary_config.dart` + part `salary_config_codec.dart`）

- 新字段与默认：`templateId`（`''` = 未选模板；合法值 `standard`/`timed`/`comprehensive`/`performance`，未知回落 `''`）、`employmentType`（`SalaryEmploymentType.none`）、`shownItems`（`[]`，空 = 旧配置全部显示）、`customAddItems` / `customDeductItems`（`[]`）、`housingBaseManualCents` / `housingBaseMinCents` / `housingBaseMaxCents`（0）、`yearEndTaxMode`（`YearEndBonusTaxMode.combined`）、`taxMode`（`SalaryIncomeTaxMode.wage`）。
- 列表/对象字段存**规范 JSON 字符串**（`shownItems` 去重、丢未知 id、按 `kSalaryItemIds` 排序；自定义项数组键 `id/label/amountCents`，空名/零金额丢弃、label trim ≤40 字符、金额夹到 `[0, 9999999999]`、最多 30 条、id 为空补 `item{原序号}` 并去重），这样 `toJson` 全是原始值，`==` / `hashCode` 的逐值比较直接成立；`fromJson` 也接受原生 List，坏值降级为空表。非有限数（JSON `1e999` → Infinity / NaN）在 `intOf`、自定义项与三张按月表的编解码里一律按坏值丢弃，不让 `round()` 抛异常把整份配置拖回默认。
- E14 拆分：`salary_config.dart` 原本 800 行 → 顶层编解码 helper（按月表 / 区间 / `parseSalaryConfig`）迁到 `part 'salary_config_codec.dart'`；Dart 的类成员不能跨 part，所以 `toJson/fromJson/==/hashCode/toString` 留在类体（主文件约 757 行）。
- `domain/salary_items.dart`：`SalaryCustomItem`、`kSalaryItemIds`（12 项）、`shownItemsToJson/FromJson`、`salaryCustomItemsToJson/FromJson`、`normalizeSalaryCustomItems`（计算与编码共用同一清洁规则）。

### 模板预设（`domain/salary_templates.dart`）

- `applySalaryTemplate(base, templateId, {employment})` 只改结构性默认（`mode` / `employmentType` / `comprehensive` / `monthlyStandardMode` / `overtimeBaseMode` / `holidayTotalMode` / `socialEnabled` / `socialBaseMode` / `taxEnabled` / `taxMode` / `yearEndTaxMode` / `shownItems`），**不改任何金额字段**，保留 `name`、`payday`、三张按月表与自定义项；未知 id 原样返回；`timed` 未传/非法用工性质按 `partTime`（`dispatch` 开社保、`gig` 切劳务报酬）。
- `defaultShownItemsFor`：standard / comprehensive / performance 为固定 8 项；timed 非全日制与零工 5 项、派遣再加 `social`；未知 id 空表。返回可增长副本（`List<String>.of` / `<String>[]`），供批次 2 UI 就地在勾选列表上 add / remove。倒班不默认综合工时，只有 `comprehensive` 模板开（向导须让用户确认单位获批）。

### 计算口径（`domain/salary_tax.dart` / `salary_calc.dart`）

- **自定义加减项（`finishSalary`，四种计薪方式都经过）**：加项在补发/补扣行之前逐条追加非扣款行并计入应发、计税与社保基数；减项在「其他扣项」之后逐条追加扣款行，**税后**从到手扣；`SalaryResult.otherAddCents = otherAddCents + 加项合计`、`otherDeductCents = otherDeductCents + 减项合计`，年视图 `combineSalaryResults` 按同名行自然合并；无自定义项时输出逐字段不变。
- **社保与公积金分基数**：`SocialDeduction.housingBaseCents` + `housingBaseCentsOf(config, gross)`；`housingBaseManualCents > 0` 用它再夹公积金上下限，否则跟随 `socialBaseCentsOf`（已夹社保上下限）再夹公积金上下限；`socialBaseCentsOf` 在 `manual` 且 `socialBaseManualCents <= 0` 时回落用应发（留空 = 按应发，不再按 0 算）；社保/公积金明细行 detail 各用各自基数。
- **年终奖单独计税**：`yearEndBonusTaxCents(bonus)` 按月均（`bonus/12`，按分比较边界）定档：≤3000 元 3%/0、≤12000 元 10%/210、≤25000 元 20%/1410、≤35000 元 25%/2660、≤55000 元 30%/4410、≤80000 元 35%/7160、>80000 元 45%/15160；税率乘奖金的半进位减速度算扣除，<0 按 0。`separate` 且年终奖 > 0 时综合所得个税按 `comprehensiveIncome = gross − 年终奖` 算，普通个税行之后紧随 `salaryLineYearEndTax` 扣款行，`taxCents = 综合税 + 年终奖税`。
- **跨月累计**：`SalaryResult.comprehensiveIncomeCents = gross −（单独计税时的年终奖）`、`yearEndTaxCents`；`taxContextForMonth` 的 `prior.add(comprehensiveIncomeCents)`，`withheld` 累计时剔除 `yearEndTaxCents`（单独计税的年终奖不进综合所得累计预扣，否则后续月份工资个税会被它抵掉 —— 计划原文未写明这一条，这是批次 1 的实现修正）。`combined`（默认）两者相等且年终奖税为 0 → 旧结果逐字段不变。
- **社保口径与收入口径分离（审查修复）**：单独计税时当月收入按 `comprehensiveIncome`（应发 − 年终奖）算，但社保 / 公积金实际是按含年终奖的应发扣的，不能拿综合所得收入反推。`cumulativeTaxableCentsFor` / `monthlyTaxCents` 新增可选 `currentSocialCents` / `priorSocial`（缺省回退旧算法，既有调用口径不变）；`finishSalary` 传入当月的 `social + housing`；`taxContextForMonth` 同时产出 `priorSocial`（各月 `socialCents + housingFundCents` 实扣合计），经 `salaryFor` / `salaryForCalendarMonth` / `finishSalary` 透传。`separate` 只在 `taxEnabled` 时生效（没开个税时 `comprehensiveIncomeCents == grossBeforeTaxCents`）。
- **劳务报酬预扣**：`laborRemunerationTaxableCents` / `laborRemunerationTaxCents`（≤800 元 0；800–4000 元减 800 后 20%；>4000 元应纳税所得额 = 收入 × 80%，≤20000 元 20%、≤50000 元 30% − 2000、>50000 元 40% − 7000）；`monthlyTaxCents` 在 `taxMode == labor` 时忽略此前月份与已预扣，`taxContextForMonth` 对 labor 直接返回空上下文（不跨月累计）。个税行 detail 用 `L10n.salaryTaxDetailLabor`（工资薪金口径文案不变）。
- **警告**：`salaryWarnYearEndBonusTax` 只在 `taxEnabled && 年终奖 > 0 && yearEndTaxMode == combined` 时挂，文案改为提示可在设置里改选单独计税（`separate` 不挂）。
- 测试：`salary_config_test` +10、`salary_templates_test` 新文件 +10、`salary_custom_items_test` 新文件 +8、`salary_tax_test` 新文件 +15；单测 1976 → **2019**（`ci.yml` 同步）；既有 salary 用例全部原样通过。

### UI 层（2026-12-24，批次 2）

- **旧配置不动**：`templateId == ''` 的设置页仍是原布局与原全部字段，只在顶部加一张「用模板快速设置（约 30 秒）」入口卡（`salary-template-entry` / `salary-settings-template-start`）；老配置与 `salary_settings_test` 全部原样通过。
- **模板布局**（`salary_settings_form.dart` + part `salary_settings_template.dart` / `salary_settings_template_items.dart`；拆两个 part 守 E14 ≤800 行）：`templateId != ''` 时顶部模板卡（`salary-template-card` / `salary-template-change` → 向导）→ 核心字段（计薪方式可切、姓名、基本工资 / 时薪 / 日薪、加班基数三选一键切 `salary-ot-base-*`、AI 助手、示例对照）→ 勾项卡 `salary-items-card`（`salary-item-<id>`，12 项，`shownItems` 只控显示不删值；至少留一项，被隐藏字段的控制器仍在 `_cents` 里照常写回）→ 常见项快加 `salary-quick-*`（8 个常用名）→ 按勾项渲染的分区（`fixed/bonus/allowance`、`night`、`overtime` 倍率、`hours` 综合工时开关 +「须单位获批」提示、`leave`（四档比例在高级折叠里，仍受 `leave` 勾项控制）、`social`（含公积金基数）、`tax`（个税口径 / 年终奖计税）、`customAdd` / `customDeduct`、`monthAdjust`）→ 高级折叠 `salary-advanced-toggle`（请假比例、日标准工时 / 月计薪天数 / 每班扣休息、综合工时月标准、加班次月发放 / 节假日口径、社保基数上下限、公积金上下限、企业年金、专项附加 / 其他税前扣除 / 此前已预扣、发薪日 / 桌面开关、旧字段 otherAdd/otherDeduct）。
- **自定义加减项编辑**：`salary-custom-{add,deduct}-{add,edit,del,row}-*`，弹窗 `salary-custom-name/amount/confirm`；需求原文「快加追加名称、金额空=0 后进列表编辑」与批次 1 契约（零金额自定义项在清洗时丢弃）冲突 —— 落成**快加点开弹窗预填名称、填正金额后入库**（不改契约；同轮回报已说明）。
- **新字段进表单**：`housingManual` / `housingMin` / `housingMax` 三个金额控制器进 `_cents`、`_formConfigDraft()` 与 `_save()`；保存走 `_cfg.copyWith(...)` 保留模板 / 勾项 / 自定义列表 / 个税口径等未在输入框里编辑的字段；恢复默认回到 `const SalaryConfig()`（清空模板与自定义项，回旧布局）；AI 应用基线是 `_formConfigDraft()`，所以 AI 回填后新字段与自定义列表保留。
- **向导**（`salary_template_wizard.dart`）：`SalaryTemplateWizardScreen` 三步（选模板 4 卡；工厂计时选三用工性质；综合工时须勾 `salary-wizard-approved` 才可下一步 → 填核心最少 1 项 → 预览 `salaryForCalendarMonth` 本月应发 / 到手，空白表如实提示 `salaryWizardNoSchedule` → 保存写 prefs 并 `pop(true)`）；取消 / 返回不改配置；无排班判据用 `currentDomain.isBlank`（空库会被 `seedIfEmpty` 填成默认轮转，`chain != null` 判不出空白表）。空态入口：`SalaryNoConfigCard` 新增 `salary-template-start`（主按钮，打开向导），`SalaryEntryCard` 未配置时多一行模板提示；旧「打开工资设置」按钮保留。
- **文案**：`l10n.dart` 重写 `salaryHintIncome / Social / Tax / Other` 为通用口径（固定补贴（岗位/技能/工龄等）、月度补贴（交通/餐补/通讯等）、月度奖金 / 绩效、其他加项（每月固定）、其他扣款（食宿/水电等）），新增模板 / 用工性质 / 向导 / 12 勾项 / 高级 / 自定义项 / 快加 8 项 / 公积金基数与上下限 / 个税口径（工资薪金累计预扣 / 劳务报酬预扣）/ 年终奖计税（并入综合所得 / 单独计税）中英文；`help_content.dart` 更新 4 条工资 FAQ 并新增「工资设置太复杂了，能不能按工资条来？」。
- **审查修复（批次 2 follow-up）**：① 向导「填核心」与 `SalaryConfig.isConfigured` 对齐 —— 月薪 / 综合 / 绩效必须有 `basic > 0`（绩效单独有值不算已配置），计时必须有 `hourly > 0`；② 重选同一模板保存保留原 `shownItems`（换别的模板才用模板默认）；③ 非标准模板不覆盖旧的手动缴费基数金额 / 口径（仅标准模板或控制器非空时写 `socialBaseManualCents / socialBaseMode`）；④ 模板布局下 `_save` 跳过隐藏字段校验并回退旧值（`_fieldVisibleInTemplate` 覆盖勾项 / 高级折叠 / 当前计薪方式），旧配置仍全量校验；⑤ 自定义项名称按字素簇截断（`characters.take(40)`，领域层 `salary_items.dart` 与 UI 弹窗同口径），UI 到达 30 条上限时添加按钮与快加都拦下并提示 `salaryCustomMaxItems`；⑥ 删掉未使用的 l10n 键（`salaryWizardNeedApproved`、`salaryQuickAddLabels`），`salaryTaxModeLaborHint` 改为贴合批次 1 实际口径（≤800 不扣、800–4000 减 800 后 20%、>4000 按 80% 后 20/30/40%、年度并入综合所得、以实际预扣为准），计时模板第 2 步提示改「最少填 1 项（时薪）」。
- **复核 nit 修复**：高级设置里的社保基数上下限 / 年金按 `_cfg.socialEnabled`、专项附加 / 其他税前扣除 / 此前已预扣按 `_cfg.taxEnabled` 渲染（与旧设置页及 `_fieldVisibleInTemplate` 对齐，不再出现「可见却不校验」）；补 timed / comprehensive / 标准月薪基数输入非空三条向导用例与「开关关掉不渲染、可见字段非法输入拦下」用例。
- **测试**：新 `salary_template_ui_test.dart` 27 条（4 模板 + 工厂计时三用工性质配置 JSON、综合工时未获批拦下、最少 1 项、绩效不能只填绩效、取消 / 返回不改配置、预览与无排班提示、旧配置布局与入口卡、勾项显隐保值、至少留一项、重选同模板保值 / 换模板用默认、非标准模板及 timed / comprehensive 保留手动基数、标准月薪基数输入非空按新值、隐藏字段不拦保存、高级设置按开关渲染与可见字段校验、快加 + 自定义增删与编辑保存、空名 / 0 金额拦下、30 条上限、新字段保存、AI 应用保留新字段、恢复默认复位、更换模板取消、入口卡空态文案）；`salary_custom_items_test` +1（名称代理对 / 字素簇截断）；单测 2019 → 2036（批次 2）→ **2047**（审查修复 +8 + 复核 nit +3）；`ci.yml` 同步；既有 salary 用例全部原样通过。
- **视觉工装**：新增 `123_salary_template_wizard`（向导选模板步，预选标准月薪）与 `124_salary_settings_template`（模板设置页；`screenExtraPrefs` 注入带 templateId / shownItems / 自定义项的虚构样本）；`visualScrollDown` 420 / 760。

## 2026-12-24 真机补验修复：工资页勾项显隐 + 年终奖弹层提示

真机报告 `work/notes/device-test-v0.15.17-report.md` §3 两条缺陷（v0.15.17 之后修复，未升版本）：

- **工资页按 `shownItems` 过滤明细行**：`SalaryLine` 新增可选 `itemId`（`domain/salary_model.dart`），各行创建处标注归属的 12 个勾项 id 之一；`visibleSalaryLines(lines, shownItems)` 只过滤显示 —— `shownItems` 空（旧配置）全显示，`itemId == null` 的行不受控，金额 / 应发 / 到手仍按完整 `result`（隐藏不清值、不改数）。`SalaryLinesCard` 传 `config.shownItems`；`SalaryHoursCard` 整卡随 `hours` 勾项（`salaryItemShown`）。
  - 归属：`fixed`→固定补贴；`bonus`→奖金行；`allowance`→其他月度补贴；`night`→夜班津贴；`overtime`→加班各明细行（综合 / 工作日 / 休息日 / 法定，时薪日薪制同）；`leave`→请假扣款；`social`→社保 / 公积金 / 企业年金；`tax`→个人所得税 / 年终奖个税；`customAdd`→自定义加项行；`customDeduct`→自定义减项行；`monthAdjust`→补发 / 补扣；`hours`→工时概览卡（卡内无明细行）。**不受勾项控制（`itemId` null）**：基本工资 / 时薪日薪主行 / 计件工序 / 年终奖收入行 / 其他加项 / 其他扣项 / 工时卡内各行（与设置页一致：这些不在 12 个勾项里）。`combineSalaryResults` 合并时两侧 `itemId` 一致才保留，不一致或一侧为 null 则置 null（同名自定义项与系统行合并后不被捆到某一勾项，年视图同样过滤）。导出、桌面小组件、计算口径未动。
  - 测试：`salary_template_ui_test` +3（隐藏 / 旧配置全显 / 重勾恢复且应发到手不变 / hours 卡显隐 / 过滤后零行显示空态文案且保留合计）、`salary_calc_test` +2（12 id 映射 + 过滤 + 年视图合并；同名自定义项合并 itemId 置 null）。
- **年终奖弹层提示按配置选**：`l10n.dart` 新增 `salaryYearEndSheetHintSeparate`（单独计税：奖金 ÷ 12 定档）与 `salaryYearEndSheetHintNoTax`（未开个税只计入应发），`combined` 保留原 `salaryYearEndSheetHint`；`salary_bonus_sheets.dart` 的 `_hint` 按 `taxEnabled` / `yearEndTaxMode` 选。中英成对。测试：`salary_reconcile_sheet_test` +2（中英各覆盖并入 / 单独 / 未开个税）。

## 2026-12-24 减少真机依赖 · 批次 2：工资自动化测试补缺

- **缺口与新增用例（+14，单测 2054 → 2068）**：
  - 向导第 2 步社保 / 个税开关与第 3 步到手预览（`salary_template_actions_test` +2）：默认开 → `salary-wizard-preview-net` 有数且不等于应发；关掉 → 无扣款不渲染到手行、保存 `socialEnabled=false` / `taxEnabled=false`。
  - 常见项快加 8 项逐个点开 → 弹窗名称预填对应文案 → 填金额 → `salary-custom-add-row-cN` 出现 → 保存 `customAddItems` 长度 8 且名称 / id / 金额顺序一致（同文件 +1）。
  - 模板布局切计薪方式与加班基数三选（同文件 +3）：月薪 ↔ 时薪字段互斥、回切恢复、时薪保存落盘；`salary-ot-base-plus` → `overtimeBaseMode=basicPlusFixed`；`salary-ot-base-custom` → 出现 `salary-field-otCustom` 并落 `custom` + 金额。
  - 导出端到端 mock（`salary_export_flow_test` +3）：不经真系统保存面板，mock `plugins.flutter.io/path_provider` 与 `com.daoban.shiftassistantpro/settings` 的 `saveBackupFile`；断言入参 method / mime=`text/csv` / name / `sourcePath` 此刻存在且原始字节以 BOM 开头（Dart `utf8.decode` 会吞 BOM，须看字节）、CSV 含表头 / 姓名 / 基本工资 / 应发合计；返回 uri → 「已生成 CSV · 行数」、返回 null → 取消、抛 `PlatformException` → 失败；三态临时文件都被 `BackupIo.saveTempFile` 的 finally 删掉。**通道 handler 内不要放 `expect`**（`_openExport` 的 catch 会把 TestFailure 吞成导出失败提示），断言放在 handler 外。
  - 软键盘 viewInsets（`salary_view_insets_test` +4）：`tester.view.viewInsets = FakeViewPadding(bottom: 300)`（DPR=1 → 300dp），覆盖补记工时 / 计件记一笔 / 本月奖金 / 发薪后对账四个底栏，0 与 300 两次 pump 断言输入框与确认按钮全局 rect 底边在键盘线（700）上下两侧。静态注入，覆盖不了真实 IME 动画 / 候选词 / 厂商差异。
  - 组件级黄金链路（`salary_e2e_flow_test` +1）：内存 Drift + Mock SharedPreferences + 通道 mock：空态 → 向导保存 → 工资页应发 / 到手与预览一致且有基本工资明细 → 导出 mock 校验 CSV → 拆掉 ProviderScope 重 pump 后配置与数字不变。重 pump 代表界面冷启动，不是进程被杀后的平台层重启。
- **helper 复用**：`app/test/support/salary_test_support.dart` 抽出 `emptyDb/blankDb/seededDb`、`pumpSalary/pumpSettings`、`tapSalary/enterSalary/disposeSalary`、`templateConfig/salaryPageConfig/inSalaryLines` 及导出 mock（`mockTempDirectory/mockSaveBackupFile/clearExportMocks/settleExport`）；`app/test/support/plugin_channels.dart` 的 `stubPluginChannels` 扩 `overrides` 并加 `stubPluginChannel`（页面 helper 会在 pump 时重置通道，导出 mock 须在其后注册）。原 `salary_template_ui_test` 改为复用同一份 helper，无产品代码改动、无新表无迁移、视觉工装未动。

## 2026-12-25：工资 AI 填写助手同步 v0.15.17 模板新键（未升版本）

- **新增 AI 键（10 个）**：`templateId`、`employmentType`、`shownItems`、`customAddItems`、`customDeductItems`、`housingBase` / `housingMin` / `housingMax`（↔ `housingBaseManualCents` / `housingBaseMinCents` / `housingBaseMaxCents`，与 `socialBase` / `socialMin` / `socialMax` 同风格，金额单位元）、`yearEndTaxMode`、`taxMode`。配置 JSON 键 → AI 键一对一映射在 `app/test/salary_ai_keys_guard_test.dart`；显式不交给 AI 的配置键：`version`、`name`（隐私）、`payday`（桌面倒计时）。**再加 SalaryConfig 字段必须同步 `_configToAiKey`、提示词键清单与解析样例，否则守门用例直接红。**
- **口径（用户 2026-12-25 确认）**：`templateId` 只设模板标记，不套用模板默认值覆盖用户已填金额 / 其他字段（不调 `applySalaryTemplate`）；列表键整组替换 base（多行合并去重 / 追加），`shownItems` 接受 JSON 数组或逗号 / 顿号分隔的 id，未知 id 整行进 `ignored`；`customAddItems` / `customDeductItems` 接受 JSON 数组 `[{label, amount}]`（元）或 `{label, amountCents}`（分），名称缺失 / 非正金额 / 非法结构整行进 `ignored`；清空已有自定义项标 `needsConfirm`；`shownItems` 空 = 全部显示（旧配置）不标确认。
- **解析 / 提示词 / 资料**：`salary_ai_assistant.dart` + part `salary_ai_parsing.dart` 增新键解析与展示文本；`l10n.dart` 中英提示词成对补充新键规则、公积金分基数、年终奖单独计税、劳务报酬预扣与 `customAddItems` 虚构示例行（仍不含任何真实数字）；`salary_ai_brief.dart` / `salary_ai_brief_auto.dart` / `salary_ai_brief_screen.dart` 第三组自动带入模板 / 用工性质 / 个税口径 / 年终奖计税（未选模板 / 未指定用工性质不写），**公积金基数优先读 `housingBaseManualCents`**，未填再跟随社保手填基数。
- **测试**：`salary_ai_assistant_test` 键清单扩到 55 键 + 新键解析 / 列表键 / 提示词 7 条；新 `salary_ai_keys_guard_test` 1 条（配置字段 ↔ AI 键 ↔ 提示词清单 ↔ 解析样例四向守门）；`salary_ai_brief_test` +1、`salary_ai_brief_auto_test` +1；`salary_ai_brief_screen_test` 再编辑用例补新字段回填断言；单测 2068 → **2078**（`ci.yml` beta 同步，main 未动）。审查 nit：`_parseTemplateId` 先判「综合工时」再判「计时」，避免「综合工时（按计时算）」误判成计时模板（+1 用例 → **2079**）。

## 2026-12-25：年假按天计（工资 / 统计联动，未升版本）

- 年假记录每个选中日期存 `leaveMinutes = 1440`、`days = 1`（`shift_day_extras.days`，schema v25）；其他假别不变。`salaryDayFactsFor` 两条分支都把请假分钟夹到当天班次时长（有出勤轨时逐轨 `min(leaveMinutes, shiftDurationMinutes(lane.shift))`），所以 10/3 上夜休年假按 720 分钟整天请假处理（不算出勤、不计夜班）、10/4 下夜班（休班）本身的年假不重复扣工资；扣款 `salaryPayCentsForMinutes` 仍按分钟 × 比例 ÷（月计薪天数 × 日标准工时）算，12h 班 + 8h 日标准时扣 1.5 天标准工资、日标准 12h 时扣 1 天，不会按 1440 分钟扣成 3 天。`salaryLeavePercentFor('annual')` 仍读 `leaveAnnualPercent`（默认 0 = 不扣款）。明细行请假 detail 由 `salaryLeaveDetail(leaveMinutes, annualDays: …)` 生成（年假显示「年假 N 天」，与其他假别同为工作日扣款时才计入），统计导出 CSV 请假列对年假显示「N 天」；统计页 `leaveMinutesByKind['annual']` 仍是分钟合计（2880 = 2 天），界面用 `annualLeaveDaysFromMinutes` 向上取整显示「N 天」。口径与坑详见 `docs/decisions/schedule.md` 末条。


## 2026-12-30：加班倍率下限 1 → 0；日薪独立加班基数（未升版本）

- **加班倍率可为 0**：三处下限统一 `1 → 0`，上限 1000 不变 —— `salary_config.dart` `fromJson` 三个 `intOf(..., min: 0, max: 1000)`、`salary_settings_form.dart` `_parseNumInt('rateWd'/'rateRest'/'rateHoliday', min: 0)`（`_formConfigDraft` / `_save`）、`salary_settings_sections.dart` `_openReverseSheet` 的草稿、`salary_ai_assistant.dart` 的 `rateworkday/raterest/rateholiday`（原 `v < 1` 进 ignored）。填 0 保存后读回仍是 0。计算层无需改：`salaryPayCentsForMinutes` 已 `percent <= 0` 返回 0；时薪 `pay()` 乘 0 得 0；日薪 `salaryRoundDiv(otBase × … × 0, …)` 得 0 且明细行金额 0；法定节假日 `extraPct > 100` 本就返回 0。`salary_ai_keys_guard_test` 不涉及（键没变）。
- **日薪加班基数**：新枚举 `DailyOvertimeBaseMode { dailyRate, custom }` + `SalaryConfig.dailyOvertimeBaseMode`（默认 `dailyRate`）/ `dailyOvertimeBaseCustomCents`（分/天，默认 0），JSON 键同名，旧配置缺键即默认 → 老用户行为逐分不变。便捷方法 `dailyOvertimeBaseCents()`：`custom` 且金额 > 0 用自定义，否则回落 `dailyRateCents`。`fillDailySalary`（`salary_modes.dart`）里 `otBase = config.dailyOvertimeBaseCents()` —— 工作日超时、法定补差（`holidayPct − 100`）、明细小时工资 `salaryRoundDiv(otBase × 60, std)` 与两条明细行金额 / `detail` 都用 `otBase`；`draft.baseCents = rate * days` 与 `salaryDailyDetail` 仍用 `dailyRateCents`。时薪 / 月薪路径不读它。
- **UI**：共用小件 `_dailyOtBaseWidgets()` 放在 `salary_settings_template_items.dart`（`salary_settings_sections.dart` 已 767 行，接近 E14）。两个 chip：`Key('salary-daily-ot-base-daily')` / `Key('salary-daily-ot-base-custom')`，选自定义显示 `_yuanField('dailyOtBase', salaryDailyOtBaseCustomLabel)`（元/天）。模板布局在核心区 `isDaily` 分支（基本日薪下面，两行后接 chip + 提示，不随「加班」勾项隐藏，与月薪 `otCustom` 同在核心区）；旧表单日薪分支经 `_overtimeGroup(showBase: false, showDailyBase: true)` 放进加班分组。`_fieldVisibleInTemplate('dailyOtBase')` = 日薪模式 && 自定义；`_formConfigDraft` / `_save` 都已带该金额。`_cents` 新增 `'dailyOtBase'`。
- **文案**：`salaryDailyOtBaseByDaily` / `salaryDailyOtBaseCustom` / `salaryDailyOtBaseCustomLabel`（标签不带单位，单位写进标签「（元/天）」以区别于月薪「自定义基数」）/ `salaryDailyOtBaseHint`；`salaryDailyRateHint` 与 `salaryMethodLines` 日薪行改写为「加班按加班基数（默认 = 日薪）折算」；中英成对。帮助页与 site 未提日薪加班口径，未动。
- **AI 填写助手**：日薪加班基数两键暂不进提示词，记入 `salary_ai_keys_guard_test._notAiKeys`（理由同 `payday`）；`rateWorkday=0` 从「进 ignored」改为合法生效（`salary_ai_assistant_test` 同步）。
- **测试**：`salary_config_test` +2（倍率 0 往返 / 负值夹 0；日薪加班基数默认、自定义往返、旧 JSON 缺键、枚举脏值）+ 旧用例 `dirty.overtimeWorkdayPercent` 期望 1 → 0；`salary_calc_test` +3（月薪三类加班 + 综合工时倍率 0；时薪 / 日薪倍率 0 不除零；日薪默认按日薪 = 旧行为 / 自定义时加班费 75 元、法定补差 400 元、明细小时工资 ¥25）；`salary_settings_test` +3（旧表单倍率 0 保存读回 0；日薪分支自定义基数落盘；默认按日薪）；`salary_template_actions_test` +2（模板日薪核心区自定义基数 + 倍率 0 落盘；月薪下日薪自定义基数隐藏不校验回退旧值）；`salary_ai_assistant_test` 1 条既有用例改断言（`rateWorkday=0`）。
