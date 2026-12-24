# 决策与坑 · 真机 / 云真机 / 发布验收（2026-12-23 批次 4）

> 面向：要**在手机不在电脑旁时连真机**、**没有真机时找云真机兜底**、或**发版前要过真机验收**的人。
> 配套：[发版前真机验收清单](../release/DEVICE-CHECKLIST.md)、`scripts/device/device-tool.{sh,ps1}`。
> 核实日期：**2026-12-23**（只查公开页，未注册/未登录/未付费）；平台价格与额度会变，注册前以官方控制台为准。
> 本批没有真机可实跑：脚本只做静态检查与无设备分支测试，真机链路按「待实机确认」标注。

## 1. 这一层补什么（四层边界）

| 层 | 跑在哪 | 管什么 | 不管什么 |
|---|---|---|---|
| `flutter test` + 视觉工装 | 宿主 VM | 业务逻辑 / 组件 / 布局不变量 | Android 运行时、OEM |
| 原生 JVM（Robolectric） | JVM | RemoteViews 结构、API 26–37 兼容 | 真实桌面宿主 |
| 模拟器冒烟（[emulator-testing.md](emulator-testing.md)） | CI KVM 模拟器 | 装得上、冷启动、底栏四页 | OEM 省电/权限、闹钟实响、小组件宿主 |
| **本层：真机 / 云真机** | 实体设备 | 升级保数据、权限与后台、锁屏/全屏响铃、重启、桌面小组件、备份恢复、更新通道 | 全量自动化回归（真机仍以人工清单 + adb 取证为主） |

模拟器 ≠ 真机：真机验收的价值在 **HyperOS/MIUI 的后台弹出界面、锁屏显示、桌面小组件宿主、精确闹钟与前台服务、厂商省电/自启动、真实字体与读屏**。这些只有真机（或同 OEM 云真机）能给出结论。

## 2. 推荐梯队（结论先行）

