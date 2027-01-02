# 决策与坑 · 模拟器集成测试矩阵（夜间 CI，无真机时的第三层）

> 2026-12-23 批次 3 落地；2026-12-25 批次 4 扩成多流程 + 脚本参数化（本文件已同步）。
> 面向**要改模拟器矩阵 / 写 integration_test / 查夜间红的人**。
> 文件：`.github/workflows/android-emulator.yml`（夜间矩阵）、`.github/workflows/emulator-probe.yml`（平台探针）、
> `app/integration_test/helpers.dart`（共用夹具）+ 6 个 `*_test.dart`（`app_smoke_test` / `launch_getting_started_test` /
> `launch_changelog_test` / `salary_flow_test` / `todo_calendar_test` / `supporter_unlock_test`）、`scripts/run-emulator-smoke.sh`。

## 为什么要这一层（与其他守卫的边界）

| 层 | 跑在哪 | 管什么 | 不管什么 |
|---|---|---|---|
| `flutter test`（ci.yml，条数认 `EXPECTED_TESTS`） | flutter_tester 宿主 VM | 业务逻辑 / 界面组件 / 视觉工装 | 真实 Android 运行时、安装启动、插件注册 |
| 原生小组件 JVM 探针（android-jvm-tests.yml） | JVM（Robolectric） | RemoteViews 渲染结构 / API 26–37 兼容 | 完整 App 进程、真模拟器 |
| **本层：模拟器流程（android-emulator.yml）** | GitHub-hosted `ubuntu-latest` + KVM 模拟器 | 装得上、冷启动进主壳、底栏四页切得到；首启/更新弹窗；真实 DB/prefs 下的工资模板向导、待办+日历信息卡、支持者自报解锁 | OEM 桌面/字体/后台限制/GPU 性能、闹钟实响、通知样式、桌面小组件真机表现 |
| 真机 / 云真机（批次 4，见 [device-testing.md](device-testing.md)） | 实体设备 / 云真机 | 上述所有真机行为 | — |

**模拟器 ≠ 真机**：AOSP `default` 镜像没有 OEM 的省电/自启限制、字体缩放实现、桌面启动器行为，也没有 Google Play 服务；
GPU 是 swiftshader 软渲染，帧率不代表真机。它只证明「APK 能装、进程能起、首屏能画、导航不断」。

## 平台探针结论（2026-12-23，emulator-probe.yml）

探针统一起 **API 30 / x86_64（macOS 为 arm64-v8a）/ target default** 一次，看 `/dev/kvm`、WHPX、HVF 线索与耗时。

| runner | 加速线索 | 结果 | 关键数据 | 结论 |
|---|---|---|---|---|
| `ubuntu-latest`（run 51342584543） | `KVM_DEV` 初始 `present-not-rw`（`/dev/kvm` 是 `crw-rw---- root:kvm`、runner 不在 kvm 组、`VIRT_FLAG_LINES=8`、`nproc=4`）；补 udev 规则后 `KVM_DEV_AFTER_RULE=kvm-rw` | **成功**（job 86 秒） | `PROBE_SDK=30`、`PROBE_ABI=x86_64`、`PROBE_RELEASE=11`、guest uptime 24.59s、外层 78s | **夜间矩阵选它** |
| `windows-latest`（run 51342584543） | `WIN_WHXP_FEATURE=Enabled`、`hypervisorlaunchtype=Auto`、`emulator -accel-check` = `WHPX(10.0.26100) is installed and usable.` | **成功**（job 3m18s） | `PROBE_SDK=30`、`PROBE_ABI=x86_64`、guest uptime 95.13s、外层 180s | 可行，但未纳入 nightly |
| `macos-latest`（run 51342584543） | 未取到（steps 为空、日志 BlobNotFound） | **cancelled**（13:21:41→13:36:42，恰好 15m01s） | 原因未定位（疑似 arm64 模拟器卡死 / runner 失联） | 不用；探针 `probe_macos` 默认关 |
| `ubuntu-latest-4-cores`（run 51339394221） | — | job 排队 ≥6 分钟无 runner 接单（被取消） | 本仓账号无 larger runner 配额 | 已从探针移除 |

早期 run 51337718755 的失败教训：**Linux 失败是权限不是无嵌套虚拟化** —— 模拟器报
`x86_64 emulation currently requires hardware acceleration!` 与
`CPU acceleration status: This user doesn't have permissions to use KVM (/dev/kvm)`；
`android-emulator-runner` README 的标准前置就是加 udev 规则把 `/dev/kvm` 放开到 0666：

```bash
echo 'KERNEL=="kvm", GROUP="kvm", MODE="0666", OPTIONS+="static_node=kvm"' | sudo tee /etc/udev/rules.d/99-kvm4all.rules
sudo udevadm control --reload-rules
sudo udevadm trigger --name-match=kvm
```

## 夜间矩阵怎么跑（`.github/workflows/android-emulator.yml`）

