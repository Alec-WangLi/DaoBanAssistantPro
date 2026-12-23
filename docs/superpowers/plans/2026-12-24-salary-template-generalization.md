# 工资通用模板（Salary Template Generalization）实现计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 把照着单一工资条设计的「工资计算」改成「选模板 → 填 3 个数 → 对着工资条勾项 → 按月自动算」的通用配置；旧配置保持原样可用。

**Architecture:** 配置仍存 prefs 里的 `salaryConfig` JSON，**没有新 Drift 表、没有迁移**（schema 24 不变）；新键沿用「列表/对象存规范 JSON 字符串」的做法，`fromJson` 缺键/坏值一律容错。分三批交付：批次 1 纯 Dart 领域层（配置契约 + 模板预设 + 自定义加减项 + 社保/公积金分基数 + 年终奖单独计税 + 劳务报酬预扣 + 单测）；批次 2 UI 层（通用文案、模板向导、勾项显隐、高级折叠、空态与入门、自定义项编辑、视觉工装与测试）；批次 3 发版收尾（版本号、更新日志、辅助信息、真机验收、构建与发布）。

**Tech Stack:** Flutter / Dart、Riverpod、Glass 组件与设计令牌、`flutter_test`、`tool/visual` 视觉工装、既有 `salary_*` 测试。

**Spec:** [调研与设计依据](../specs/2026-12-24-salary-template-generalization-design.md)（§4–§7 为方案，§9 为审稿更正；原始调研全文 `work/notes/salary-template-research-20261224.md`，gitignored）。

**当前现场（2026-12-24）：** 分支 `beta`，HEAD `49212f2`（v0.15.16+264），工作区仅新增本计划与上面的 spec；工资相关 13 个测试文件 153 条，`ci.yml` 的 `EXPECTED_TESTS = 1976`（以 `flutter test` 尾行实测为准）。

## Global Constraints（每批都遵守）

- 不改 Drift 表、不跑 `build_runner`；`salaryConfig` 只加 JSON 键，旧配置行为逐字节不变。
- 金额一律用分（`int`）、`salaryRoundDiv` 半进位；E19：小时折算只走 `hourlyFromBaseCents` / `salaryPayCentsForMinutes`。
- E12：用户可见文案走 `L10n.t(zh,en)` 中英成对；真实工资条数字不进仓库/文档/测试/示例/注释（隐私红线，全用虚构数字）。
- E14：单文件 ≤800 行（`salary_config.dart` 已 800 行 → 新字段/编解码先拆 part 文件）；E5：测试日期/时钟走 `appNow()` + `kAnchor`；E11：用例只增不减，`ci.yml` 的 `EXPECTED_TESTS` 用尾行实测值同步。
- 不跑 `dart format`；不并发跑 `flutter test`；跑前确认没有残留 `dart.exe` / `flutter_tester`。
- 不顺手改无关文件；批次 1/2 **不升版本号、不写更新日志与辅助文案、不 push、不打 tag、不发版**（批次 3 才做）；批次 1/2 各自提交一个本地 commit 到 `beta`（conventional commits，带 `Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>`）。
- 支持者开关语义不变：`salaryFeatureActive` 关掉只是不显示，不清 `salaryConfig`；`resetToDefaults` 才清空。

## Review Focus（测试必须钉住）

