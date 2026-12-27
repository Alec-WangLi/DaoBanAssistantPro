# 规范审计 · 2026-12-28（UI 标准化批次 1–5 收口）

> 对应提交：beta `aed2e61`（批次 4b 基线）+ 本批（批次 5 治理常设，提交号见 `git log`）。
> 复核对象：`docs/standards/README.md` §4 守门矩阵 D18–D22 / E20 的强度与现状是否一致；
> 规范层四份体积、措辞漂移。本文只记**证据与判定**，规范正文在 `docs/standards/`。

## 1. 判定表（D18–D22 / E20）

| 编号 | 矩阵原写法（批次 1 草案） | 实测（2026-12-28） | 判定 |
|---|---|---|---|
| D18 | 半机器（目标态，批次 3） | `app/test/app_icon_guard_test.dart` 6 条用例：`Icons.` 仅 app_icons.dart、`_outline`/`_rounded` 0、四轴禁词、`IconButton` 必带 `tooltip:`、AppIcons 全 `static const` / 130 角色 / 一码点一角色、种数/文件数基线只减、裸 `GestureDetector` 包 `Icon`；Icon+Text 间隙 `spaceXs` 棘轮 4（盲区：只认 Icon→SizedBox→Text 三行相邻） | 机器拦（批次 3）；间隙半机器 |
| D19 | 半机器（目标态，批次 4a） | `app/test/color_contrast_pairs_test.dart`（正文/inkMuted/solidAccent/success/navInactiveForeground 3:1/dangerSolid/onDanger/dangerInk/warning 成对/scrim/两档 IconButton 状态层/Material 状态层）+ `app/test/ui_literals_guard_test.dart`（Colors 70 / alpha 210 棘轮）+ `solid_accent_guard_test` + `theme_icon_ink_test`。盲区：`outline`/`outlineVariant`/`focusRing` 未定义（TD-03）、`FilledButton`/`ListTile` 状态层未接（TD-04）、alpha 字面量存量靠棘轮 | 半机器（批次 4a），盲区写进矩阵 |
| D20 | 半机器（已落地批次 2；控件高度扫描 = 批次 4） | `app/test/design_tokens_test.dart`（间距 7 节奏档 + 光学 4 档 + 扩扫 5 项）+ `AppSizes`（15 成员，`hit_target_48_test` 7 条钉 48dp 命中区与语义几何）；控件高度字面量扫描未做（TD-05） | 半机器（批次 2–4b） |
| D21 | 半机器（曲线/时长已落地批次 2；描边/阴影 = 批次 4） | `app/test/ui_literals_guard_test.dart` 守 `Curves\.` 0 与 `Duration(seconds:)` 具名豁免；`AppMotion` 54 成员全在登记表；`BoxShadow(` 21、`Border.all(...width: 数字)` 6 未令牌化（TD-01/TD-02）；`disableAnimations` 靠工装 | 半机器（批次 2），描边/阴影 TD |
| D22 | 机器拦（目标态，批次 5；登记表内容自守） | `app/test/token_registry_guard_test.dart` 新建 6 条：源码公开成员 ↔ 登记表双向核对（缺失名单给出）、命名白名单（既有名字快照 + 规则正则，自证 `blue500`/`background2` 违规、`onDanger`/`warningContainer`/`curveStandard` 合法）、`removedTokens`（已删不在源码、保留仍在）、用途注释（3 行内或分组注释，具名豁免 `kCommentExempt`）；`scripts/standards_check.py` 核规范层路径/矩阵/体积 | 机器拦（批次 5）；登记表内容自守 |
| E20 | 自守（共享件完成清单） | 清单 8 条在 `docs/decisions/ui-standards-reference.md` §5；机器只间接守（令牌/屏单/48dp/图标各自守卫） | 自守 |

## 2. 漂移清单（当次修完）