- 触发（2026-12-24 批次 1 扩容）：
  - `schedule` 每天 19:00 UTC（03:00 北京时间）—— **只在默认分支生效**；**main 尚无 `android-emulator.yml`（也没有 `android-jvm-tests.yml`），
    夜间 schedule 要等下次正式版（Z=0）合并进 main 才生效**。beta 的覆盖现在靠 push 触发 + 手动 dispatch。
  - `push`（`branches: [beta, main]`，`paths`：本 workflow、`scripts/run-emulator-smoke.sh`、`app/integration_test/**`、
    `app/lib/**`、`app/android/**`、`app/pubspec.yaml`、`app/pubspec.lock`）—— 每次业务代码推送都会触发；**push 事件只跑 API 30 单档**
    （约 6 分钟，省算力），`workflow_dispatch` / `schedule` 跑 26,30,36 全档。这条路径同时让 workflow 在 beta 上被注册
    （GitHub 不会注册「在非默认分支上从未产生过 run」的 workflow，2026-12-23 实测 `ea81735` 在 beta 上 dispatch 曾 404）。
  - `workflow_dispatch` 手动（命令见下），默认 `api_levels=26,30,36`。矩阵表达式按事件分档：
    `(github.event_name == 'push' && '30') || inputs.api_levels || '26,30,36'` —— push 固定 `'30'`；dispatch 用输入值；
    schedule 下 `inputs.api_levels` 为空，回落默认三档。
- 矩阵：`ubuntu-latest`，push 为 `30` 单档，dispatch/schedule 默认 `26,30,36`（26 = minSdk；30 = 探针已验证档；36 = 较新 API，与 targetSdk 同代）。
  镜像 `system-images;android-{26,30,36};default;x86_64` 都已核在 Google sys-img 仓库里；每档一个 job，`fail-fast: false`。
- 流程：checkout → JDK 17 → `sdkmanager` 补 `platforms;android-37.0` / `build-tools;36.0.0`
  → **`sdkmanager --install emulator system-images;android-<API>;default;x86_64`（2027-01-02 起显式预装，3 次重试 + 完整日志 `sdk-install.log`）** → Flutter 3.47.2
  → pub / sqlite3 原生库 / gradle 缓存 → `flutter pub get` → **`python3 ../scripts/prefetch_sqlite3_native.py linux-x64 android-x64`**
  （把 sqlite3 钩子要下载的 `libsqlite3.*` 预取进钩子共享缓存，日志写 `prefetch-sqlite3.log`；见下节 403 修复）
  → **向 CI 工作区的 `app/android/gradle.properties` 追加 `emulatorAbi=x86_64`** → **`flutter build apk --debug --no-pub --target-platform android-x64`**
  （预授权用，输出 `tee` 到 `build-apk.log`；目录在预取前就 `mkdir -p`，构建失败也有日志可上传）
  → udev 放开 `/dev/kvm` → `reactivecircus/android-emulator-runner@v2.38.0`（API 档 / `default` /
  `x86_64` / **`profile: medium_phone`** / boot timeout 420 / `disable-linux-hw-accel: 'false'`）→ 其 `script` 调
  `bash scripts/run-emulator-smoke.sh`（脚本开头即 `mkdir -p "$out"`）→ `if: always()` 上传 artifact。
  `workflow_dispatch` 另有可选输入 `test_files`（空格分隔、相对 `app/`；留空跑全部 `*_test.dart`），
  经 step env `TEST_FILES` 传给脚本，用于手动只复跑某几个流程。
- **AVD 硬件 profile（2026-12-25 补）**：action 的 `profile` 输入拼进 `avdmanager create avd --device '<profile>'`
  （`lib/emulator-manager.js`）；不传时建出默认 320×640 mdpi AVD（≈320dp 宽），`AppLayout.isNarrow`（w < 360）为真，
  日历今日信息卡的待办徽章按设计隐藏（`calendar_screen.dart` 的 `!isNarrow` 分支），`todo_calendar_test`
  永远等不到 `info-card-todo-hint` → 90s 超时（2026-12-25 run 51688322839：6 流程 5 过 1 挂，`screen.png` 实测 320×640；
  非产品回归，真机 1200×2608 上同链路已 PASS）。现固定 `profile: medium_phone`（1080×2400 @420dpi ≈ 411dp 宽，非窄非宽）。
  不用 `pixel_5`：本仓 cmdline-tools 12.0 的 `devices.xml` 只有 `medium_phone` / `small_phone` / `resizable` 等通用 id，
  没有 `pixel_5`；日后若 runner 的 cmdline-tools 变动导致 profile 不被识别，先看日志 `Create AVD` 段的 `avdmanager`
  报错，再用 `avdmanager list device` 里的现有 id 替换。