1. 旧 `salaryConfig` JSON（无新键）解析后与 `const SalaryConfig()` 逐字段一致，计算结果与改前完全一致；既有 153 条 salary 用例原样通过。
2. 新字段容错：未知 `shownItems` 丢弃、未知枚举回落默认、负/超大金额夹断、空名/零金额自定义项丢弃、坏 JSON 字符串不抛异常。
3. 自定义加/减项在月薪 / 时薪 / 日薪 / 计件四种模式都进应发/到手与明细行；年视图 `combineSalaryResults` 正确合计。
4. 年终奖单独计税的跨月累计：此前月份按 `comprehensiveIncomeCents` 累计（不含单独计税年终奖），不重复计税；`combined` 默认行为不变。
5. 劳务报酬预扣边界：800 元、4000 元、20000 元、50000 元；与累计预扣互不串用（`taxContextForMonth` 对劳动报酬返回空上下文）。
6. 社保/公积金分基数：只填社保基数时公积金跟随；单独手填公积金基数/上下限生效；`manual` 基数为 0 时回落到应发（留空=按应发）；旧行为不变。
7. UI 显隐与持久化：`shownItems` 只控制显示不删值；保存 / 恢复默认 / AI 应用 / 切换模板后新字段与自定义项不丢；旧配置（`templateId == ''`）设置页与现在一致。

---

## 批次 1：领域层（纯 Dart，不动 UI / 版本号）

### Task 1.1：拆编解码 + 新增配置字段（JSON 契约）

**Files:**
- Create: `app/lib/domain/salary_items.dart`（`SalaryCustomItem`、`kSalaryItemIds`、编解码/清洗）
- Create: `app/lib/domain/salary_config_codec.dart`（`part of 'salary_config.dart';`，把 `toJson/fromJson/==/hashCode/toString` 与 `parseSalaryConfig` 等搬过去，保证每个文件 ≤800 行，`salary_config.dart` 留出余量）
- Modify: `app/lib/domain/salary_config.dart`（新枚举 + 构造/copyWith/字段）
- Test: `app/test/salary_config_test.dart`

**契约（字段 · JSON 键 · 默认）：**

| 字段 | 类型 | JSON 键 | 默认 | 说明 |
|---|---|---|---|---|
| `templateId` | `String` | `templateId` | `''` | 合法值 `standard`/`timed`/`comprehensive`/`performance`，未知回落 `''`（`''` = 未选/旧配置） |
| `employmentType` | `SalaryEmploymentType` | `employmentType` | `none` | `none`/`partTime`/`dispatch`/`gig`，未知回落 `none` |
| `shownItems` | `List<String>` | `shownItems`（规范 JSON 字符串） | `const []` | 空=旧配置全部显示；非空只显示勾选项；未知 id 丢弃 |
| `customAddItems` | `List<SalaryCustomItem>` | `customAddItems`（规范 JSON 字符串） | `const []` | 自定义加项：进应发、计税与社保基数 |
| `customDeductItems` | `List<SalaryCustomItem>` | `customDeductItems`（规范 JSON 字符串） | `const []` | 自定义减项：税后从到手扣 |
| `housingBaseManualCents` | `int` | `housingBaseManualCents` | `0` | 0=与社保基数相同；>0=单独手填公积金基数 |
| `housingBaseMinCents` | `int` | `housingBaseMinCents` | `0` | 0=不限 |
| `housingBaseMaxCents` | `int` | `housingBaseMaxCents` | `0` | 0=不限 |
| `yearEndTaxMode` | `YearEndBonusTaxMode` | `yearEndTaxMode` | `combined` | `combined`/`separate`，未知回落 `combined` |
| `taxMode` | `SalaryIncomeTaxMode` | `taxMode` | `wage` | `wage`（工资薪金累计预扣）/`labor`（劳务报酬预扣），未知回落 `wage` |

