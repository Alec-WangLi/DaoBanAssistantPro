# 决策与坑 · 模拟器集成测试矩阵（夜间 CI，无真机时的第三层）

> 2026-12-23 批次 3 落地。面向**要改模拟器矩阵 / 写 integration_test / 查夜间红的人**。
> 文件：`.github/workflows/android-emulator.yml`（夜间矩阵）、`.github/workflows/emulator-probe.yml`（平台探针）、
> `app/integration_test/app_smoke_test.dart`、`scripts/run-emulator-smoke.sh`。

## 为什么要这一层（与其他守卫的边界）

| 层 | 跑在哪 | 管什么 | 不管什么 |
|---|---|---|---|
| `flutter test`（ci.yml，条数认 `EXPECTED_TESTS`） | flutter_tester 宿主 VM | 业务逻辑 / 界面组件 / 视觉工装 | 真实 Android 运行时、安装启动、插件注册 |
| 原生小组件 JVM 探针（android-jvm-tests.yml） | JVM（Robolectric） | RemoteViews 渲染结构 / API 26–37 兼容 | 完整 App 进程、真模拟器 |
| **本层：模拟器冒烟（android-emulator.yml）** | GitHub-hosted `ubuntu-latest` + KVM 模拟器 | 装得上、冷启动进主壳、底栏四页切得到 | OEM 桌面/字体/后台限制/GPU 性能、闹钟实响、通知样式、桌面小组件真机表现 |
| 真机 / 云真机（批次 4，未做） | 实体设备 | 上述所有真机行为 | — |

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

- 触发：
  - `schedule` 每天 19:00 UTC（03:00 北京时间）—— **只在默认分支 `main` 生效**，beta 上不会按点跑。
  - `push`（`branches: [beta, main]`，`paths` 仅 `.github/workflows/android-emulator.yml`、`scripts/run-emulator-smoke.sh`、
    `app/integration_test/**`）—— GitHub 不会注册「在非默认分支上从未产生过 run」的 workflow（REST dispatch
    会 404、`gh run list` 找不到；2026-12-23 实测 `ea81735` 在 beta 上就是 404）；这条路径既在模拟器基础设施改动时
    立刻验证，也让 workflow 在 beta 上被注册，之后才能按文件名 dispatch。业务代码提交不匹配 `paths`，不会触发。
  - `workflow_dispatch` 手动（命令见下），默认 `api_levels=26,30,36`。push/schedule 下 `inputs.api_levels` 为空，
    矩阵表达式 `inputs.api_levels || '26,30,36'` 回落到默认三档。
- 矩阵：`ubuntu-latest`，`api-level` 取 `26,30,36`（26 = minSdk；30 = 探针已验证档；36 = 较新 API，与 targetSdk 同代）。
  镜像 `system-images;android-{26,30,36};default;x86_64` 都已核在 Google sys-img 仓库里；每档一个 job，`fail-fast: false`。
- 流程：checkout → JDK 17 → `sdkmanager` 补 `platforms;android-37.0` / `build-tools;36.0.0` → Flutter 3.47.2
  → pub / gradle 缓存 → `flutter pub get` → **向 CI 工作区的 `app/android/gradle.properties` 追加
  `emulatorAbi=x86_64`** → **`flutter build apk --debug --no-pub --target-platform android-x64`**（预授权用，见下）
  → udev 放开 `/dev/kvm` → `reactivecircus/android-emulator-runner@v2.38.0`（API 档 / `default` /
  `x86_64` / boot timeout 420 / `disable-linux-hw-accel: 'false'`）→ 其 `script` 调
  `bash scripts/run-emulator-smoke.sh` → `if: always()` 上传 artifact。
- 一次 job 的典型耗时：环境 + 镜像下载 + 启动约 3–5 分钟，Gradle 构建（两次：预授权 APK + 集成测试入口 APK，
  第二次增量）+ 装包 + 测试约 6–12 分钟；job `timeout-minutes: 40`，脚本里 `flutter test` 另有 `timeout 900`。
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
  所以 `scripts/run-emulator-smoke.sh` 在跑测试前：`adb install -r -t <app-debug.apk>` →
  按 SDK 档 `pm grant <pkg> android.permission.POST_NOTIFICATIONS`（≥33）、
  `appops set <pkg> SCHEDULE_EXACT_ALARM allow`（≥31）、`appops set <pkg> USE_FULL_SCREEN_INTENT allow`（≥34）
  → 回读写入 `grants.txt`；然后 `flutter test integration_test/...` 自己再 `adb install -t -r` 重装集成测试入口的
  APK（同包名同签名，按 Android 更新语义保留已授运行时权限与 appops）再启动。manifest 同时声明了
  `USE_EXACT_ALARM`（33+ 自动授予的精确闹钟权限）。
- artifact（保留 7 天）：`emulator-smoke-api<API>-run<run_number>/` 下有 `device.txt`（SDK/ABI/型号）、
  `install-apk.txt`、`grants.txt`（授权命令与回读状态）、`integration-test.log`（`flutter test --reporter expanded` 原文）、
  `logcat.txt`、`screen.png`、`screencap.err`（截图命令 stderr 单独落盘）。测试失败也会先落盘再退出。
- 脚本 `scripts/run-emulator-smoke.sh` 做的事：设备信息 → 预装+预授权 → `logcat -c` →
  `timeout 900 flutter test integration_test/app_smoke_test.dart -d <serial> --reporter expanded | tee integration-test.log`
  （退出码即脚本退出码）→ 收尾写 `logcat -d` 与 `screencap`；本地找不到 `app-debug.apk` 时会先自行
  `flutter build apk --debug --no-pub --target-platform android-x64`。