| 梯队 | 方案 | 适用场景 | 成本（2026-12-23 页面） | 个人门槛 | 真机覆盖 | 自动化 | 国内可达性 |
|---|---|---|---|---|---|---|---|
| **首选** | **自有 Redmi/Android 备用机 + 无线 ADB + Tailscale + scrcpy** | 发版前验收、闹钟/小组件/OEM 专项；手机不在身边也能连 | 服务费 0（自备机 + 电费）；Tailscale 档位以官网为准 | 一台 Android 11+ 备用机 + Tailscale 账号 | 你手里的真机，OEM 行为最真实（本项目主力是小米/Redmi） | `adb` 脚本 + 人工操作；scrcpy 仅投屏控制 | 局域网或 Tailscale 直连；**不依赖海外云** |
| 备选 A | [Samsung Remote Test Lab](https://developer.samsung.com/remote-test-lab) | 没有三星机，补 Galaxy / One UI 验证 | 官方页写免费注册；Partner Program 有更长预约 | Samsung 账号（是否实名未核实） | 真 Galaxy（首页列 Z Fold8/Flip8/S26 Ultra/Tab S11；完整列表本次未取到） | 首页未提 API/CI，浏览器手动测试 | 需能访问 Samsung 开发者站；**无小米** |
| 备选 B | [Firebase Test Lab](https://firebase.google.com/docs/test-lab/usage-quotas-pricing) / Android Device Streaming | 海外网络与外币支付可用时的自动化/短时交互 | 物理 **$5/设备小时**、虚拟 **$1/设备小时**（按分钟向上取整）；Spark 每天 15 次（虚 10 + 实 5）；Blaze 含每日物理 30 分钟 + 虚拟 60 分钟；Device Streaming **每月 30 分钟免费**后 $0.15/分钟 | Google/Firebase 项目 + 外币结算 | Google 数据中心真机（Pixel/Galaxy 等；**小米未核实**） | Espresso / UIAutomator / Robo / gcloud CLI | 中国大陆访问 Google 服务需合规网络；官方页未列中国区节点 |
| 备选 C | [腾讯 WeTest](https://wetest.qq.com/product/cloudphone) / [Testin](https://www.testin.cn/business/landing/test_machine.htm) | 国内网络、需要国产机型库存、愿登录/商务询价 | 公开页**未列云真机单价**；WeTest 新用户只有 PerfDog 15 分钟、个人礼包「敬请期待」；Testin 按分钟或套餐 | 注册 + 可能实名/商务咨询 | 真机池；公开页**未点名小米/Redmi**，需登录核对库存 | WeTest 付费用户可 ADB、截图/日志；Testin 支持远程 ADB 与脚本录制 | 国内直连；个人资格与价格需实际咨询 |
| 备选 D | [AWS Device Farm](https://aws.amazon.com/device-farm/pricing/) | 规模化自动化测试 + 远程访问 | **$0.17/设备分钟**；一次性 **1,000 分钟**免费试用；无限套餐 $250/槽位/月 | AWS 账号 + 外币卡 | 以控制台为准；小米未核实 | 支持自动化与远程访问 | 海外区；中国区可用性未核实 |
| 特定用途 | [华为 AppGallery Connect 云调试](https://developer.huawei.com/consumer/cn/doc/app/agc-help-clouddebug-overview) | 只补华为真机验证 | 官方文档页正文由 JS 渲染未抓取；索引摘要称每月有免费额度，**以控制台为准** | 华为开发者账号（实名要求待核实） | 官方索引称华为真机 | 未核实 | 入口可达；不替代小米验证 |
| 可选付费 | [BrowserStack App Live](https://www.browserstack.com/list-of-browsers-and-platforms/app_live) / [TestMu AI](https://www.testmuai.com/pricing/)（原 LambdaTest） | 没有备用机时快速交互真机 | BrowserStack Freelancer $12.50/月（年付）或 $19/月含 100 分钟 Live；TestMu 免费每月 5 次×2 分钟，Real Device Plus Live $49/月，Automation $249/月 | 邮箱注册 + 外币卡 | BrowserStack 设备表含 **Redmi Note 12–15、Xiaomi 15R 等**与 Galaxy；TestMu 点名 Xiaomi（未列 Redmi）与 Galaxy | BrowserStack App Live 含 ADB Shell；自动化另购 | 海外服务，国内网络/支付未实测 |
| **不推荐** | [小米官方云真机](https://dev.mi.com/) | — | — | — | — | — | `dev.mi.com` 首页未见云真机/远程真机入口，未检索到 2026 年官方公告 |
| **不推荐** | [华为云 CloudPhone](https://www.huaweicloud.com/product/cloudphone.html) | 云游戏/RPA，**不是真机** | RX2/RX3 约 ¥11,065/服务器/月起（虚拟 Android 11/14 实例） | 企业采购 | 虚拟云手机，不是实体机 | 面向 RPA/自动化 | 不可替代真机验收 |
| **不推荐**（现阶段） | 自建 [DeviceFarmer/STF](https://github.com/DeviceFarmer/stf) | 将来有多台闲置机的测试农场 | 服务器/USB 集线器/电费 + 长期运维 | Linux/BSD 主机 + RethinkDB | README：Android 2.3.3–15 | REST API / 浏览器 / adb | **Windows 不支持**；约每周人工处理 USB；不自动重置数据、无隔离；单人维护成本高 |

**一句话选择**：本项目先把自己那台 Redmi 备用机做成常开远端真机（首选）；没有手机时用 Samsung RTL 补 Galaxy（免费手动）或 Firebase（海外付费）；国内付费云真机（WeTest/Testin）只在需要特定国产机型库存且能登录确认后考虑；不要把云手机当真实真机。

## 3. 远端真机链路：Redmi 无线 ADB + Tailscale + scrcpy

目标：手机放在家里常开，电脑在公司/外地也能 `adb install`、抓截图/日志、投屏点按，完成发版前验收。

### 3.1 拓扑

```
电脑（Tailscale 100.x）  ←— Tailnet（私有 WireGuard） —→  备用 Redmi（Tailscale 100.x）
        │                                                        │
        └────────── adb over Wi-Fi/Tailnet（TLS 配对）───────────┘
                         scrcpy 通过 adb 投屏/控制
```

### 3.2 首次配置（Android 11+ / Redmi HyperOS 路径以本机为准）

1. **Tailscale**：电脑与手机安装 Tailscale，登录同一 tailnet；确认能互 ping / 看到 100.x 地址。备用机建议不要开 Exit Node。
2. **手机开发者选项**：设置 → 关于手机 → 连点版本号开启开发者选项；进入开发者选项，打开 **USB 调试**、**无线调试**（小米还建议打开 **USB 调试（安全设置）**，否则 scrcpy 可能报 `INJECT_EVENTS`，见 scrcpy README）。需要验收闹钟时，同时在「我的 → 权限」按提示打开小米的 **后台弹出界面** 与 **锁屏显示**。
3. **配对（只需一次）**：手机点「无线调试 → 使用配对码配对设备」，记下界面显示的 IP、端口、配对码。电脑执行：
   ```bash
   adb pair <手机IP或Tailscale IP>:<配对端口>
   # 按提示输入手机上的配对码
   ```
   官方文档要求工作站与设备在同一无线网络，配对一次后保持信任直到在手机上忘记/撤销调试授权；配对端口和连接端口可能不同，配对码一次性且会过期。**Tailscale 组网属于 VPN 虚拟网络，adb 的 mDNS 自动发现不一定跨网段**；如不在同一 LAN，优先用手机的 100.x 地址 + 手机界面/`adb mdns track-services --proto-text` 显示的连接端口执行 `adb connect`，连不上就回到同一 Wi-Fi 或 USB 接一台常开小主机。该组合本批**未实机验证**。
4. **连接**：
   ```bash
   adb connect <手机IP或Tailscale IP>:<连接端口>
   adb devices -l
   ```
   Android 11+ 也可以走旧方式：先用 USB 连一次，`adb tcpip 5555`，拔线后 `adb connect <手机IP>:5555`；**重启手机后失效**，且 5555 没有配对码保护，只许在私有局域网/Tailnet 内使用。
5. **投屏**：
   ```bash
   scrcpy --serial=<手机IP或Tailscale IP>:<端口>
   # 多设备时也可先 export ANDROID_SERIAL=<serial>
   ```
   scrcpy 官方要求从 GitHub Releases 下载；Windows 直接解压运行即可（机器上已有则可跳过）。
6. **用仓库脚本检查**：
   ```bash
   bash scripts/device/device-tool.sh hint
   bash scripts/device/device-tool.sh status
   bash scripts/device/device-tool.sh pull            # 截图（exec-out）+ logcat + 闹钟/包信息 -> work/device-artifacts/
   bash scripts/device/device-tool.sh verify-version --expect 0.15.15
   bash scripts/device/test-device-tool.sh            # fake-adb 自测（无真机可跑）
   ```
   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File scripts\device\device-tool.ps1 status
   powershell -NoProfile -ExecutionPolicy Bypass -File scripts\device\device-tool.ps1 pull
   powershell -NoProfile -ExecutionPolicy Bypass -File scripts\device\device-tool.ps1 verify-version -Expect 0.15.15
   ```
   多设备时加 `--serial <serial>` / `-Serial <serial>`；所有脚本只读设备状态，不卸载、不清数据、不改系统设置。

### 3.3 常开备用机要点（经验清单，非系统承诺）

- **供电**：常插充电器，打开电池保护/充电上限（如 80%），放在通风处，避免长期 100% + 高温鼓包；每周目视/摸温一次。
- **网络**：固定 Wi-Fi、关闭 Wi-Fi 省电/休眠断网；路由器给手机保留 DHCP 固定地址；Tailscale 常驻。
- **省电白名单**：系统设置里把 Tailscale 设为「不受电池优化限制 / 允许后台运行 / 自启动」，关闭省电模式；不同 HyperOS 版本菜单名略有差异。
- **无线调试常开**：保持「无线调试」开启；Android 11+ 可对可信网络勾选「始终允许此网络」。重启/切换 Wi-Fi 后连接端口可能变化，先 `adb devices` / `adb mdns track-services --proto-text` 再重连。
- **屏幕与锁屏**：屏幕超时设短；用简单 PIN 并保持锁屏（不要关闭锁屏）；需要时用 scrcpy `--stay-awake` 仅在插电时保持亮屏。
- **验收专用设置**：把系统字号/深浅色/语言改动记录下来，验收后还原；闹钟音量调高；不要把这台备用机的数据当唯一副本。
- **更新**：系统/应用更新后复核无线调试与 Tailscale 是否仍自启；Tailscale 管理台可关闭该测试设备的密钥过期（按安全需要决定）。

### 3.4 安全注意（必读）

- **不要公网暴露 5555**：`adb tcpip 5555` 无认证；禁止在路由器做端口转发、禁止把 5555 暴露到公网。只在私有局域网或 Tailscale 内使用，优先 Android 11+ 的 TLS 无线调试配对。
- **Tailscale ACL 收紧**：Tailscale 的 ACL 是 deny-by-default，但**策略里没有 `acls` 段时默认 allow all**；请显式写规则，只允许你的电脑（或 tag）访问测试手机的 ADB 端口，其他设备拒绝；测试手机单独放一个 tag/独立 tailnet 更稳。ACL 不管本机防火墙，仍建议关闭不必要服务。
- **配对码/授权**：配对码一次性、会过期，不要截图发人；不再使用在手机「无线调试 → 已配对设备」忘记工作站或撤销调试授权；卖机/退备用机前恢复出厂。
- **数据隐私**：logcat、截图、`.dshbackup` 备份与诊断包可能包含排班、待办、备注等个人信息；只保存在本机 `work/`，对外发 issue 前脱敏。
- **脚本边界**：`device-tool` 不执行 `uninstall`、`pm clear`、`restore` 等破坏性命令，也不在设备侧写文件（截图走 `adb exec-out`，失败会清理半成品并返回非 0）；装包/导入备份前按第 4 节与验收清单先备份。无真机时可跑 `bash scripts/device/test-device-tool.sh`（fake-adb 自测）。
- **主力机禁区**：不要在主力机上装性能测量包（会按 manifest 包名卸载正式包，见 [perf-testing.md](perf-testing.md)）；发版前验收优先备用机，主力机仅在先导出备份后使用。

## 4. 发版前真机验收（2026-12-24 批次 1 分层）

完整可勾选清单见 **[docs/release/DEVICE-CHECKLIST.md](../release/DEVICE-CHECKLIST.md)**，共 48 项，按分层重排：

| 分层 | 项数 | 什么时候做 | 内容 |
|---|---|---|---|
| **每版真机最小集** | 17（手动 7 步 + 脚本/前置/收尾/电脑侧 10） | 每个测试版；正式版也做 | 前置闸门 P0–P5、覆盖升级 I1（含 U1 一眼）、本版改动面 C6、测试闹钟 A1/A2/A3、还原与清理 Z1/Z2、归档 Z3/Z4、发版后 U4；约 20–25 分钟 |
| **正式版 / 低频集** | 10 | 正式版（Z=0）整组过；测试版改动对应面时提前做 | I2 全新安装、I4 单实例、A4 划掉进程、A5 强停/重启、A9 厂商保活、W1 添加三卡、W3 周条/整月交互、B1/B2 备份导出导入、U3 下载安装更新 |
| **条件（改动面）** | 16 | 本版改动碰到对应面才做 | I3、C3、C4、C5、A6、A7、W2、W4、W5、W6、W7、L1、L2、L4、B3、U2；每项在清单里注明了已有自动化覆盖 |
| **已由模拟层接管** | 5 | 不再单独真机点验 | I5 冷启动（模拟器 `app_smoke_test.dart`）、C1 底栏四页（同上 + `status_bar_style_test` + 视觉 `00_home_shell`）、C2 日历（视觉 `01_calendar` + `calendar_*`/`holiday_*`）、A8 跨日/24h（`alarm_plan_test`/`shift_rotation_test`/`schedule_editor_test`）、L3 字号四档（`app_font_size_test` + 视觉 13 档 × 4 字号） |

- 归类原则：**只有确有模拟层测试文件/用例托底的才进「模拟层接管」；拿不准的留在真机集**。全量映射表（编号 ↔ 分层 ↔ 覆盖测试文件）在清单 §5。
- 自动化层边界与 2026-12-25 现状：`flutter test` 2068 条（beta；main 仍是旧基线）+ 视觉三件套 + Robolectric JVM 203 条（API 26/30/31/37 小组件 + 原生闹钟/提醒/巡检/响铃/小组件刷新链 + AlarmLegacySweep，详见 widget.md 批次 3）+ 模拟器 integration_test **6 个流程文件**（`app_smoke` / `launch_getting_started` / `launch_changelog` / `salary_flow` / `todo_calendar` / `supporter_unlock`；API 26/30/36；批次 4 新增的 5 个流程**尚未在 CI 实跑**，待下一次 beta push / 手动 dispatch 验证）。**模拟器矩阵 beta push 扩容**（业务 push 跑 API 30 单档、dispatch/schedule 全档）见 [emulator-testing.md](emulator-testing.md)；main 尚无 `android-emulator.yml` / `android-jvm-tests.yml`，夜间 schedule 要等下次正式版合并才生效。
- 原文覆盖内容备查：前置闸门（设备/包名/版本、备份、权限、日志目录）、安装/升级保留数据、首启与四页、闹钟/通知/全屏 intent/锁屏/后台/划掉进程/重启/厂商权限、桌面三张小组件、语言/深浅/字号/玻璃/触觉、备份导出恢复、检查更新与发版后核对、还原与证据归档。

执行记录建议落 `work/notes/device-testing/run-YYYYMMDD-vX.Y.Z.md`（不入库；正式版可按 `docs/release/vX.Y.Z/` 归档摘要）。操作坑对应 [alarm.md](alarm.md)、[widget.md](widget.md)、[release.md](release.md)、[perf-testing.md](perf-testing.md)。

## 5. 本批未验证项（诚实记录）

- 未连接任何真机：`scripts/device/*` 跑了 `bash -n`、PowerShell 语法解析、自测脚本（fake-adb 覆盖缺值不挂起、精确包段头、pull 成功/失败退出码、`exec-out` 截图字节与 PS connect 退出码）及无设备 `status` 分支；`pull` / `verify-version` 的真机行为待首次连机确认。
- 无线 ADB 经 Tailscale 100.x 地址配对/连接、连接端口在重启后的变化，需在备用 Redmi 上实测；不通则退回同 Wi-Fi 或 USB 小主机方案。
- Samsung RTL 的每日配额/单次时长/实名要求未登录核实；华为 AGC 云调试正文未抓取；WeTest/Testin 的单价与小米/Redmi 库存未登录核实；Firebase/AWS/BrowserStack/TestMu 的中国大陆访问与支付未实测。
- 云平台页面价格/额度随时可能调整；本文只作为 2026-12-23 的决策快照。