- 一次 job 的典型耗时：环境 + 镜像下载 + 启动约 3–5 分钟，Gradle 构建（两次：预授权 APK + 集成测试入口 APK，
  第二次增量）+ 装包 + 测试约 6–12 分钟（保守上界）；2026-12-23 实测一轮三档并行 **6 分 33 秒**（run 51360880457，
  单档约 5m42s–6m10s，其中构建 APK 约 2.5 分钟、模拟器启动+测试约 2 分钟、测试本身 5 秒）。
  批次 4 起 6 个文件逐个跑（每个文件独立进程、前面先 `pm clear` + 重新授权 + 重装入口 APK），**实测耗时尚未取得**
  （预期每文件约 20–90s，冷 runner 首文件还要组装集成测试入口 APK）。预算按「预算 ≤ job 时限 − 前置上界」取：
  job `timeout-minutes: 60`；脚本单文件 `FILE_TIMEOUT` 默认 480s（8 分钟）、总预算 `OVERALL_TIMEOUT` 默认 2100s
  （35 分钟，超预算的剩余文件记 SKIP 且整体非零退出）—— 模拟器启动 + 预取 + 构建约 10–12 分钟（冷 runner 上界）
  + 35 分钟 ≈ 47 分钟 < 60 分钟，既给冷 runner 的 6 个文件留够余量、又保证个别挂死不会把 job 耗到硬杀。
  （2026-12-25 审查修复：初版 1500/360 + job 40 偏紧，已放宽为上述取值。）
- **x86_64 原生库开关**：仓库默认只打 `arm64-v8a`（`app/android/app/build.gradle.kts` 的 `ndk.abiFilters` +
  `packaging.jniLibs.excludes` 剔除 `x86_64`）。模拟器是 x86_64，所以 CI 只在本次工作区的 `gradle.properties`
  追加 `emulatorAbi=x86_64`（不提交），`build.gradle.kts` 读到后把 x86_64 加进 `ndk.abiFilters`、不再剔除
  `lib/x86_64/**`。不设时与历史完全一致；`scripts/release.ps1` 从不设它，正式包仍是单 ABI arm64-v8a。
  2026-12-23 本地实跑 `emulatorAbi=x86_64 flutter build apk --debug --target-platform android-x64` 成功，
  APK 内含 `lib/x86_64/{libflutter,libsqlite3,libdartjni,libdatastore_shared_counter}.so`（另有两条插件
  自带的 arm64 `.so` 仍在，模拟器用不到、无害）。
- **API 33+ 权限框与预授权**（不处理会让集成测试挂在超时）：`HomeShell` 首帧后调
  `AlarmService.requestPermissions()` → `flutter_local_notifications` 23.2.0 三个调用：
  - API 33+ `checkSelfPermission(POST_NOTIFICATIONS)` 未授权 → `ActivityCompat.requestPermissions` 弹系统权限框；
  - API 31+ `alarmManager.canScheduleExactAlarms()` 为假 → `startActivityForResult(ACTION_REQUEST_SCHEDULE_EXACT_ALARM)`；
  - API 34+ `notificationManager.canUseFullScreenIntent()` 为假 → `startActivityForResult(ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT)`。
  后两者会拉起系统设置页，把宿主 Activity 压到后台、Flutter 停帧；权限框也会挡住交互。
  所以 `scripts/run-emulator-smoke.sh` 在跑**每个测试文件前**：`adb shell pm clear <pkg>`（清掉上一文件残留的
  sqlite DB、已授权限与 appops）→ 按 SDK 档 `pm grant <pkg> android.permission.POST_NOTIFICATIONS`（≥33）、
  `appops set <pkg> SCHEDULE_EXACT_ALARM allow`（≥31）、`appops set <pkg> USE_FULL_SCREEN_INTENT allow`（≥34）
  → 回读写入该文件的 `grants.txt`；然后 `flutter test integration_test/<file> -d <serial>` 自己再
  `adb install -t -r` 重装集成测试入口的 APK（同包名同签名，按 Android 更新语义保留刚授的运行时权限与 appops）
  再启动。循环前先 `adb install -r -t <app-debug.apk>` 一次（让 `pm clear` / `pm grant` 有包可操作）。
  manifest 同时声明了 `USE_EXACT_ALARM`（33+ 自动授予的精确闹钟权限）。
- **数据隔离记录三类（2026-12-25 改进）**：`flutter test` 收尾会卸载包（logcat `pkg removed`），所以第 2 个文件起
  `pm clear` 面对的是未安装包、系统回 `Failed` —— 这在旧 artifact 里被原样写成 `Failed`，容易误读成数据没清干净。
  脚本实际语义不变（总是先尝试 `pm clear`），只按结果归类写进 `data-isolation.txt` 与日志：
  `Success`（包在、已清）/ `not-installed (pm clear -> Failed; package absent, next flutter test fresh-installs)`
  （包不在，需再 `pm list packages <pkg>` 确认查无此包；下一个 `flutter test` 全新安装，库本来就是空的）/
  `Failed (pm clear -> ...)`（包在但 `pm clear` 失败，保留原始输出，才是真异常）。