## integration_test 冒烟的范围（`app/integration_test/app_smoke_test.dart`）

- 走**真实 `main()`**（真实数据库 / SharedPreferences / 原生插件），不 mock 插件；只在启动前用
  `SharedPreferences.setMockInitialValues` 预置 `language=zh`、`onboarded=true`、`lastSeenVersion=appVersion`
  —— 否则首启引导 / 版本更新弹窗会盖住主壳（键名与 `home_shell.dart` 的 `_maybeShowLaunchDialogs` 一致）。
- 断言：主壳 `HomeShell` + 日历首屏出现、默认停在第 0 页；按 `nav-capsule`（底栏胶囊本体，不含 `glass-nav-bar`
  外层边距）四等分坐标依次点 闹钟→待办→我的→日历，每步等 `PageView` 页码到位、对应 `*Screen` 在场、
  `nav-highlight` 滑块位置跟着变。
- **框架错误必须让用例失败**：`app.main()` 把 `FlutterError.onError` 换成了「presentError + 写日志」，
  框架错误不会自己让用例红。用例在 `app.main()` 之后包一层收集 `FlutterErrorDetails`，每阶段断言
  `errors` 为空并 `tester.takeException()` 为 null（渲染溢出这类只走 `FlutterError` 的问题也会被抓到）。
- **不依赖 `pumpAndSettle`**：主壳一直有动画在调度下一帧（背景光晕 / 圣诞落雪 / 过场），会等到超时。
  用有界循环 `tester.pump(Duration)` + `appNow()` 截止时间；切页后额外推 12×50ms 等滑块 120ms 吸附动画收完。
- **不用图标 finder 点 tab**：日历信息卡的待办徽章与「待办」tab 是同一颗 `event_note_outlined`，只能按坐标点。
- 只在此处（以及脚本/文档）出现；默认 `flutter test` 不扫描 `app/integration_test/`，`EXPECTED_TESTS` 不变。

## 怎么手动跑 / 看哪些信号

Dispatch（REST API 按文件名 + ref；`gh workflow run` 按默认分支解析会 404）：

```bash
gh api repos/Alec-WangLi/DaoBanAssistantPro/actions/workflows/android-emulator.yml/dispatches -f ref=beta
gh api repos/Alec-WangLi/DaoBanAssistantPro/actions/workflows/android-emulator.yml/dispatches -f ref=beta -F 'inputs[api_levels]=30'
```

本地（仓外等价，需要自己起好 x86_64 模拟器并 `adb devices` 可见，且 `app/android/gradle.properties` 已设 `emulatorAbi=x86_64`）：

```bash
API_LEVEL=30 bash scripts/run-emulator-smoke.sh
```

日志里要看：
- udev 步：`ls -l /dev/kvm` 应是 `crw-rw-rw-`；`test -r && test -w` 失败则 job 立刻红（KVM 权限没放开）。
- 模拟器步开头：`CPU architecture: x86_64`、`target: default`、`API level: 26/30/36`；启动失败会看到
  `This user doesn't have permissions to use KVM`（udev 没生效）或 `x86_64 emulation currently requires hardware acceleration!`（`disable-linux-hw-accel` 被改回 auto/true 的征兆）。
- 测试尾行：`All tests passed!`（1 条用例）或具体失败；随后 `EMULATOR_SMOKE_API=<n> EXIT=<rc> OUT=...`。
- 失败先看 artifact 的 `integration-test.log`，再看 `logcat.txt` 里的 `FATAL EXCEPTION` / 插件异常、`screen.png` 看当时画面。

## 已知限制与未验证项

- 本层只跑 **1 条冒烟**（冷启动 + 底栏切换）；闹钟真实响铃、通知权限弹窗交互、桌面小组件在真桌面的渲染、
  排班/待办/工资页的深层交互都不在这里 —— 别把它当端到端全量回归。
- 预授权方案依赖「`adb install -r` 更新安装保留运行时权限与 appops」这一 Android 更新语义（`flutter test`
  会自己再 `-r` 重装一次集成测试入口 APK）—— **本地无模拟器未实测，等首次 Actions 实跑验证**；
  若某档仍被系统 UI 挡住，先看 artifact `grants.txt`（回读状态）与 `logcat.txt`（`GrantPermissionsActivity` /
  `com.android.settings` 是否被拉起），再调整：必要时把默认 `api_levels` 收为 `26,30`、36 改为手动档
  （`-F 'inputs[api_levels]=36'`），不要为绿而删档。
- API 26/36 的 AOSP 镜像与该集成冒烟**在真实 Actions 上首次运行结果待验证**；若镜像行为差异导致失败，
  先看 artifact，再决定是否调整档位。
- Windows runner 的 WHPX 路径已被探针证明可行（180s），但没有 nightly 化（单价/分钟数不划算，且 `android-emulator-runner`
  v2.38.0 本身不支持 win32，需手写 sdkmanager/avdmanager/emulator 启动，见 `emulator-probe.yml` 的 `probe-windows`）。
- macOS runner 探针 cancelled 原因未定位；`emulator-probe.yml` 的 `probe_macos` 默认 false。
- action `script:` 是按行拆成独立 `sh -c` 执行的（`src/script-parser.ts`）：不要把多行逻辑写进 `script:`，一律调仓库脚本。
- 模拟器每次冷启（`-no-snapshot`），不缓存 AVD 快照；首次 nightly 会比后续慢一点（Gradle 缓存预热后稳定）。