- 新枚举：`SalaryEmploymentType { none, partTime, dispatch, gig }`、`YearEndBonusTaxMode { combined, separate }`、`SalaryIncomeTaxMode { wage, labor }`，各带容错 `fromName`。
- `SalaryCustomItem { String id, String label, int amountCents }`：数组对象键 `{id, label, amountCents}`；`fromJson` 丢弃非 Map / 空 label / `amountCents <= 0` 的项；`label` trim、≤40 字符；`amountCents` 夹到 `[0, 9999999999]`（与 `monthAdjustments` 一致的上限）；最多 30 条；`id` 为空时按顺序补 `'item${index+1}'` 并去重。
- `kSalaryItemIds = ['fixed','bonus','allowance','night','overtime','hours','leave','social','tax','customAdd','customDeduct','monthAdjust']`。
- JSON 编码沿用现有约定：`toJson()` 里全是原始值（列表/对象先 `jsonEncode` 成规范字符串），因此现有 `_sameJson` 逐值比较与 `hashCode => Object.hashAll(toJson().values)` 直接成立；`fromJson` 同时接受 JSON 字符串与原生 List（坏值降级为空表，不抛异常）。
- `fromJson` 的 key 用**完整字段名**（与现有 `basicCents` / `socialBaseManualCents` 风格一致）；`intOf` 用现有 helper，金额 `max: 9999999999`。
- 测试：默认值；round-trip（含列表字段）；旧 JSON（只有旧键）解析 == `const SalaryConfig()`；每个新枚举未知值回落；坏 `shownItems` / 坏自定义项被清洗；相等性（两个独立构造但内容相同的配置 `==` 且 `hashCode` 相等）；`parseSalaryConfig` 空串仍返回默认。

### Task 1.2：`salary_templates.dart` 模板预设

**Files:**
- Create: `app/lib/domain/salary_templates.dart`
- Test: `app/test/salary_templates_test.dart`

**Interfaces（批次 2 直接调用）：**
```dart
SalaryConfig applySalaryTemplate(
  SalaryConfig base,
  String templateId, {
  SalaryEmploymentType employment = SalaryEmploymentType.none,
});
List<String> defaultShownItemsFor(String templateId, {
  SalaryEmploymentType employment = SalaryEmploymentType.none,
});
```

- `applySalaryTemplate` 只改**结构性默认**，**不改任何金额字段**（`basicCents/fixedCents/bonusCents/hourlyRateCents/dailyRateCents/nightAllowanceCents/socialBaseManualCents/customAddItems/customDeductItems/...` 原样保留），保留 `name`、`payday`、`monthAdjustments`、`monthlyBonusOverrides`、`yearEndBonuses`；未知 `templateId` 原样返回。
- 预设表（`applySalaryTemplate` 每次都要显式把这些字段设到位，保证切换模板能复位）：

| 字段 | `standard` | `timed` | `comprehensive` | `performance` |
|---|---|---|---|---|
| `mode` | monthly | hourly | monthly | monthly |
| `employmentType` | none | 取入参（非法按 partTime） | none | none |
| `comprehensive` | false | false | **true** | false |
| `monthlyStandardMode` | fixed | fixed | **statutoryWorkdays** | fixed |
| `overtimeBaseMode` | basic | basic | basic | basic |
| `holidayTotalMode` | false | false | false | false |
| `socialEnabled` | true | partTime/gig=false，dispatch=true | true | true |
| `socialBaseMode` | manual | manual | manual | manual |
| `taxEnabled` | true | true | true | true |
| `taxMode` | wage | gig=labor，其余 wage | wage | wage |
| `yearEndTaxMode` | combined | combined | combined | combined |

- `defaultShownItemsFor`（合法值全部在 `kSalaryItemIds` 内）：
  - `standard`: `['fixed','bonus','allowance','night','overtime','leave','social','tax']`
  - `timed`: partTime/gig → `['night','tax','customAdd','customDeduct','monthAdjust']`；dispatch → 再加 `'social'`
  - `comprehensive`: `['fixed','bonus','night','overtime','hours','leave','social','tax']`
  - `performance`: `['fixed','bonus','night','overtime','leave','social','tax','customAdd']`
  - 未知 id → `const []`。
- 测试：每模板每字段断言（尤其切模板能复位 `comprehensive` / `taxMode` / `employmentType`）；金额字段不被改；未知 templateId 原样；timed 三用工性质（含非法 employment 回落 partTime）；`shownItems` 全部在合法集合内。

### Task 1.3：自定义加减项接入 `finishSalary`

