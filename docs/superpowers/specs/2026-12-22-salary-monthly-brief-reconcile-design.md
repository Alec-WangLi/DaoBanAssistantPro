# 工资资料模板 + 月度浮动奖金与对账 设计（v0.15.9）

> 状态：待实现；分三批串行开发，同一时刻只有一个写者。
> 本文件既是方案定稿，也是各批次会话的自包含说明。

## 目标

1. **B 方案**：在 App 内填写「我的工资资料」，生成一段固定格式文本，与提示词一起复制发给豆包等 AI，减少 AI 因缺信息而漏字段或猜错口径。
2. **月度浮动项**：奖金 / 绩效按月覆盖、年终奖单列，不再要求每月改「设置」里的默认值。
3. **发薪后对账**：输入工资条应发合计（或个税 App 本期收入），与 App 估算应发对比，一键把差额记入本月奖金 / 绩效或补发补扣；年视图可做年度对账。

## 本版不做

- 年终奖「单独计税 / 并入综合所得」双算法（先按并入综合所得估算 + 结果警告，二期再做）。
- 从 App 排班自动计算班数带入资料（先手填，二期可选）。
- 个税 App 自动导入。
- 任何联网 / 数据库迁移 / 新 Drift 表。

## 数据模型

### `SalaryConfig`（`app/lib/domain/salary_config.dart`）新增两个按月 map

| 字段 | 含义 | 规则 |
|---|---|---|
| `monthlyBonusOverrides: Map<int, int>` | 某月实际奖金 / 绩效（分），键 `YYYYMM` | 该月有覆盖用覆盖值（可为 0），否则用默认 `bonusCents`；非负；非法月份 / 负数丢弃 |
| `yearEndBonuses: Map<int, int>` | 某月年终奖（分），键 `YYYYMM` | 仅该月生效；非负；非法丢弃；不再另设默认年终奖 |

- 沿用现有 `monthAdjustments` 专管「按月补发 / 补扣」，三者互不混用。
- 序列化字段名：`monthlyBonusOverrides`、`yearEndBonuses`（JSON 对象，键为月份字符串，值为分）；`copyWith` / `toJson` / `fromJson` / 相等性都要覆盖。
- 便捷方法（建议，批次 2 会用到）：
  - `int? monthlyBonusOverrideFor(int year, int month)`
  - `int effectiveBonusCentsForMonth(int year, int month)`（有覆盖用覆盖，否则 `bonusCents`）
  - `int yearEndBonusForMonth(int year, int month)`（没有返 0）

### 新 prefs（与 `salaryConfig` / `salaryDayOverrides` 同级，放 `app_settings.dart`）

| 常量 | 键 | 内容 |
|---|---|---|
| `kSalaryMonthlyActualsKey` | `salaryMonthlyActuals` | JSON：`{"YYYYMM": 实际应发（分）}` |
| `kSalaryAnnualActualsKey` | `salaryAnnualActuals` | JSON：`{"YYYY": 全年收入（分）}` |

- `AppSettings` 增加 `salaryMonthlyActualsJson` / `salaryAnnualActualsJson`，`_load` 读盘、`copyWith`、notifier 增加 `setSalaryActuals...` 写盘方法（命名可自定，批次 2 需知道）。
- 备份 `encodePrefs` 会导出全部 prefs，无需改备份逻辑；确认恢复后 `appSettingsProvider` 能读到（沿用现有机制）。
- 新领域文件 `domain/salary_reconcile.dart`：两个 prefs 的编解码与容错解析、差额 / 年度汇总纯函数。

## 计算口径

- **月度奖金覆盖**：`addNightAndAllowances`（`salary_modes.dart`）与 `_salaryPiece`（`salary_calc.dart`）原先直接读 `config.bonusCents`，改为按 `draft.fromDay..toDay` 命中的月份取「生效奖金」。可参考 `salary_tax.dart` 的 `monthAdjustmentInRange` 做月份命中；覆盖生效时明细行可带 `detail` 标明本月覆盖（文案由 l10n 提供）。
- **年终奖**：`finishSalary`（`salary_tax.dart`）在所有计薪方式里都加一行 `salaryLineYearEndBonus`（金额 >0 才加），计入应发与累计预扣；`taxEnabled && yearEnd > 0` 时给结果加一条警告 `salaryWarnYearEndBonusTax`：「年终奖个税暂按并入综合所得估算，未按单独计税」。
- **累计个税**：`taxContextForMonth` 逐月调用 `salaryFor`，覆盖与年终奖按各自月份自动生效，无需改签名。
- **年视图**：`combineSalaryResults` 用每月 `bonusCents` 与明细行合并即可；年终奖行会被合并到「年终奖」标签。

## 对账规则（纯函数放 `salary_reconcile.dart`）

