# 发版前真机验收清单（Device Acceptance Checklist）

> 用法：每个候选包复制一份到 `work/notes/device-testing/run-YYYYMMDD-vX.Y.Z.md`（不入库）逐项勾选；
> 正式版前后可按 `docs/release/vX.Y.Z/` 归档摘要与关键证据。
> **2026-12-24 分层重排（「减少真机依赖」批次 1）**：48 项分四类，先跑 [§1 每版最小集](#1-每版真机最小集约-2025-分钟)（手动 7 步 + 脚本核对，约 20–25 分钟）；
> 正式版加跑 [§2 正式版/低频集](#2-正式版--低频集10-项)；本版动到对应面时加跑 [§3 条件（改动面）](#3-条件改动面触发集16-项)；
> [§4 模拟层已接管](#4-已由模拟层接管5-项不再单独真机点验) 的 5 项不再单独真机点验，映射表见 [§5](#5-全量映射表48-项)。
> 配套：[device-testing.md](../decisions/device-testing.md)（远端真机链路 / 云真机选择 / 分层映射）、[emulator-testing.md](../decisions/emulator-testing.md)（模拟器矩阵）、[release.md](../decisions/release.md) §9、
> [alarm.md](../decisions/alarm.md)、[widget.md](../decisions/widget.md)、[perf-testing.md](../decisions/perf-testing.md)、`AGENTS.md`「构建 / 测试 / 发布」。
> 每项都写：**看什么信号 / 通过标准 / 失败怎么处理**。任一项失败：停发、记录编号与原始输出，不要口头放行。
> 标签：`每版` / `正式版` / `条件（改动面）` / `已由模拟层覆盖（测试文件）`。归类原则：**拿不准是否被模拟层覆盖的，一律留在真机集**。

## 验收记录头

- 版本 / build：`0.15.__+___`　APK 路径 / SHA-256：
- APK 签名证书 SHA-256（`apksigner verify --print-certs`）：
- 设备 1：型号 / 系统版本 / 是否主力机 / 是否备用机：
- 基线版本（升级前）：　本轮是否覆盖升级：
- 备份文件路径 + SHA-256：　导出时间 / 来源版本：
- 执行人 / 日期 / 证据目录（`work/device-artifacts/...`）：
- 本轮改动面（勾选触发 §3 的项）：排班 / 按天改班 / 待办 / 闹钟 / 铃声 / 小组件 / i18n / 主题 / 玻璃 / 触觉 / 圣诞 / 备份 / 更新检查 / 其他：

约定命令（Git Bash；PowerShell 用 `scripts/device/device-tool.ps1` 对应子命令）：

```bash
PKG=com.daoban.shiftassistantpro
bash scripts/device/device-tool.sh status
bash scripts/device/device-tool.sh pull
adb -s <serial> shell dumpsys alarm | grep -i "$PKG"
adb -s <serial> logcat -d -v threadtime | grep -E "FATAL EXCEPTION|AndroidRuntime|AlarmRingService|AlarmReceiver|MIUILOG" | tail -80
```

---

## 1. 每版真机最小集（约 20–25 分钟）

> 测试版每版必做；正式版也要做（再追加 §2）。**手动 7 步**：I1（含 U1 一眼）→ C6 → A1 → A2 → A3 → Z1 → Z2；
> 其余是脚本/电脑侧核对。C6 按「本轮改动面」挑点：改动在工资/统计就按 `work/notes/salary-template-device-test.md`（不入库）的 a–f 走；改动在别的功能就点那一条主链路 + 看一眼首屏。

### 1.1 前置闸门（脚本 / 电脑侧，不占机上时间）

- [ ] **P0 设备与包名** `每版`：信号 `device-tool status` / `adb devices -l` / `dumpsys package $PKG`。通过：唯一 serial 已记录、包名 `com.daoban.shiftassistantpro`、当前 `versionName`/`versionCode` 与基线一致。失败：多设备先加 `--serial`；包名不符停止，不装。
- [ ] **P1 APK 与签名** `每版`：信号 `aapt2 dump badging <apk> | grep -E 'package:|versionName|versionCode'` 与 `apksigner verify --print-certs <apk>`。通过：包名/版本正确，证书 SHA-256 = `265d09b2…ce893`（正式签名；覆盖安装必须同签名）。失败：回主 checkout 重构建；不许靠卸载旧包绕过签名冲突。
- [ ] **P4 现场日志** `每版`：信号开始前 `adb logcat -c` + `device-tool pull`。通过：artifact 有 `device.txt` / `package.txt` / `logcat.txt` / `screen.png`。失败：查 adb/Tailscale 连接后再测。
- [ ] **P5 测试包隔离** `每版`：只装正式签名候选包；不在主力机跑 `flutter drive` 或改包名的测量包。通过：设备上只有正式包。失败：按 [perf-testing.md](../decisions/perf-testing.md) 停手并先恢复备份。
- [ ] **P2 备份先于一切** `每版`：信号「我的 → 数据备份 → 导出备份」生成 `.dshbackup`，复制到电脑并记 SHA-256。通过：文件存在、大小 > 0、版本/时间与当前一致。失败：不继续装包或导入；先处理导出失败原因。
- [ ] **P3 权限基线** `每版`（一眼确认，已开过则 30 秒）：信号「我的 → 权限」逐项；小米另开「后台弹出界面」「锁屏显示」，三星查「休眠应用」，一加/OPPO 查「自启动」。通过：通知、精确闹钟、全屏通知、显示悬浮窗、自启动、电池优化均开启，厂商读不到状态的项已人工确认。失败：逐项打开后复测；记录是哪个厂商项。

### 1.2 手动 7 步

- [ ] **I1 覆盖升级保留数据** `每版`（有基线版本时）：信号 `adb install -r <apk>` 或应用内更新后首启。通过：安装 Success；排班、按天改班、待办、模板、自定义闹钟、外观、自选铃声、支持者状态都在；版本号变为新版。失败：**不要卸载**；保留屏幕与 logcat，用备份恢复并按决定处置。
- [ ] **U1 版本显示** `每版`（并入 I1，一眼）：信号 我的 → 关于倒班助手Pro / 关于卡显示版本。通过：与 APK `versionName` 一致（E1）。失败：查 `app_info.dart` / `pubspec.yaml`，不可带病发版。
- [ ] **C6 统计 / 工资** `每版`（支持者功能开启时；按本轮改动面挑点）：信号 统计页切月、导出 CSV；工资设置保存、月视图、计件/请假/加班。通过：数值与排班一致、CSV 可打开、无崩溃。失败：记口径与截图，查 [salary.md](../decisions/salary.md)。自动化：`salary_*_test.dart` + 模拟器 `salary_flow_test.dart`（统计入口→模板向导→出数→模板设置保存，批次 4，待 CI 实跑）。
- [ ] **A1 测试闹钟（前台）** `每版`：信号 闹钟页 →「测试闹钟」（10 秒后响）。通过：全屏响铃页弹出 + 声音/震动 + 通知；时钟 24 小时制；点停止后彻底停止不再响。失败：抓 logcat `AlarmReceiver`/`AlarmRingService`/`AlarmSound` 与「我的 → 关于 → 查看日志」。
- [ ] **A2 退后台弹出** `每版`：信号 按 Home 后在后台排测试闹钟。通过：自动拉起响铃页（小米需「后台弹出界面」已开）。失败：若只响不弹，查 `MIUILOG- Permission Denied Activity`，按 [alarm.md](../decisions/alarm.md) 开权限复测。
- [ ] **A3 锁屏响铃** `每版`：信号 锁屏后排测试闹钟。通过：点亮屏幕、顶掉 keyguard 显示响铃页；停止后回到锁屏，不能直接看到 App 内容（`setShowWhenLocked` 已撤）。失败：查全屏通知权限与 `exitLockScreenMode` 日志。
- [ ] **Z1 最终数据还原** `每版`（收尾；本轮改过用户数据时）：信号 导入开始的备份（P2）；重启后核对排班/待办/模板/闹钟/外观/铃声/支持者状态。通过：回到测试前状态；提醒用户确认。失败：保留备份文件并写明未还原项。
- [ ] **Z2 清理测试痕迹** `每版`（收尾）：信号 删除测试待办/测试闹钟；还原系统字号、语言、主题、字体缩放；撤销不再使用的无线调试配对（手机「已配对设备 → 忘记」）；`adb disconnect`。通过：设备状态与测试前一致。失败：列出残留项并告知用户。

### 1.3 收尾脚本 + 发版后电脑侧

- [ ] **Z3 正式包在位** `每版`（脚本）：信号 `device-tool status` + `dumpsys package $PKG`。通过：`com.daoban.shiftassistantpro` 仍在、版本正确；无测试包残留覆盖。失败：按 [perf-testing.md](../decisions/perf-testing.md) 处理并如实告知用户。
- [ ] **Z4 证据归档** `每版`（脚本）：信号 `device-tool pull` 产物、关键截图、失败 logcat 保存路径。通过：验收记录中可追溯，不凭记忆。失败：不签放行。
- [ ] **U4 发完后核对** `每版`（发版后电脑侧）：信号 `curl` 官网 `https://daoban-shift.pages.dev/latest.json`、`raw.githubusercontent.com/Alec-WangLi/DaoBanAssistantPro/main/latest.json` 与 README 下载行。通过：本次通道版本一致，另一通道未被改坏；官网 APK 可下载。失败：按 `AGENTS.md`「分支与发布」/ release.md 手动补齐。

---

## 2. 正式版 / 低频集（10 项）

> 正式版（`Z = 0`）发版前整组过一遍；测试版只在对应功能有改动时提前做（此时按 §3 的触发条件判断）。

- [ ] **I2 全新安装** `正式版`（必要时，备用机）：信号 卸载后在干净设备安装并首启。通过：首次引导/默认排班可走通进入主壳；无崩溃、无卡死。失败：抓 `FATAL EXCEPTION`、截图、停发。
- [ ] **I4 最近任务单实例** `正式版`：信号 更新后从桌面图标、通知各拉起一次；`adb shell dumpsys activity recents` 查任务数。通过：只有一个倒班助手任务（`singleTask`）。失败：记录 `baseIntent`/`mCallingPackage` 与 [release.md](../decisions/release.md) §4。
- [ ] **A4 划掉进程仍响** `正式版`：信号 最近任务划掉 App（**不是**强行停止），排 1–2 分钟后响的闹钟/自定义闹钟。通过：到点仍响，系统拉起进程。失败：查 `dumpsys alarm` 记录是否被撤、OEM 清理日志。
- [ ] **A5 强行停止 / 重启边界** `正式版`：信号 记录强行停止后不打开 App 不会响（系统语义）；重启手机后**不打开 App** 等待一次已排测试闹钟。通过：`BootReceiver` 自动恢复，`dumpsys alarm` 有记录，到点响。失败：查启动快照/`AlarmWatchdog` 日志（alarm.md v0.13.18/22 条）。
- [ ] **A9 厂商保活复测** `正式版`（换机 / 系统升级 / 首次配置时必做）：信号 权限页状态 + 后台/锁屏/重启三项复测。通过：本机型专属权限已开且复测生效；读不到状态的项在记录中写明人工确认结果。失败：记录机型/系统版本与缺失权限，更新权限指引。
- [ ] **W1 添加三张卡** `正式版`：信号 长按桌面 → 小组件（小米在「支持小部件的应用 → 安卓小部件」）；添加本周 4×1、今日 4×4、整月 4×5。通过：picker 短名/描述/彩色示意图正确；三张都能加；**没有**旧 4×2「工资 / 工时」。失败：`am force-stop com.miui.home` 重启桌面再试，记录桌面 ROM/版本。
- [ ] **W3 周条与整月交互** `正式版`：信号 周条七列/今日高亮；整月标题、‹ ›、今天、42 格、相邻月淡显、周末淡一档、法定节假日红字；点卡片、翻月、点今天。通过：跳转日期正确、每张卡各自翻月互不串、不误触。失败：查 widget.md 的 requestCode 池/翻月广播池与 `filterEquals`。
- [ ] **B1 导出备份** `正式版`（改动备份/数据层时同时进 §3）：信号 我的 → 数据备份 → 导出备份。通过：生成 `.dshbackup`、提示「备份已保存」、文件可被电脑读取；记录大小/SHA-256。失败：查存储空间/文件选择器返回，不跳过导入测试。
- [ ] **B2 导入恢复** `正式版`（改动备份/数据层时同时进 §3）：信号 先改动数据（加待办、改班、换主题、设定自定义铃声），再导入 B1 文件。通过：确认弹窗显示来源版本/导出时间；确认后提示导入完成，重启一次生效；排班/待办/模板/自定义闹钟/外观/铃声/支持者状态恢复；**不弹版本更新日志**；闹钟按新库重排（`dumpsys alarm`）。失败：查 `pending_restore`/`.bak` 与 backup_service 日志，按 [data.md](../decisions/data.md) 排查。
- [ ] **U3 下载安装更新** `正式版`（线上有可更新版时）：信号 下载 → 系统安装器 → 打开。通过：安装后数据保留、版本号正确、最近任务仍单实例。失败：查签名一致性与下载 URL。

---

## 3. 条件（改动面）触发集（16 项）

> 本版改动碰到括号里的面才做；没碰就不跑。每项都注明了已有的自动化覆盖——自动化绿了不等于真机这一步可以永远不做，只要碰了对应面就按信号做一次。

- [ ] **I3 签名冲突边界** `条件（改动签名/构建环境）`：信号 若出现 `INSTALL_FAILED_UPDATE_INCOMPATIBLE` / `Couldn't install (-7)`。通过：不出现（正确修法是换正确签名 APK，不是卸载）。失败：停，检查是否在 worktree 构建或证书不对。自动化：P1 电脑侧签名校验 + `scripts/release.ps1` 签名 SHA-256 硬闸。
- [ ] **C3 排班编辑与闹钟重排** `条件（改动排班/闹钟重排）`：信号 我的 → 排班管理：新建/编辑班次时间、周期、保存；日历改班 → 调整班次 → 恢复轮转（**备注保留**）；`dumpsys alarm` 查本包闹钟。通过：日历立刻变化、系统旧闹钟被替换/重排，恢复轮转只撤班次不清备注。失败：查 `reconcileNativeAlarms` / [alarm.md](../decisions/alarm.md)（改「今天归哪套」必重排）。自动化：`schedule_management_test` / `schedule_editor_test` / `alarm_plan_test` / `alarm_reschedule_budget_test`（页面级钉 `reconcileNativeAlarms`；真机 `dumpsys alarm` 尚未进模拟器）。
- [ ] **C4 按天改班 / 请假 / 叠加排班** `条件（改动按天改班/请假/叠加）`：信号 某天改为休班、整日请假、给主排班叠加附加排班，检查闹钟页各轨开关与「下一次响铃」。通过：按轨抑制互不串轨；叠加日只显主班次 +「另 N 班」；不产生已抑制的“下一次响铃”。失败：按 alarm.md 按轨覆盖表与 leaveMinutes 排查。自动化：`alarm_leave_suppression_test` / `overlay_alarm_test` / `overlay_management_test` / `overlay_schedule_test`。
- [ ] **C5 待办** `条件（改动待办/重复待办）`：信号 新增、编辑、勾选/取消、删除、重复待办系列编辑、归档；重启后回看。通过：勾选/取消那一行不先消失再回来；数据持久化；系列编辑可进可改不崩（`live.last`）。失败：查 [todo.md](../decisions/todo.md)。自动化：`recurring_todo_test` / `recurring_repository_test` / `recurring_uncheck_test` / `recurring_unlink_test` / `recurring_dialog_test` / `todo_dialog_test` / `todo_archive_test`；模拟器 `app/integration_test/todo_calendar_test.dart`（新增/勾选不跳走 + 日历信息卡徽章联动，批次 4，待 CI 实跑）；「重启后回看」未自动化。
- [ ] **A6 自定义闹钟** `条件（改动自定义闹钟）`：信号 一次性/每天/每周/按班次规则各建一条，等到点；贪睡「再睡一会」；点通知进入响铃页。通过：响铃/贪睡/停止正常；一次性响后自动删除；通知进入的响铃页带标题/说明。失败：查 repeatType 3、通知 Intent extra 与 `upcomingFireTimes`。自动化：`custom_alarm_rule_test` / `custom_alarm_dialog_test` / `recurring_alarm_plan_test`（规则与弹窗；真机到点响铃仍归 A1–A5）。
- [ ] **A7 铃声与渐响** `条件（改动铃声/渐响）`：信号 依次选内置、系统铃声（应复制为 `file://`）、从文件选择、仅震动、自定义文件；开/关渐响；试听。通过：到点出声/仅震动符合预期；日志无意外“回落到内置铃声”；`ringtoneUri` 只允许无键 / `vibrateOnly` / `file://`。失败：查 `ringtone pick:` 与 `AlarmSound` 日志，按 alarm.md 排查。自动化：`ringtone_pick_result_test` / `ringtone_vibrate_only_test` / `alarm_fade_in_test`（规则；OEM 铃声提供方/真实出声要真机）。
- [ ] **W2 今日卡内容** `条件（改动小组件/快照）`：信号 日期、今天徽章、待办徽章、农历、主班次、时间、用户备注、其他班组、本月班次、工作块（状态/倒计时、本月工时、发薪/预计工资）。通过：4×4 默认字号下关键行完整可见、不裁切；多轨时显示主班次 +「另 N 班」。失败：截图 + logcat 里 `WidgetRenderer ... card=... s=...` 行。自动化（JVM）：`WidgetJvmGuardTest`（今日卡 290 + 夜班 70 矩阵）、`WidgetJvmSdkCompatTest`（API 26/30/31/37 × 5）、`widget_font_scale_guard_test`。
- [ ] **W4 数据刷新** `条件（改动小组件推送/刷新）`：信号 改排班/按天改班/待办/用户备注/外观设置，等桌面刷新；打开一次 App 再推；跨天/班次边界（记录验证方式）。通过：三卡更新无重影（`removeAllViews`）；跨天不显示过期农历/待办数。失败：`device-tool pull` 取 logcat 与 `dumpsys appwidget`，核对 `WidgetService.push` 触发。自动化：`widget_snapshot_test` / `widget_push_dedup_test` / `widget_push_retry_test` / `widget_today_card_staleness_test`（真实宿主刷新时序未自动化）。
- [ ] **W5 深浅 / 字号 / 中英** `条件（改动小组件样式/字阶/主题）`：信号 切浅/深色、系统字号 0.85/1.0/1.3/2.0、中/英。通过：卡片按受控缩放重渲染、不截断不越界；若宿主不主动刷新，记录下一个触发点（打开 App/跨天/重加卡）后是否恢复。失败：对照 [widget.md](../decisions/widget.md) 批次 3/5 待复核项并截图。自动化（JVM）：`WidgetJvmGuardTest`（宽 × 字号 × 中英 × 高度）、`WidgetJvmSdkCompatTest`、`widget_theme_follow_test`；宿主是否主动刷新要真机。
- [ ] **W6 改布局/资源后的重载** `条件（改动 widget 外层布局/资源）`：信号 若本版改过 widget 外层布局（padding/结构/层级）或资源色：先 `am force-stop com.miui.home` 或删卡重加。通过：新布局/新颜色出现（不把宿主缓存误判成没生效）。失败：先 `aapt2 dump xmltree` 确认编进 APK，再查 widget.md「inflate 一次」。
- [ ] **W7 旧实例兼容** `条件（改动 widget 布局/尺寸/删卡）`：信号 从旧版升级后看桌面上原卡片（若本版改过布局/尺寸/删除卡）。通过：旧卡仍能正常显示或按预期需删卡重加，更新说明已写明。失败：记录旧实例是否失效与提示是否清楚。
- [ ] **L1 中英切换** `条件（改动 i18n/文案）`：信号 我的 → 外观设置 → 语言 中文 / English；关键页 + 弹窗 + 小组件。通过：无截断、无漏译、日期/农历/单位正确。失败：记录页面与截图（L10n / D12）。自动化：`i18n_guard_test` / `l10n_dateformat_cache_test` / `calendar_cell_tag_l10n_test` + 视觉工装中英两档。
- [ ] **L2 深浅与主色调** `条件（改动主题/玻璃/主色调）`：信号 主题模式跟随系统/浅/深；主色调切到最坏档（teal/橙/粉等）。通过：文字对比可读；返回后状态栏图标恢复；液态玻璃两档观感一致。失败：查 [ui-rules.md](../decisions/ui-rules.md) 与 D1–D4/D11。自动化：`glass_tier_test` / `glass_segment_ink_test` / `status_bar_style_test` + 视觉工装深色 5 屏；真机状态栏图标恢复仍要肉眼确认。
- [ ] **L4 材质 / 触觉 / 圣诞外观** `条件（改动玻璃/触觉/圣诞外观）`：信号 液态玻璃开/关、触觉开关、支持者圣诞外观（过季提示可关）。通过：切换不崩、关后回标准档、圣诞开/关无残留节点。失败：截图 + 查圣诞条（[ui-rules.md](../decisions/ui-rules.md)）。自动化：`liquid_scope_guard_test` / `glass_tier_test` / `haptics_guard_test` / `haptics_commit_points_test` / `christmas_*_test`（真实振动与着色器观感要真机）。
- [ ] **B3 非法 / 过新备份** `条件（改动备份）`：信号 选错文件或更高版本备份。通过：提示「这不是有效的备份文件」/「备份来自更新版本的 App」，现有数据不受影响。失败：截图 + 日志。自动化：`backup_format_test` / `backup_service_test` / `backup_io_temp_test`。
- [ ] **U2 检查更新** `条件（改动更新检查/发布通道）`：信号 我的 → 检查更新；正常网络 + 断网/受限网络各一次。通过：正式版/测试版双通道正确展示（仅比当前新才给下载）；失败时出三通道失败弹窗文案；不卡死、不叠弹窗。失败：抓日志，按 [release.md](../decisions/release.md) §4 查三通道。自动化：`update_checker_test`（注入 fetch 验证回退顺序；真实网络/官网回读归 U4）。

---

## 4. 已由模拟层接管（5 项，不再单独真机点验）

> 保留原条目原文与编号备查；每个版本由 CI（`flutter test` / 视觉工装 / 模拟器矩阵）自动守门。**若模拟层红或本版改动正好落在这几条的核心实现，仍按 §3 条件集思路用真机看一眼。**

- [x] ~~**I5 冷启动稳定**~~ `已由模拟层覆盖`：信号 冷启动至主壳；`adb logcat -d | grep -E 'FATAL EXCEPTION|AndroidRuntime'`。通过：无本包崩溃，数秒内可交互。失败：提交 logcat + 截图，停发。
  - 覆盖：`.github/workflows/android-emulator.yml`（API 26/30/36 真模拟器冷启动 `main()`）+ `app/integration_test/app_smoke_test.dart`「冷启动进主壳，底栏四页都能切到」（真实 DB/prefs/插件，框架错误为空）+ `app/test/home_shell_nav_test.dart`。注：模拟器跑 debug x86_64；release 包冷启动由正式版 I1/I2 兜底。
- [x] ~~**C1 底栏四页**~~ `已由模拟层覆盖`：信号 日历 ↔ 闹钟 ↔ 待办 ↔ 我的 连续切换与滑动，反复返回。通过：无白屏/闪烁/错位；状态栏图标与文字颜色正确（`statusBarStyleFor`）；返回后状态正常。失败：截图 + logcat，按 ui-rules 排查。
  - 覆盖：`app/integration_test/app_smoke_test.dart`（模拟器上按坐标切换四页并断言高亮滑块跟随）+ `todo_calendar_test.dart`（选日与今日信息卡待办徽章随待办出现/消失）+ `app/test/status_bar_style_test.dart` + 视觉工装 `tool/visual/visual_invariant_test.dart`（`00_home_shell` 核心屏，13 档 × 4 字号 × 中英）。注：真机状态栏图标恢复观感在 §3 L2 里看一眼。
- [x] ~~**C2 日历**~~ `已由模拟层覆盖`：信号 今天、农历/节气/法定节假日、跨月滑动、今日信息卡、日期格与班次胶囊。通过：今日高亮正确、信息卡与班次对齐、无文字截断。失败：记机型/字号/主题，对照 D12/D13 与视觉矩阵。
  - 覆盖：视觉工装 `visual_invariant_test.dart`（`01_calendar`）+ `text_fit_guard_test.dart`（全屏 29 档）+ `app/test/calendar_day_cell_test.dart` / `calendar_info_card_test.dart` / `calendar_grid_layout_test.dart` / `calendar_header_fit_test.dart` / `calendar_lane_view_test.dart` / `calendar_month_stats_test.dart` / `holiday_table_test.dart` / `holiday_cn_test.dart` / `statutory_holiday_test.dart` / `shift_rotation_test.dart`。
- [x] ~~**A8 跨日落点与 24 小时制**~~ `已由模拟层覆盖`：信号 跨午夜班次配上班前/班中/下班后钟点；看闹钟列表与日历信息卡标记。通过：显示 24h（含 24:00 口径），前一天/次日标记正确；改班后旧时刻不再响。失败：按 `alarmDayAnchor` 与 alarm.md 复算。
  - 覆盖：`app/test/alarm_plan_test.dart` / `alarm_ringing_clock_test.dart` / `shift_rotation_test.dart` / `schedule_editor_test.dart`（「中班（16:00–24:00）：显示 24:00，滚轮停在 00 且确认后仍是 1440」）/ `tool/visual/visual_invariant_test.dart`（`06_alarm` / `01_calendar`）。
- [x] ~~**L3 字号四档**~~ `已由模拟层覆盖`：信号 外观设置字号 小/标准/大/特大 + 系统字号放大。通过：App 自管字号不被系统 textScaler 破坏；无截断/溢出（D12/D13）。失败：记页面/字号/语言，按降级规则修。
  - 覆盖：`app/test/app_font_size_test.dart`（档位 / 根部 / 系统 2.0）+ 视觉工装 `visual_invariant_test.dart`（13 档 × 4 字号 × 中英）+ `text_fit_guard_test.dart`（全屏 29 档组合）。注：OEM 字体观感仍由 A9 / W5 覆盖。

---

## 5. 全量映射表（48 项）

| 编号 | 分层 | 模拟层覆盖 / 触发条件 |
|---|---|---|
| P0 | 每版·脚本 | — |
| P1 | 每版·脚本 | —（签名硬闸亦在 `scripts/release.ps1`） |
| P2 | 每版·前置 | — |
| P3 | 每版·前置 | — |
| P4 | 每版·脚本 | — |
| P5 | 每版·脚本 | — |
| I1 | 每版·手动 | — |
| U1 | 每版·手动（并入 I1） | `app/test/app_info_test.dart`（版本常量一致性） |
| C6 | 每版·手动（改动面） | 工资/统计：`salary_*_test.dart` 17 文件 224 条 + 视觉 `123/124` 等 + 模拟器 `salary_flow_test.dart`（待 CI 实跑） |
| A1 | 每版·手动 | — |
| A2 | 每版·手动 | — |
| A3 | 每版·手动 | — |
| Z1 | 每版·收尾 | — |
| Z2 | 每版·收尾 | — |
| Z3 | 每版·脚本 | — |
| Z4 | 每版·脚本 | — |
| U4 | 每版·电脑侧 | `app/test/site_copy_test.dart`（版本号一致）+ 发版后 curl 自守 |
| I2 | 正式版 | — |
| I4 | 正式版 | —（模拟器 `dumpsys recents` 断言待批次 4） |
| A4 | 正式版 | — |
| A5 | 正式版 | — |
| A9 | 正式版 | — |
| W1 | 正式版 | `widget_fixed_cards_guard_test` / `widget_preview_guard_test` / `widget_work_card_guard_test`（结构；launcher 添加仍真机） |
| W3 | 正式版 | JVM 渲染结构由 `WidgetJvmGuardTest` / `WidgetJvmSdkCompatTest` 覆盖；点击/翻月 PendingIntent 真机 |
| B1 | 正式版（改动备份时进 §3） | `backup_format_test` / `backup_io_temp_test`（SAF/分享面板真机） |
| B2 | 正式版（改动备份时进 §3） | `backup_service_test` + `migration_v*_test.dart`（真实导入+闹钟重排真机） |
| U3 | 正式版 | — |
| I3 | 条件·签名/构建环境 | P1 + `scripts/release.ps1` 签名闸 |
| C3 | 条件·排班/闹钟重排 | `schedule_management_test` / `schedule_editor_test` / `alarm_plan_test` / `alarm_reschedule_budget_test` |
| C4 | 条件·按天改班/请假/叠加 | `alarm_leave_suppression_test` / `overlay_alarm_test` / `overlay_management_test` / `overlay_schedule_test` |
| C5 | 条件·待办/重复待办 | `recurring_todo_test` / `recurring_repository_test` / `recurring_uncheck_test` / `recurring_unlink_test` / `recurring_dialog_test` / `todo_dialog_test` / `todo_archive_test` + 模拟器 `todo_calendar_test.dart`（待 CI 实跑） |
| A6 | 条件·自定义闹钟 | `custom_alarm_rule_test` / `custom_alarm_dialog_test` / `recurring_alarm_plan_test` |
| A7 | 条件·铃声/渐响 | `ringtone_pick_result_test` / `ringtone_vibrate_only_test` / `alarm_fade_in_test` |
| W2 | 条件·小组件/快照 | JVM `WidgetJvmGuardTest` / `WidgetJvmSdkCompatTest` / `widget_font_scale_guard_test` |
| W4 | 条件·小组件推送/刷新 | `widget_snapshot_test` / `widget_push_dedup_test` / `widget_push_retry_test` / `widget_today_card_staleness_test` |
| W5 | 条件·小组件样式/字阶/主题 | JVM `WidgetJvmGuardTest` / `WidgetJvmSdkCompatTest` / `widget_theme_follow_test` |
| W6 | 条件·widget 外层布局/资源 | `widget_layout_whitelist_test`（白名单；宿主 inflate 一次真机） |
| W7 | 条件·widget 布局/尺寸/删卡 | — |
| L1 | 条件·i18n/文案 | `i18n_guard_test` / `l10n_dateformat_cache_test` / `calendar_cell_tag_l10n_test` + 视觉中英 |
| L2 | 条件·主题/玻璃/主色调 | `glass_tier_test` / `glass_segment_ink_test` / `status_bar_style_test` + 视觉深色 5 屏 |
| L4 | 条件·玻璃/触觉/圣诞外观 | `liquid_scope_guard_test` / `glass_tier_test` / `haptics_guard_test` / `haptics_commit_points_test` / `christmas_*_test` |
| B3 | 条件·备份 | `backup_format_test` / `backup_service_test` / `backup_io_temp_test` |
| U2 | 条件·更新检查/发布通道 | `update_checker_test` |
| I5 | 模拟层接管 | `app/integration_test/app_smoke_test.dart` + `android-emulator.yml`（API 26/30/36）+ `home_shell_nav_test` |
| C1 | 模拟层接管 | `app_smoke_test.dart` + `status_bar_style_test` + `visual_invariant_test`（`00_home_shell`） |
| C2 | 模拟层接管 | `visual_invariant_test`（`01_calendar`）+ `text_fit_guard_test` + `calendar_*` / `holiday_*` / `statutory_holiday_test` / `shift_rotation_test` |
| A8 | 模拟层接管 | `alarm_plan_test` / `alarm_ringing_clock_test` / `shift_rotation_test` / `schedule_editor_test` + 视觉 `06_alarm` / `01_calendar` |
| L3 | 模拟层接管 | `app_font_size_test` + `visual_invariant_test`（13 档 × 4 字号）+ `text_fit_guard_test` |

统计：每版 17 项（手动 7 步 + 其余 10 项：前置/脚本/收尾/电脑侧与并入 I1 的 U1）、正式版/低频 10 项、条件 16 项、模拟层接管 5 项，合计 48 项。

---

## 放行结论

- [ ] 每版最小集（§1）全部通过 + 本版改动面（§3）通过；正式版另加 §2 全部通过 → 可发（或可进入发版下一步）
- [ ] 有阻断项，停发：编号 / 现象 / 处理：
- [ ] 有未验项，已由用户拍板带进本版（记录原话）：

签名 / 日期：

---

> 说明：`scripts/device/device-tool.*` 提供状态检查、无线连接提示、备份提醒、截图（`adb exec-out`，不写设备文件）/logcat 抓取与版本核对，**不执行卸载、清数据或恢复**；无真机时可跑 `bash scripts/device/test-device-tool.sh` 自测。
> 本清单与脚本在 2026-12-23 批次 4 落地时**未在真机上实跑**（仅静态检查 + fake-adb 自测）；第一次真机执行后请把实际偏差回写本文件。
> 2026-12-24 批次 1 分层重排：48 项全部按「模拟层真实已有的测试文件/用例」逐条核对后才归入 §4；模拟器矩阵 2026-12-24 扩容后，beta 每次业务 push 跑 API 30 单档，`workflow_dispatch` / schedule 跑 26,30,36 全档（main 尚无 workflow 文件，schedule 待下次正式版合并生效）。
> 2026-12-25 批次 4：integration_test 从 1 个文件扩成 6 个流程（首启/更新弹窗、工资向导、待办+日历信息卡、支持者解锁），只给 C2/C5/C6 的「自动化」列补了模拟器覆盖注记，**分层未改**（新流程尚未在 CI 实跑，拿不准是否被覆盖的继续留在真机集）。