**Files:**
- Modify: `app/lib/domain/salary_tax.dart`
- Test: `app/test/salary_calc_test.dart`（或新 `app/test/salary_custom_items_test.dart`）

**行为：**
- `finishSalary`：在 `adjust`（补发/补扣）行之前逐条追加 `config.customAddItems` 收入行（`label: item.label`、`amountCents: item.amountCents`，非扣款），`gross` 加 `customAddTotal`；在 `otherDeductCents` 行之后逐条追加 `config.customDeductItems` 扣款行（`isDeduction: true`），`net` 再减 `customDeductTotal`。
- `SalaryResult.otherAddCents = config.otherAddCents + customAddTotal`；`SalaryResult.otherDeductCents = config.otherDeductCents + customDeductTotal`（让 `hasDeductions`、年视图汇总自然生效）。
- 无自定义项时输出逐字段不变。
- 测试：月薪（两加一减：行顺序/标签/金额/应发/到手）；时薪（同样出行）；日薪或计件各一条旁证；`combineSalaryResults` 跨月合计 `otherAddCents/otherDeductCents` 且同名行合并；`hasDeductions` 为真。

### Task 1.4：社保与公积金分基数

**Files:**
- Modify: `app/lib/domain/salary_tax.dart`、`app/lib/domain/salary_config.dart`（字段已在 1.1）
- Test: `app/test/salary_calc_test.dart`（或 `app/test/salary_tax_test.dart`）

**行为：**
- `SocialDeduction` 增加 `housingBaseCents`（`baseCents` 仍是社保基数）；`_zeroSocial` 也为 0。
- 新增 `int housingBaseCentsOf(SalaryConfig config, int gross)`：
  - `housingBaseManualCents > 0` → 用它，再按 `housingBaseMinCents/MaxCents`（>0 才夹）；
  - 否则取 `socialBaseCentsOf(config, gross)`，若设了 `housingBaseMinCents/MaxCents`（>0）再夹。
- `socialBaseCentsOf`：`socialBaseMode == manual && socialBaseManualCents <= 0` → 回落用 `gross`（留空=按应发）；`manual > 0` 旧行为不变。
- `socialDeductionFor`：`housing = salaryRoundDiv(housingBase * housingFundBp, 10000)`；`finishSalary` 里社保/公积金两条扣款行的 `detail` 各用各自基数。
- 测试：未设新字段时与旧行为一致（同一 `baseCents`）；单独手填公积金基数；公积金上下限；`manual` 基数留空回落应发；`socialEnabled == false` 仍全 0。

### Task 1.5：年终奖单独计税 + 劳务报酬预扣

**Files:**
- Modify: `app/lib/domain/salary_tax.dart`、`app/lib/domain/salary_model.dart`、`app/lib/domain/salary_calc.dart`、`app/lib/core/l10n.dart`（仅领域警告/明细行文案）
- Test: `app/test/salary_calc_test.dart`（或 `app/test/salary_tax_test.dart`）

