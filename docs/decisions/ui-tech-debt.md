# UI 标准化技术债台账

> 2026-12-28 批次 5 建立（`docs/standards/ui-standards.md` D19–D22 的未落地项归口）。
> 每条都是**实测可查**的现状；还清时把状态改为「已还（提交号）」并从登记表 `TD-xx` 引用处移除。
> 数字是 2026-12-28 grep 快照（命令见各条），**不是契约**（README §5.2）。

| ID | 位置 | 现状（实测 2026-12-28） | 为何未做 | 优先级 | 计划何时还 |
|---|---|---|---|---|---|
| TD-01 | 阴影阶梯 `elevCard` / `elevFloating` / `elevDialog` | `BoxShadow(` 21 处（15 文件：`core/design_tokens.dart` `glassShadow` + 14 个界面/共享件文件）；`glassShadow` 仅 `glass.dart:156`、`glass_snackbar.dart:97` 2 处在用 | 批次 4a/4b 只做颜色与尺寸，零观感改动；阴影阶梯需先定配方再同值替换，改配方会改观感 | 中 | 下一轮 UI 观感批次（与 `glassShadow` 并入一起做） |
| TD-02 | 描边 `strokeHair` / `strokeThick` | `AppSizes` 已定义（1 / 2）；`strokeHair`/`strokeThick` 调用 0 处；`Border.all(...width: 数字)` 6 处、`strokeWidth:` 2 处（数字 1） | 同值替换会触碰 8 处手写描边，需逐处核对是否与 `strokeHair` 同义 | 低 | 下一轮清理 |
| TD-03 | `outline` / `outlineVariant` / `focusRing` 令牌 | 未定义；现用 `colorScheme.outlineVariant` 2 处、`colorScheme.outline` 1 处；需 ≥3:1 实测值 | 无实测值不编造；D19 只落地了 `danger*`/`warning*`/`scrim`/状态层 | 中 | 下一轮 D19 补全（先实测 3:1 再登记） |
| TD-04 | `FilledButton` / `ListTile` 状态层 | `FilledButton` 9 处、`ListTile` 59 处；4a 只给 `IconButton` 接了 `stateLayer*` | 4a 范围只到 `app_theme.dart` 的 `iconButtonTheme`；`FilledButton`/`ListTile` 的状态层需要逐个确认不破坏玻璃件按压观感（D19：玻璃件不叠底色） | 中 | 下一轮 D19 补全 |
| TD-05 | 节奏档内裸数字 | `withValues(alpha: 数字)` 宽口径 250 处 / 45 文件（`ui_literals_guard_test` 棘轮基线 alpha 210、Colors 70，只减不增） | 批次 2 基线；存量只能逐步收编，不能一次全改（改观感） | 低 | 随每次改到的文件顺手减 |
| TD-06 | `inkMutedLight` / `inkMutedDark` 处置 | `inkMutedLight` 0 引用 → 已删（批次 5）；`inkMutedDark` 3 处引用（`alarm_ringing_screen.dart:373,403,670`）→ 保留 | 换 `inkMuted(context)` 会改响铃页固定深底观感（`#9A9AB0` ≠ `onSurface@0.62`） | 低（已结案） | 已结案（保留并登记） |
| TD-07 | `AppColors` 保留原因 | 清理后剩 `primary`/`sky`/`teal`/`orange`/`rose`/`accentPalette`/`bgBlob`：主色候选（21 处 `accentPalette`、10 处 `primary` 等）+ 响铃光斑 | 班次色 4 颗已删；主色候选是主题入口，不在 D22 清理范围 | —（保留） | 不计划删除 |
| TD-08 | `ThemeExtension` 薄适配器 | 全仓 `ThemeExtension` 0 处；语义色表已稳定 | 评估结论：`AppTokens` 静态常量 + `context` 函数已够用；薄适配器只在需要随 `Theme` 动态换语义色时才有收益，暂不做（决策记录，不必实现） | 低 | 不计划（除非做多主题动态语义色） |
| TD-09 | `ui_literals_guard_test` 棘轮基线 | Colors 70 / alpha 210（`app/test/ui_literals_guard_test.dart:39-40`）；只减不增 | 存量清不掉只能随改随减 | 低 | 持续（每次改到的文件顺手降） |

## 复现命令（2026-12-28）

```bash
grep -rn 'BoxShadow(' app/lib --include=*.dart | wc -l                    # 21
grep -rnE 'Border\.all\([^)]*width:\s*[0-9]' app/lib --include=*.dart | wc -l  # 6
grep -rn 'strokeWidth:' app/lib --include=*.dart | wc -l                  # 2
grep -rn 'strokeHair\|strokeThick' app/lib --include=*.dart | grep -v app_sizes.dart | wc -l  # 0
grep -rn 'outlineVariant' app/lib --include=*.dart | wc -l                # 2
grep -rn 'FilledButton' app/lib --include=*.dart | wc -l                  # 9
grep -rn 'ListTile' app/lib --include=*.dart | wc -l                      # 59
grep -rn 'ThemeExtension' app/lib --include=*.dart | wc -l                # 0
grep -rnoE 'withValues\(alpha:\s*[0-9.]+' app/lib --include=*.dart | wc -l  # 250（含 core/glass）
```

登记表引用：`docs/decisions/ui-tokens-registry.md` §2 未落地段、§5 `removedTokens`（`glassShadow` → TD-01）。