- artifact（保留 7 天）：`emulator-smoke-api<API>-run<run_number>/` 下顶层有 `device.txt`（SDK/ABI/型号）、
  `prefetch-sqlite3.log`、`build-apk.log`、`install-apk.txt`、`grants.txt`（所有文件的授权命令与回读状态拼接）、
  `summary.txt`（每文件一行 `STATUS=PASS|FAIL|TIMEOUT|SKIP RC=… FILE=…` + 合计）、`logcat.txt`、`screen.png`、
  `screencap.err`（收尾时的顶层现场，兼容旧路径）；**每个测试文件一个子目录** `emulator-smoke-api<API>-run<n>/<stem>/`
  （`stem` = 文件名去掉 `_test.dart`，如 `app_smoke`、`salary_flow`）：`integration-test.log`
  （`flutter test --reporter expanded` 原文）、`result.txt`、`data-isolation.txt`（数据隔离记录：`Success` /
  `not-installed (...)` / `Failed (...)`，见上）、`grants.txt`；
  失败 / 超时时另落 `logcat.txt`、`screen.png`、`screencap.err`。测试失败也会先落盘再退出；预取/构建步骤失败时
  目录里已有对应 log。
- 脚本 `scripts/run-emulator-smoke.sh` 做的事：设备信息 → 预装 debug APK → 逐个测试文件（`pm clear` → 预授权 →
  `logcat -c` → `timeout $FILE_TIMEOUT flutter test <file> -d <serial> --reporter expanded | tee <fdir>/integration-test.log`
  → 失败落 logcat / 截图 → 写 `result.txt`）→ 顶层收尾抓 logcat / 截图 → 写 `summary.txt` 并打印
  `EMULATOR_SMOKE_API=<n> EXIT=<rc> OUT=... FILES=… PASSED=… FAILED=… SKIPPED=…`；退出码 0 仅当全部文件通过。
  单文件失败 / 超时不影响后续文件继续跑。测试文件选择：命令行位置参数 > 环境变量 `TEST_FILES`（空格或逗号分隔）
  > 默认发现 `app/integration_test/*_test.dart`（按文件名排序，`helpers.dart` 不匹配）。
  本地找不到 `app-debug.apk` 时会先自行 `flutter build apk --debug --no-pub --target-platform android-x64`。

## integration_test 流程清单（`app/integration_test/`，批次 4 扩成 6 文件）

每个 `*_test.dart` 是独立文件 = 独立进程（一次 `flutter test <file>` 只启动一个 App 实例，
**一个文件内不重跑 `app.main()`**）；需要不同 prefs 预置的分支直接分成不同文件。

**共用夹具 `helpers.dart`**（6 个文件都经它启动）：
- `baselinePrefs`：`language=zh`、`onboarded=true`、`lastSeenVersion=appVersion`、
  `lastUpdateCheckDay` 与 `holidayTableCheckedDay` 置为 `appNow()` 的 `yyyyMMdd` 整数 —— 冷启动不弹首启 /
  更新弹窗、也不发检查更新 / 节假日网络请求；各用例再覆写需要的键。
- `launchApp`：先 `SharedPreferences.setMockInitialValues` 再走真实 `app.main()`（真实数据库 / 原生插件）。
  **框架错误必须让用例失败**：`app.main()` 把 `FlutterError.onError` 换成「presentError + 写日志」，
  框架错误不会自己让用例红，且 `flutter_test` 绑定此后收不到错误（未捕获异步错误会退化成
  `_pendingExceptionDetails != null` 二次断言、原始错误被吞）。所以启动前记住绑定原处理器、之后取
  `app.main()` 装的处理器，包一层时**两个都转发**（app：presentError + 日志；绑定：记入
  `_pendingExceptionDetails` 供 `takeException()` / 完整栈报出）；每阶段用 `session.expectNoErrors(tester, stage)`
  断言 `errors` 为空且 `tester.takeException()` 为 null；`addTearDown` 还原绑定处理器。
- `pumpUntil` / `waitFor` / `waitGone` / `pumpFrames`：**不依赖 `pumpAndSettle`**（主壳一直有动画调度下一帧：
  背景光晕 / 圣诞落雪 / 过场，会等到超时）；有界循环 `tester.pump(Duration)` + `appNow()` 截止时间。
- `tapNavPage`：按 `nav-capsule` 四等分坐标点底栏 tab（**不用图标 finder** —— 日历信息卡的待办徽章与
  「待办」tab 是同一颗 `event_note_outlined`）。
- `reveal` / `revealAndTap`：有界把目标滚进可见区（默认在最后一个 `ListView` 上拖，弹层传 `scrollable`），
  已构建但在视口外时用 `ensureVisible`。
- `dismissKeyboard`：integration_test 绑定 `registerTestTextInput => false`，`tester.enterText` 走真实输入通道
  会弹系统输入法；输入后先 `FocusManager.instance.primaryFocus?.unfocus()` 收起再点按钮。