- 月度实际收入保存「应发合计」或「本期收入」（税前，分）。App 估算应发使用 `SalaryResult.grossBeforeTaxCents`。
- 差额 = 实际 − 估算：
  - 差额 = 0：保存后状态为「已对上」。
  - 差额 ≠ 0 时提供三种处理：
    1. **记入本月奖金 / 绩效**：新覆盖值 = 当前生效奖金 + 差额；<0 时不可用（提示改用补发补扣）。
    2. **记入补发 / 补扣**：`monthAdjustments[YYYYMM] += 差额`；结果为 0 时删除该键。
    3. **只记实际收入，不改计算**。
- 年度对账：全年应发 = 年视图汇总应发；已录月份合计只统计有实际收入的月份，并说明未录月份数；可另填「个税 App 全年收入」（`salaryAnnualActuals`）与全年应发对比。12 个月都录且差额都为 0 时给出「全年已对上」。

## 定稿的「工资资料模板」

### 填写表单（新页面 `SalaryAiBriefScreen`，批次 2 实现）

分三组，留空项不写入生成文本；**只在页面内存中，不落盘不写 prefs，返回即清空**。

**① 工资条**
- 工资条月份（默认上一个自然月，可改）
- 应发小计（元）/ 实发（元，选填）/ 个人所得税（元，选填）
- 工资条项目明细（多行文本，每行「名称 金额」，占位提示给虚构示例）

**② 个税 App**
- 本期收入（元，选填；留空用应发小计）
- 专项附加扣除（元/月；没有就填 0）
- 本期其他扣除明细（多行文本，如「年金 … / 公务交通 … / 通讯 …」）
- 本年此前已预扣个税（元，选填）

**③ 排班与口径**
- 排班方式（文本，如白夜休休）
- 每班时长（小时）/ 每班扣休息（分钟，默认 0）
- 本月上班班数 / 其中夜班班数
- 加班（值班）费归属：当月排班 / 上月排班
- 工时制度：标准工时 / 综合计算工时；综合工时再选月标准口径：当月法定工作日 × 日标准工时 / 固定小时数（填小时）
- 加班基数：基本工资 / 基本 + 固定补贴 / 自定义金额 / 不确定（让 AI 按加班费反推）
- 奖金发放：每月固定 / 每月浮动 / 本月一次性 / 不确定
- 社保缴费基数（元，选填）/ 公积金缴费基数（元，选填；相同只填社保即可）
- 其他说明（多行，选填）

### 生成文本格式（空项省略，空分组不出标题）

```
【工资条 · YYYY年M月】
应发小计：… 元
实发：… 元
个人所得税：… 元
工资条项目：
<逐行原文>

【个税 App · YYYY年M月】
本期收入：… 元
专项附加扣除：… 元/月
本期其他扣除明细：
<逐行原文>
本年此前已预扣个税：… 元

【排班与口径】
排班方式：…
每班时长：… 小时；每班扣休息：… 分钟
本月：上班 … 个班，其中夜班 … 个
加班费归属：…
工时制度：…；月标准口径：…
加班基数：…
奖金发放：…
社保缴费基数：… 元；公积金缴费基数：… 元
其他说明：
<自由文本>
```

- 生成器放 `domain/salary_ai_brief.dart`（纯 Dart，数据类 `SalaryAiBrief` + `buildSalaryAiBriefText`），文案走 `L10n` 中英双语；批次 1 先实现数据类、生成器与测试。
- 复制给 AI 的完整内容 = 提示词 + 分隔线（如 `\n\n---\n以下是我的工资信息：\n`）+ 资料文本。

## AI 提示词与解析扩展

- 新增可接受键（`_salaryAiPromptZh/En` 的字段键列表与规则同步）：
  - `monthlyBonus=YYYY-MM:金额` → `monthlyBonusOverrides`（该月奖金 / 绩效覆盖；0 表示本月无奖金，是有效覆盖值）
  - `yearEndBonus=YYYY-MM:金额` → `yearEndBonuses`（该月年终奖；非负）
- 规则：
  - 奖金每月固定 → `bonus=金额`（默认月度奖金）；
  - 当月浮动 / 一次性 / 绩效 → `monthlyBonus=YYYY-MM:金额`，不改默认；
  - 年终奖 / 十三薪 → `yearEndBonus=YYYY-MM:金额`；
  - 补发 / 补扣仍走 `monthAdjust=YYYY-MM:金额`。
- 提示词示例补一个虚构的 `monthlyBonus` 行；更新解析器（`salary_ai_assistant.dart` + `salary_ai_parsing.dart`）：支持多行、非法值进 `ignored`、与现值相同进 `unchanged`、`needsConfirm`（覆盖值把该月已有非零生效奖金改成 0 等）、预览可勾选、`applySelected` 生效。旧回复完全兼容。

## UI（批次 2）