| 漂移 | 修法 | 状态 |
|---|---|---|
| `docs/standards/ui-standards.md` D22 写「批次 5 建 token_registry_guard_test（目标态）」 | 改为 `app/test/token_registry_guard_test.dart` 已落地 + 断言内容 | 已修 |
| `docs/standards/ui-standards.md` D19/D20/D21 写「批次 4/5 待做」 | 改为 TD-03/04/05、TD-01/02、TD-05 引用 `docs/decisions/ui-tech-debt.md` | 已修 |
| `docs/standards/README.md` §4 D2/D19/D20/D21/D22 行「目标态 / 批次 4」 | 更新为真实测试文件与 TD 引用 | 已修 |
| `docs/standards/README.md` §6 现状段写「5 仍标目标态」 | 改为「5 登记表守卫与治理常设均已落地」 | 已修 |
| `docs/standards/design-principles.md` D1/D2/D17 仍写「批次 4 目标态」 | 改为已落地 / TD-05 / `color_contrast_pairs_test` 守 | 已修 |
| `docs/decisions/ui-standards-reference.md` §2–§4 标「草案」、§4 描边/阴影「目标态，批次 4」 | 标为已落地批次 2–4b；描边/阴影改指 TD-01/02 | 已修 |
| `docs/decisions/ui-tokens-registry.md` 写「草案」、§1 有 45 个 `AppMotion` 成员错位 + 缺 6 个 AppTokens 成员、130 个 AppIcons 角色 / 17 个 ChristmasPalette 字段 / 10 个 CapsuleEdgeTokens 常量 / 7 个 shift_palette 成员未列名 | 重写为受检表（`###` 小节 ↔ 源文件映射），逐名列出全部公开成员；§5 `removedTokens` 写为正式表 | 已修 |
| `docs/standards` 四份体积 57,195 B（55.9 KB，余 ~0.1 KB） | 改写后 56,961 B（55.6 KB，净 −234 B） | 已修 |
| `AGENTS.md` 35,775 B（未超 35 KiB 但无余量） | 引用处改为指向登记表/技术债/守卫，35,654 B（净 −121 B） | 已修 |

## 3. 这一轮新查出来的

- 登记表 §1 把 `AppMotion` 的 44 个成员仍算在 `AppTokens`（批次 2 拆分后未移表），且用「`lens*` 33 个」通配概括 → 无法逐名核对。本批按源文件逐名重列，守卫反向核对能发现表里多写的名字。
- `AppTokens` 批次 4a 新增的 `disabledContainer` / `disabledContent` / `stateLayer` / `stateLayerFor` / `warning` / `warningContainer` 6 个公开成员只在 §2 说明里出现、未进 §1 表 → 已补进 §1 并由守卫核对。
- `AppColors.shiftDay/shiftNight/shiftAfterNight/shiftRest` 实测 0 引用（只定义处）→ 已删；`inkMutedLight` 0 引用 → 已删；`inkMutedDark` 3 处（`alarm_ringing_screen.dart:373,403,670`）与 `glassShadow` 2 处保留（不改观感），进 `removedTokens` 与 TD-01/TD-06。
- 用途注释：`AppTokens` 34 个、`AppMotion` 3 个 `static const` 上方 3 行无注释（多为同组常量或分组注释覆盖）→ 守卫按「3 行内 `//` 或分组注释」口径 + 具名豁免 `kCommentExempt`（27 个），不改大量注释。
- 技术债实测：`BoxShadow(` 21、`Border.all(...width: 数字)` 6、`strokeWidth:` 2、`strokeHair/strokeThick` 调用 0、`outlineVariant` 2、`FilledButton` 9、`ListTile` 59、`ThemeExtension` 0、`withValues(alpha: 数字)` 宽口径 250 → 落 `docs/decisions/ui-tech-debt.md` TD-01–TD-09。

## 4. 复现命令

```bash
bash tools/flutter-test.sh test/token_registry_guard_test.dart
bash tools/flutter-test.sh test/app_icon_guard_test.dart
bash tools/flutter-test.sh test/color_contrast_pairs_test.dart
bash tools/flutter-test.sh test/ui_literals_guard_test.dart
bash tools/flutter-test.sh test/hit_target_48_test.dart
python scripts/standards_check.py
python scripts/link_check.py
```