| 文件 | 预置 / 覆盖 | 断言与覆盖 |
|---|---|---|
| `app_smoke_test.dart` | baseline | 冷启动进主壳 `HomeShell` + 日历首屏、默认停第 0 页；底栏四页（闹钟→待办→我的→日历）切换、`nav-highlight` 滑块跟随；全程无框架异常（清单 I5 / C1） |
| `launch_getting_started_test.dart` | `onboarded:false` | 首启弹「开始使用」（`showGettingStartedDialog`，标题 `L10n.gettingStarted` + 「知道了」）→ 点击关闭 → 主壳/日历仍在；`onboarded=true`、`lastSeenVersion=appVersion` 落盘 |
| `launch_changelog_test.dart` | `lastSeenVersion:'0.0.0'` | 更新后弹「版本更新」（`showChangelogDialog`，标题 `L10n.changelog` + 「知道了」）→ 关闭 → 主壳/日历仍在；`lastSeenVersion` 写成 `appVersion` |
| `salary_flow_test.dart` | `supporterUnlocked:true`、`salaryEnabled:true`、`salaryConfig:''` | 日历顶栏「统计」→ 统计页工资入口卡 → 工资页空态 → 向导 3 步（标准月薪 / 基本工资 8000 / 社保个税开关关→开 / 预览应发与到手）→ 保存回工资页且 `salary-gross`、`salary-net` 与预览一致、明细 `salary-gross-row`/`salary-net-row` 在场 → 设置页（模板布局）勾项取消并恢复、展开高级设置 → 保存回工资页 → prefs 配置核对（templateId/basicCents/socialEnabled/taxEnabled） |
| `todo_calendar_test.dart` | baseline | 日历选日（选中块跟随）、点回今天 → 待办页新建「集成测试待办」→ 回日历今日信息卡出现 `info-card-todo-hint` → 回待办页勾选：那一行留在主列表（乐观写）、`GlassCheck.value` 变 true、出现完成提示条 → 再回日历徽章消失（日期全部取 `appNow()` 今天 / 同月另一天，不写死） |
| `supporter_unlock_test.dart` | baseline（未解锁） | 底栏「我的」→ 滚到「请我喝杯奶茶」→ 打赏弹层 → 「我已完成支付」→ 确认弹窗「已完成」→ `supporterUnlocked=true` 落盘并自动进入支持者专属页 → 打开「工资计算」开关（默认关）→ `salaryEnabled=true` 落盘、工资入口行出现（全程离线，不触网络 / GMS / 支付） |

约定：
- 全部预置走 `SharedPreferences.setMockInitialValues`（键名与正式 prefs 一致、**无 `flutter.` 前缀**；
  与 `home_shell.dart` 的 `_maybeShowLaunchDialogs` / `HomeShell._maybeAutoCheckUpdate`、`HolidaySync.refreshIfStale`
  一致），真实 Drift DB 由脚本层 `pm clear` 隔离。
- 只在此处（以及脚本/文档）出现；默认 `flutter test` 不扫描 `app/integration_test/`，`EXPECTED_TESTS` 不变。
- 新文件只需继承这套约定：引入 `helpers.dart`、`launchApp(prefs: …)`、用 `pumpUntil`/`reveal` 等有界 helper，
  文件头注明覆盖的 DEVICE-CHECKLIST 编号。

## 怎么手动跑 / 看哪些信号

Dispatch（REST API 按文件名 + ref；`gh workflow run` 按默认分支解析会 404）：

```bash
gh api repos/Alec-WangLi/DaoBanAssistantPro/actions/workflows/android-emulator.yml/dispatches -f ref=beta
gh api repos/Alec-WangLi/DaoBanAssistantPro/actions/workflows/android-emulator.yml/dispatches -f ref=beta -F 'inputs[api_levels]=30'
```

本地（仓外等价，需要自己起好 x86_64 模拟器并 `adb devices` 可见，且 `app/android/gradle.properties` 已设 `emulatorAbi=x86_64`）：

```bash
API_LEVEL=30 bash scripts/run-emulator-smoke.sh                       # 全部 *_test.dart
API_LEVEL=30 bash scripts/run-emulator-smoke.sh integration_test/app_smoke_test.dart
TEST_FILES="integration_test/salary_flow_test.dart integration_test/todo_calendar_test.dart" API_LEVEL=30 bash scripts/run-emulator-smoke.sh
```

日志里要看：
- udev 步：`ls -l /dev/kvm` 应是 `crw-rw-rw-`；`test -r && test -w` 失败则 job 立刻红（KVM 权限没放开）。
- 模拟器步开头：`CPU architecture: x86_64`、`target: default`、`API level: 26/30/36`；启动失败会看到
  `This user doesn't have permissions to use KVM`（udev 没生效）或 `x86_64 emulation currently requires hardware acceleration!`（`disable-linux-hw-accel` 被改回 auto/true 的征兆）。
- 每个文件：`=== [i/N] integration_test/xxx_test.dart ===`、`pm clear com.daoban.shiftassistantpro -> Success`（首文件；之后文件多为 `-> not-installed (...)`，属预期）、
  `flutter test` 尾行 `+1: All tests passed!`（或具体失败）、`STATUS=PASS|FAIL|TIMEOUT RC=<rc> FILE=...`。