**行为：**
- `SalaryResult` 增 `comprehensiveIncomeCents`（默认 0）：`finishSalary` 写入 `gross −（单独计税时的年终奖）`；`combineSalaryResults` 求和；`taxContextForMonth` 的 `prior.add(r.comprehensiveIncomeCents)`（替代 `grossBeforeTaxCents`）。`combined` 时两者相等 → 旧结果不变。
- `int yearEndBonusTaxCents(int bonusCents)`：月均 = `bonusCents / 12`（按分比较边界）→ `≤3000元 3% 速扣 0；≤12000元 10%/210；≤25000元 20%/1410；≤35000元 25%/2660；≤55000元 30%/4410；≤80000元 35%/7160；>80000元 45%/15160`；税额 = `salaryRoundDiv(bonus × rate, 100) − 速扣（分）`，<0 按 0。
- `int laborRemunerationTaxCents(int incomeCents)`：≤80000 分（800 元）→ 0；80000–400000 分 → `(income − 80000) × 20%`；>400000 分 → taxable = `salaryRoundDiv(income × 80, 100)`，再按 `≤2000000 分 → 20%`、`≤5000000 分 → 30% − 200000 分`、`>5000000 分 → 40% − 700000 分`（均 `salaryRoundDiv` 半进位）。
- `monthlyTaxCents`：`config.taxMode == SalaryIncomeTaxMode.labor` → 返回 `laborRemunerationTaxCents(grossBeforeTaxCents)`（忽略 `priorGross` / `withheldSoFarCents`）；`taxContextForMonth` 对 labor 直接返回 `(priorGross: const <int>[], withheld: 0)`。
- `finishSalary`（`config.taxEnabled` 时）：
  - `separate = config.yearEndTaxMode == YearEndBonusTaxMode.separate && yearEnd > 0`；
  - 综合所得个税用 `comprehensiveIncome` 调 `monthlyTaxCents`；`separate` 时另算 `yearEndBonusTaxCents(yearEnd)`，追加扣款行 `L10n.salaryLineYearEndTax`，`taxCents = 综合税 + 年终奖税`；
  - 年终奖税行与普通个税行的顺序：普通个税行在前、年终奖税行紧随其后；
  - `L10n.salaryWarnYearEndBonusTax` 只在 `taxEnabled && yearEnd > 0 && yearEndTaxMode == combined` 时挂；文案改为提示「当前并入综合所得，可在设置里改选单独计税」（同步检查引用它的测试断言）；`separate` 不挂该警告；
  - `taxMode == labor` 时个税行 `detail` 用新 `L10n.salaryTaxDetailLabor(taxable)`（如「按劳务报酬预扣（应纳税所得额 ¥X）」）；`wage` 不变。
- 测试：单独计税各档边界（含 36000/144000 等临界）；`separate` vs `combined` 当月税额差；跨月累计（1 月发年终奖单独计税、2 月工资，累计基数不含 1 月年终奖）；`combined` 默认下旧断言全绿；劳务报酬 800/4000/20000/50000 元边界与月度不累计（2 月不因 1 月收入变档）。
- 行数：`salary_tax.dart` 338 → 新增后仍须 ≤800。

### 批次 1 验收与回报

- `cd app && flutter analyze`（用 `tools/build-env.ps1`/`bash tools/flutter-test.sh` 的环境）No issues。
- `bash tools/flutter-test.sh` 全绿；记尾行 `+N` 为新 `EXPECTED_TESTS` 依据；若新增用例，同步 `.github/workflows/ci.yml` 的 `EXPECTED_TESTS`。
- `python scripts/standards_check.py`、`python scripts/link_check.py`（改了 docs 才必须）。
- `git status --short` 无越界文件；提交 1 个 commit；不 push/不 tag/不升版本。
- 回报 ≤2KB：状态 / 改了什么 / 原始验证尾行 / commit / 未做未验 / 风险。

---

## 批次 2：UI 层（依赖批次 1 契约；不改契约）

### Task 2.1：l10n 通用化 + 新增文案
- 改掉照单一工资条写的分组说明（`app/lib/core/l10n.dart:2387-2391` 一带）：`fixedCents` → 「固定补贴（岗位/技能/工龄等）」、`otherAllowanceCents` → 「月度补贴（交通/餐补/通讯等）」、`bonusCents` → 「月度奖金 / 绩效」、`otherAddCents` → 「其他加项（每月固定）」、`otherDeductCents` → 「其他扣款（食宿/水电等）」。
- 新增文案（中英成对，`t(zh,en)`）：4 模板名与一句适用人群、T2 用工性质三选一与提示、向导 3 步标题/按钮/空态、勾项卡标题与 12 项标签、高级折叠标题、自定义加/减项与「常见项快加」chips（岗位工资/工龄工资/全勤奖/餐补/交通补贴/高温津贴/中班津贴/护龄津贴）、公积金基数/上下限、个税口径（工资薪金累计预扣/劳务报酬预扣）、年终奖计税（并入综合所得/单独计税）、空态「最少填 1 项（基本工资）即可开始算」。
- 改 `help_content.dart` 工资计算 FAQ（模板、勾项、分基数、单独计税、劳务报酬各一条）。
- 不写真实数字；`i18n_guard_test` 必须绿。