- **AI 页**（`salary_ai_screen.dart`）：顶部步骤改为「1）填写我的工资资料（可选）→ 2）复制提示词和资料 → 3）粘回解析预览」；入口按钮进 `SalaryAiBriefScreen`；返回显示摘要、可再编辑 / 清空；主按钮 `salary-ai-copy-bundle`「复制提示词和我的资料」（无资料时等同只复制提示词），保留 `salary-ai-copy`「只复制提示词」。
- **工资页月视图**新增「本月变动与对账」卡片：
  - 本月奖金 / 绩效（显示默认或覆盖，点开弹层编辑 / 恢复默认）
  - 年终奖（点开编辑 / 清零）
  - 对账行（未录入 / 已对上 / 差 ¥x），弹层 `showSalaryReconcileSheet` 按上面规则实时算差额 + 三种快捷处理
  - 只影响当月；写回 `salaryConfig` prefs。
- **年视图**新增「年度对账」卡片（全年应发、已录月份 / 未录月份、已录差额、个税 App 全年收入选填与差额、全年对上提示）。
- **设置页**：奖金标签改「默认月度奖金（每月固定才填）」并补提示；保存 / 恢复默认 / AI 应用时保留两个新 map（恢复默认清空，与现有按月补发一致）。
- 视觉工装新增：`119_salary_ai_brief`（填写页）、`120_salary_reconcile`（月卡：有覆盖 + 有差额）、`121_salary_year_reconcile`（年卡），在 `screenExtraPrefs` 注入样本 prefs；全部走 `text_fit_guard`。

## 分批执行

### 批次 1：领域层 + AI 解析（新会话执行）

**范围（只动这些文件及其测试/l10n 领域文案）**
- `app/lib/domain/salary_config.dart`
- `app/lib/domain/salary_modes.dart`
- `app/lib/domain/salary_calc.dart`
- `app/lib/domain/salary_tax.dart`（或等价实际位置）
- `app/lib/domain/salary_reconcile.dart`（新）
- `app/lib/domain/salary_ai_brief.dart`（新）
- `app/lib/domain/salary_ai_assistant.dart` / `salary_ai_parsing.dart`
- `app/lib/state/app_settings.dart`（两个新 prefs）
- `app/lib/core/l10n.dart`（只加本批需要的提示词、字段标签、警告、资料模板文案）
- 测试：`salary_config_test.dart`、`salary_calc_test.dart`、`salary_tax_test.dart`（如有）、`salary_ai_assistant_test.dart`、新 `salary_reconcile_test.dart`、新 `salary_ai_brief_test.dart`

**不要做**：不改任何 `features/` 页面、不碰版本号 / `ci.yml` / 文档 / site / 视觉工装；不格式化全文件（禁止 `dart format`）；不提交真实工资数字。

**验收**：`bash tools/flutter-analyze.sh` 0 issue；上述测试全绿；E14（源文件 ≤800 行）；给出原始测试尾行与新增用例数；commit 到 `beta` 不 push；报告改了什么、接口名、commit 号、未做 / 未验项。

### 批次 2：UI + 组件测试 + 视觉工装（等批次 1 验收后再开新会话）

- `salary_ai_brief_screen.dart`（新）、`salary_ai_screen.dart`、`salary_reconcile_sheet.dart`（新）、`salary_screen.dart`、`salary_cards.dart` / `salary_sheets.dart`、`salary_settings_form.dart`、`visual/visual_screens.dart`、l10n UI 文案、对应 widget / 视觉用例。
- 完成后 analyze + 相关测试 + `tool/visual/` 全绿；commit 到 `beta` 不 push。

### 批次 3：版本 / 文档 / 全量验证 / 发布

- `0.15.9+257`；更新 changelog、site、README、PRODUCT_SPEC、AGENTS 最近改动、`docs/decisions/salary.md`、`docs/changelog/v0.15.md`、`version-history.md`、更新公告、`ci.yml` 用例数；全量 `flutter test` + `tool/visual/`；构建 APK、打 tag、发布并回读核对。

## 隐私红线（所有批次）

- 用户真实工资条数字不得写入仓库任何文件、测试、示例、注释或视觉样本；测试与素材一律用虚构数字。
- 资料填写页数据只在内存 + 剪贴板，不落盘、不写 prefs；UI 明示这一点。

## 本仓命令与环境

- 仓库根：`C:\Users\Alec\Documents\DeepSeekHermesData\shiftassistant`，分支 `beta`。
- analyze：`bash tools/flutter-analyze.sh`；测试：`bash tools/flutter-test.sh <路径...>`；视觉：`bash tools/flutter-test.sh tool/visual/`。
- 同一时刻只跑一份 `flutter test`；不跑 `dart format`；读写文本 UTF-8 无 BOM；新界面遵循设计令牌（`AppTokens`）与 i18n guard（界面文字全走 `L10n`）；玻璃弹层用 `showGlassSheet` + `GlassSheetPanel`（把手守门）。
- 开工先按 `AGENTS.md` 的 SOP 看现场、读 `docs/standards/README.md` / `dev-standards.md`，按任务挑 `docs/decisions/salary.md`。