- 收尾：`summary.txt` 逐文件一行 + `FILES=… PASSED=… FAILED=… SKIPPED=… ELAPSED=…s`，最后一行
  `EMULATOR_SMOKE_API=<n> EXIT=<rc> OUT=... FILES=… PASSED=… FAILED=… SKIPPED=…`。
- 失败先看 artifact 里对应子目录的 `integration-test.log`，再看同目录 `logcat.txt` 里的 `FATAL EXCEPTION` /
  插件异常、`screen.png` 看当时画面；若是 `pm clear` 后权限被系统挡住，看同目录 `grants.txt` 的回读状态。

## 已知限制与未验证项

- 本层现在跑 **6 条流程**（冷启动+底栏四页、首启弹窗、更新弹窗、工资模板向导+模板设置保存、待办+日历信息卡联动、
  支持者自报解锁+工资开关）；闹钟真实响铃、通知权限弹窗交互、桌面小组件在真桌面的渲染、排班编辑/按天改班、
  备份导入导出、真实更新下载都不在这里 —— 别把它当端到端全量回归。批次 4 的 6 个流程文件 **首次 CI 实跑**
  （2026-12-25 run 51688322839，API 30 单档）：5 过 1 挂，挂的是 `todo_calendar_test`（默认 AVD 320×640 窄屏 →
  待办徽章按设计隐藏，已用 `profile: medium_phone` 修复，见「AVD 硬件 profile」；非产品回归）。真实输入法 / 键盘动画与
  `dismissKeyboard` 时序、`ensureVisible` 在 BouncingScrollPhysics 上的落位、`flutter test` 的 `adb install -r` 是否保留
  重新授权（`grants.txt` 有回读）、各文件耗时是否落在 `FILE_TIMEOUT`/`OVERALL_TIMEOUT` 内：其中 5 个文件已实跑通过
  （43–59s/文件，总计 379s），`profile: medium_phone` 后的 `todo_calendar_test` 整链路与更高分辨率下的耗时**待 push 重跑确认**。
  `todo_calendar_test` 本身不做窄屏防御（保持不动）：它验证的是标准竖屏手机上的徽章链路，窄屏隐藏是产品设计；
  若要在窄屏 AVD 上跑，应改 workflow 的 profile 而不是改测试。
- **脚本参数化未在模拟器上实跑**：`bash -n`、默认发现顺序、单文件/`TEST_FILES` 选择与 YAML 解析已静态核对；
  本机模拟器实跑待 CI 首次触发（本地无设备）。
- **分支错位**：main 上目前没有 `android-emulator.yml` 与 `android-jvm-tests.yml`（main 只有 ci / visual / android-lint），
  所以 schedule 尚未按点跑过；夜间 schedule 要等下次正式版合并才生效。beta 现在的自动覆盖靠**每次业务 push 触发 API 30 单档**；
  合并进 main 后 push main 也会触发（paths 相同，API 30 单档）。2026-12-24 扩容后的 Actions 实跑尚未验证（本批不 push）。
- 预授权方案依赖「`adb install -r` 更新安装保留运行时权限与 appops」这一 Android 更新语义（`flutter test`
  会自己再 `-r` 重装一次集成测试入口 APK）—— **2026-12-23 首跑验证**：API 36 `+1: All tests passed!`（5s），
  API 30 也过了预装/预授权阶段（失败在 App 自身两处，见下节），API 26 首跑卡在构建期 sqlite3 下载 403（非 App）。
  若后续某档仍被系统 UI 挡住，先看 artifact `grants.txt`（回读状态）与 `logcat.txt`（`GrantPermissionsActivity` /
  `com.android.settings` 是否被拉起），再调整：必要时把默认 `api_levels` 收为 `26,30`、36 改为手动档
  （`-F 'inputs[api_levels]=36'`），不要为绿而删档。
- 首跑（run 51350917029）结果：**API 36 通过**；API 30 暴露两处真实 bug（`ref` after dispose、API 30 调试包
  盲扫 PendingIntent 触发 BinderProxy 断言崩溃），API 26 与 `ci.yml` visual-invariants 同轮撞 sqlite3 钩子
  下载 403 —— 均已在 2026-12-23 修复并本地验证（见下节），三档重跑待主会话 push 后确认。
- Windows runner 的 WHPX 路径已被探针证明可行（180s），但没有 nightly 化（单价/分钟数不划算，且 `android-emulator-runner`
  v2.38.0 本身不支持 win32，需手写 sdkmanager/avdmanager/emulator 启动，见 `emulator-probe.yml` 的 `probe-windows`）。
- macOS runner 探针 cancelled 原因未定位；`emulator-probe.yml` 的 `probe_macos` 默认 false。
- action `script:` 是按行拆成独立 `sh -c` 执行的（`src/script-parser.ts`）：不要把多行逻辑写进 `script:`，一律调仓库脚本。
- 模拟器每次冷启（`-no-snapshot`），不缓存 AVD 快照；首次 nightly 会比后续慢一点（Gradle 缓存预热后稳定）。

## 首跑回传（2026-12-23，run 51350917029）与四项修复