### Task 2.2：设置页模板化重排（`salary_settings_form.dart` / `salary_settings_sections.dart`）
- 顶部模板卡：已选模板时显示模板名 +「更换模板」；`templateId == ''` 时保留**现有全部字段与布局不动**，只加一张「用模板快速设置（约 30 秒）」入口卡（这样旧配置与 19 条 settings 测试保持绿）。
- `templateId != ''` 时：
  - 常显核心：计薪方式（可切）、姓名、基本工资 / 时薪 / 日薪、加班基数（月薪：基本工资 ↔ 基本+固定补贴 一键切）、AI 助手、示例对照。
  - 「我的工资条有这些项目」勾选卡（`GlassChoiceChip`，`shownItems`，12 项 id；键 `salary-item-<id>`）：未勾选的分区不渲染、**不清值**；保存写回 `shownItems`。
  - 「常见项快加」chips：点一下追加一条对应名称的自定义加项（金额空=0），进入 `customAdd` 列表编辑。
  - 各分区映射：`fixed/bonus/allowance` → 工资构成字段；`night` → 夜班；`overtime` → 加班（加班基数常显，其余高级折）；`hours` → 工时/综合工时（综合工时须显示「须经单位获批」提示）；`leave` → 请假；`social` → 社保公积金（新增「公积金基数（留空=同社保基数）」）；`tax` → 个税（新增「个税口径」「年终奖计税」）；`customAdd`/`customDeduct` → 自定义加/减项列表（名称+金额，增/删行）；`monthAdjust` → 按月补发/补扣。
  - 高级折叠（默认收起，键 `salary-advanced-toggle`）：月计薪天数、日标准工时、加班次月发放、节假日合计/另付、请假比例、每班扣休息、综合工时月标准口径、社保基数下限/上限、公积金基数下限/上限、企业年金、专项附加/其他税前扣除/此前已预扣、发薪日/桌面、旧字段 `otherAdd`/`otherDeduct`。
  - 保存 / 恢复默认 / AI 应用保留新字段与自定义列表（照 `monthAdjustments` 的现有做法）；`_formConfigDraft()` 也要带新字段，防止 AI 应用把新字段冲成默认。
- 表单 helper 都在 part 文件里不能 `setState`（用 `_setState`）。

### Task 2.3：模板向导（3 步）与空态入口
- 新建 `app/lib/features/salary/salary_template_wizard.dart`（全屏或玻璃弹层，按键 `salary-wizard-*`）：
  1. 选模板：4 张卡（标准月薪 / 工厂计时〔再选 非全日制 / 劳务派遣 / 平台零工·日结〕 / 综合工时〔勾选「单位已获批综合计算工时」才能下一步〕 / 绩效+津贴）。
  2. 填核心：≤3 项输入（T1：基本工资、缴费基数〔留空按应发〕、社保/个税开关；T2：时薪〔+ 用工性质说明〕；T3：基本工资；T4：基本工资、绩效），文案写明「最少只填 1 项」。
  3. 预览：用当前排班/补记/覆盖调 `salaryForCalendarMonth` 算本月预估（应发 / 到手；无排班如实提示）→「保存并开始」写 prefs 并回工资页。
- 向导取消/返回不改配置；`applySalaryTemplate` 后用草稿填金额，`_ensure` 写入 `AppSettings.salaryConfigJson`。
- 空态入口：`salary_entry_card.dart` 未配置引导文案与 `salary_screen.dart` 空态加「用模板 30 秒设置」按钮（键 `salary-template-start`），打开向导。
- Widget 测试：4 模板 + T2 三用工性质 → 保存后解析 `salaryConfig` 断言 templateId/employmentType/mode/shownItems/socialEnabled/taxMode；取消不改；已配置时入口不出现/不改现状。

### Task 2.4：测试、视觉工装、文档
- Widget 测试：向导、勾项显隐（隐藏但保值）、高级折叠、自定义加减项增删保存、新字段保存、旧配置 UI 不变、恢复默认 / AI 应用保留新字段；既有 `salary_settings_test` / `salary_screen_test` 全部保持绿（只增不改）。
- 视觉工装：`tool/visual/visual_screens.dart` 新增向导屏与勾项设置屏（编号顺延 123+，样本全虚构；`screenExtraPrefs` 注入带 `templateId` 的 `salaryConfig`）；跑 `bash tools/flutter-test.sh --no-pub tool/visual/device_matrix_test.dart tool/visual/text_fit_guard_test.dart tool/visual/visual_invariant_test.dart`，清零新增 overflow / 对比度不变量；同步 `docs/decisions/ui-rules.md` 计数（按惯例）。
- `ci.yml` 的 `EXPECTED_TESTS` 同步实测尾行；批次 2 验收同批次 1，commit（不 push/不 tag/不升版本）。

---

## 批次 3：发版收尾（真机验收 + 测试版发布）

- 版本 `0.15.16+264 → 0.15.17+265`：`app/pubspec.yaml` 与 `app/lib/core/app_info.dart` 同步（`app_info_test` 盯着；X.Y 不动，Z=1 测试版）。
- 更新日志：`_changelogZh/_changelogEn` 头部 prepend 本版条目（窗口固定 10 条）；`docs/changelog/v0.15.md` 补一条；`site/index.html` 更新日志、`README.md` 版本与功能文案、`PRODUCT_SPEC.md` 抬头与能力、帮助页同步；`python scripts/link_check.py` / `standards_check.py`。
- 真机（照 `verify-on-device-before-release` / 上一轮 `work/notes/device-test/report.md` 流程）：`tools/build-env` 环境 `flutter build apk --release --target-platform android-arm64` → `adb install -r` 保数据 → 逐条点：向导 4 模板、勾项显隐、旧配置仍能打开、自定义加减项、单独计税、劳务报酬、空态入口；还原改动过的用户数据，截图落 `work/tmp/`。
- 提交 → `git push origin beta` → `git tag v0.15.17 && git push origin v0.15.17` → 写 `tools/gh/release-notes-v0.15.17.md` → `pwsh -File tools/_run-release.ps1`（不要手写 gh）→ curl 核对 main `latest.json` 与 README 下载行。
- 若当轮用户要求「先不要发布、等我真机测试」→ 停在出包 + APK 交付。

---

## 不做 / 延后（写进最终汇报，不算遗漏）

- 自定义项的 `taxable / socialIncluded` 标志（要把「应发合计 / 计税收入 / 社保基数」拆三套口径，牵连累计预扣与对账，下一轮单做）。
- 中班津贴（需给班次加「中班」标记 → Drift 改表 + 迁移）、夜班按比例（如天津 5%/10%）、高温津贴按月份自动算（本轮用自定义加项手填月额 + 快加 chips）。
- 试用期 / 入离职首月 / 转正补差折算；病假医疗期。
- 多套配置（调薪/换岗）、城市社保预设、最低工资保底提示。
- AI 资料页 25 项精简 / 一步化 / 工资条图片识别（本轮不动 AI 提示词与资料页；新字段由 AI 在后续版本补）。
- 硬合并 `fixed / otherAllowance / otherAdd` 与四套奖金：本轮用「通用标签 + 自定义加减项 + 模板」替代，避免迁移旧配置与大面积改测试。