首跑矩阵：**API 36 通过**（`00:05 +1: All tests passed!`）；**API 30 失败**（两处 App 自身问题）；
**API 26 构建阶段失败**（sqlite3 原生库下载 403）；同日 `ci.yml` 的 `visual-invariants` 同为 sqlite3 403。修复如下：

### 1. sqlite3 原生预编译库下载 403（CI 基础设施，非 App）
- 现象：钩子 `PrecompiledFromGithubAssets._fetchFromSource`（`sqlite3-3.9.3/lib/src/hook/compile/description.dart:334`）
  从 `https://github.com/simolus3/sqlite3.dart/releases/download/sqlite3-3.9.3/libsqlite3.<arch>.<os>.so` 下载返回
  `403 Forbidden`；间歇性（同轮 API 30/36 成功，API 26 与 visual-invariants 403）。
- 钩子缓存约定：`<app>/.dart_tool/hooks_runner/shared/sqlite3/build/download-<sha256 前 8 位>/<lib 名>`
  （`libsqlite3.so`）；目标文件存在且 sha256 等于 `lib/src/hook/asset_hashes.dart` 的哈希就直接复用、不联网。
- 修法：新增 `scripts/prefetch_sqlite3_native.py`（读 `app/.dart_tool/package_config.json` 定位 sqlite3 包与版本 /
  哈希；已存在且哈希一致就跳过；否则带 `GITHUB_TOKEN` 直链重试 → 仍失败走 GitHub API release asset 端点兜底 →
  sha256 校验 → 原子落盘）。在 `ci.yml`（`test`、`visual-invariants`）、`visual.yml`（`visual` / `golden` /
  `baseline`）、`android-emulator.yml` 加 sqlite3 原生库缓存（路径
  `app/.dart_tool/hooks_runner/shared/sqlite3`，键 `sqlite3-native-<os>-<pubspec.lock hash>`）与预取步骤；emulator
  预取 `linux-x64` + `android-x64`。不改 `pubspec.yaml` / App 行为，release APK 的 sqlite3 打包不变。
  `android-lint.yml` / `android-jvm-tests.yml` 只跑 `flutter pub get` + `flutter build apk --config-only --debug`
  （Flutter 3.47.2 `gradle.dart` 在 `configOnly` 直接 return，不走原生资产构建），首跑也 success，未加预取。
- 日志兜底：emulator workflow 的预取与 `flutter build apk` 输出都 `tee` 到
  `$RUNNER_TEMP/emulator-smoke-<API>/`（`prefetch-sqlite3.log` / `build-apk.log`），目录在构建前建好；
  `run-emulator-smoke.sh` 开头本来就 `mkdir -p "$out"` —— 构建失败也能上传部分日志 artifact。

### 2. API 30：`Bad state: Cannot use "ref" after the widget was disposed`（生产代码）
- 现场：`integration-test.log` 栈 `_ScheduleScreenState._rescheduleReminders (schedule_screen.dart:580)` ←
  `_advanceRecurring (schedule_screen.dart:93)`；冒烟切页快，`initState` post-frame 的 `_advanceRecurring` 在
  `await repo.advanceRecurringTodos(...)` 期间页面被销毁，回来后再 `ref.read`。
- 修法：`schedule_screen.dart` 的 `_rescheduleReminders` 改收 `AppRepository`（仓库在第一个 `await` 前取好），
  覆盖 `_advanceRecurring` / `_toggleDone` / 删除 / 添加 / 编辑弹窗五处；同类「await 后再碰 ref / invalidate」也
  最小修复：`schedule_management_screen.dart`（`_replanAlarms` 改收 repo；`_deleteSchedule` / `showRemainingPicker` /
  `showSpanEditor` 先捕获 repo）、`recurring_panel.dart`、`recurring_series_editor.dart`、`profile_screen.dart`
  （`_rescheduleAlarms` 改收 repo、`_confirmReset` 捕获 repo/notifier、铃声选择）、`permission_screen.dart`
  （`permissionOpen` 捕获 `ProviderContainer`）、`shift_template_picker_screen.dart`（改名 / 删除捕获 repo 与容器）。
- 护栏：`app/test/recurring_advance_hooks_test.dart` 增「生成器 await 期间页面被销毁：重排照跑，不再碰已失效的
  ref」—— TDD 先红复现同一条 `Bad state`，修后绿，并断言 `reconcileNativeAlarms` 仍被调用。默认套件 1974 → 1975。

### 3. API 30：`AssertionError: Binder ProxyMap has too many entries: 21259`（原生侧）
- 现场：`logcat.txt` 22:09:07 `FATAL EXCEPTION: Thread-6`，`BinderProxy$ProxyMap.set(BinderProxy.java:229)` ←
  `PendingIntent.getBroadcast` ← `MainActivity.nativePendingIntent(MainActivity.kt:1409)` ← `cancelAllNativeAlarms`
  （MainActivity.kt:1000）；`BinderProxy descriptor histogram` 里 `android.content.IIntentSender x21224`。
- 根因：首次启动 `_sweepLegacyOnce` 跑三段盲扫（`0..9599` + `10000..11000` + `99990..100000` = 10612 个 id），
  `cancelAllNotificationAlarms` 与 `cancelAllNativeAlarms` 各用 `FLAG_UPDATE_CURRENT` 查一次 —— 不存在的 id 也会被
  **新建** PendingIntentRecord 并返回 IIntentSender binder 代理，两轮共 21224 枚；AOSP Android 11
  `BinderProxy.ProxyMap.set` 在 `Build.IS_DEBUGGABLE && totalSize >= 20000`（GC 后 uncleared 也 ≥20000）时
  `throw AssertionError`（Android 10/11 有 `CRASH_AT_SIZE`，Android 9 无此检查）。
  **release 不崩**（`Build.IS_DEBUGGABLE` 门闸，不是 release P0），但正式包同样会在首次启动为两万多个不存在的 id
  创建 / 留下系统记录（system_server 打 `Too many PendingIntent created for uid`）；v0.14.23 把 `0..600` 扩成
  `0 until 9600` 后，全新装的 Android 10/11 都会撞上。
- 修法：
  1. 盲扫全部改 `FLAG_NO_CREATE or FLAG_IMMUTABLE`（只查已存在的；查不到返回 null，不建记录、不涨代理表）：
     `MainActivity.existingNativePendingIntent` / `cancelNotificationAlarm`、`AlarmScheduler.cancelTodoReminders`
     （含 `TODO_BASE_ID..+1000` 盲扫兜底）。旧版 v0.5+ 的原生闹钟与 flutter_local_notifications 17.2.4 都用
     `FLAG_IMMUTABLE` 创建；`flags` 属于 `PendingIntentRecord.Key` 身份，`NO_CREATE` 查询命中原记录。
  2. 全新安装直接跳过：`AlarmStore.isFreshInstall(firstInstallTime, lastUpdateTime)` 严格相等（`>0 && ==`）才算
     全新安装；`legacySweepDone` 对全新安装顺手记已扫并返回 true（`AlarmStore.legacySweepDone`），升级上来仍返回
     false 照常扫一次、成功后记标记。严格相等避免把「装完很快升级」误判成全新安装而漏扫旧残留。
  3. 语义不变：升级残留的孤儿 id 仍由 `_sweepLegacyOnce` 清掉；`keepStore` 与「先排后清」不动。
- 护栏：`app/android/app/src/test/kotlin/com/daoban/shiftassistantpro/AlarmLegacySweepTest.kt`（Robolectric，3 条：
  `isFreshInstall` 边界 / 全新安装记已扫不扫 / 升级仍需扫且记标记后不再扫）。

### 4. 冒烟自身：`FlutterError.onError` 包装吞掉绑定处理器
- 现象：未捕获异步错误后集成测试只报 `_pendingExceptionDetails != null: A test overrode FlutterError.onError...`
  （`flutter_test/binding.dart:1912`），原始 StateError 栈只在 logcat 里出现。
- 根因：`app.main()` 把 `FlutterError.onError` 换成自己的（presentError + 写日志），顶掉了 flutter_test 绑定的
  处理器；用例包装又只转发给 app 的处理器 → 绑定 `handleUncaughtError` 收不到错误、`_pendingExceptionDetails`
  仍为 null，触发二次断言。
- 修法：`app.main()` 之前保存 `bindingOnError`、之后保存 `appOnError`；包装层记录后**依次转发给两者**
  （app：presentError + 日志；绑定：记入 `_pendingExceptionDetails`，`takeException()` 可取、原栈完整报出）；
  tearDown 还原 `bindingOnError`。

### 本轮本地验证（2026-12-23）
- `flutter analyze --no-pub` → `No issues found! (ran in 6.6s)`；默认套件 → `+1975: All tests passed!`
  （`ci.yml` `EXPECTED_TESTS` 1974→1975）；`tool/visual` → `+5384 ~9: All tests passed!`。
- `python scripts/standards_check.py` EXIT 0；`python scripts/link_check.py` 断 0 EXIT 0；
  `actionlint -shellcheck= .github/workflows/*.yml` EXIT 0；`bash -n scripts/run-emulator-smoke.sh` OK；
  `scripts/prefetch_sqlite3_native.py` 本地实跑：linux-x64 下载并校验 `0a6585270376…`、重跑命中缓存跳过。
- Android JVM（JDK 21）：`./gradlew :app:testDebugUnitTest --console=plain --max-workers=1` → `BUILD SUCCESSFUL`，
  7 个测试类共 **36 tests / 0 failures / 0 errors**（含新增 `AlarmLegacySweepTest` 3 条）；`:app:lintDebug` →
  `BUILD SUCCESSFUL`（0 error，93 条既有 warning）。（本机 `local.properties` 的 Windows SDK 路径会让 lint 报
  `PropertyEscape`，跑 Gradle 时临时换成转义写法并已逐字节还原，原文件不受影响。）
- 真模拟器复跑（API 26/30/36）与真机未在本地验证：需主会话 push 后 dispatch `android-emulator.yml` 确认。
