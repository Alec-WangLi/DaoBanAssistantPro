#!/usr/bin/env bash
# scripts/run-emulator-smoke.sh
#
# 在**已启动并可 adb 访问**的 Android 模拟器上跑 integration_test 冒烟，并把
# 测试日志 / logcat / 截图 / 授权记录落到一个目录供 CI 上传 artifact。
# 由 .github/workflows/android-emulator.yml 的 android-emulator-runner `script:` 调用 ——
# 那个 action 把 script 按行拆开、每行单独 `sh -c`（src/script-parser.ts），
# 所以这里是仓库内的整文件脚本，不把多行逻辑塞进 `script:`。
#
# 流程：
#   1. 设备信息（SDK / ABI / 型号）。
#   2. 预装 debug APK 并预授权（API 33+ POST_NOTIFICATIONS、API 31+ 精确闹钟、API 34+ 全屏通知）：
#      冷启动首帧后 HomeShell 调 AlarmService.requestPermissions() → flutter_local_notifications
#      23.2.0 在未授权时会弹系统权限框 / 拉起 ACTION_REQUEST_SCHEDULE_EXACT_ALARM /
#      ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT 设置页；后两者把宿主 Activity 压到后台、
#      Flutter 停帧，集成测试会挂到超时。详见 docs/decisions/emulator-testing.md。
#   3. `logcat -c` 清空后跑 `flutter test integration_test/app_smoke_test.dart -d <serial>`：
#      flutter 工具会自己 `adb install -t -r` 重装「集成测试入口」的 APK（同包名同签名），
#      按 Android 更新语义保留已授运行时权限与 appops，再启动。
#   4. 不论成败落 logcat.txt / screen.png（stderr 另落 screencap.err）；退出码 = flutter test。
#
# 本地等价（先起好 x86_64 模拟器，adb devices 能看到它；APK 不存在时本脚本会先构建）：
#   API_LEVEL=30 bash scripts/run-emulator-smoke.sh
set -uo pipefail

API_LEVEL="${API_LEVEL:-unknown}"
SERIAL="${ANDROID_SERIAL:-emulator-5554}"
PKG="com.daoban.shiftassistantpro"
root="$(cd "$(dirname "$0")/.." && pwd)"
out="${RUNNER_TEMP:-$root/work/tmp}/emulator-smoke-${API_LEVEL}"
mkdir -p "$out"
log="$out/integration-test.log"
apk="${SMOKE_APK:-$root/app/build/app/outputs/flutter-apk/app-debug.apk}"

adb_s() { adb -s "$SERIAL" "$@"; }

sdk="$(adb_s shell getprop ro.build.version.sdk 2>/dev/null | tr -d '\r')"
abi="$(adb_s shell getprop ro.product.cpu.abi 2>/dev/null | tr -d '\r')"
model="$(adb_s shell getprop ro.product.model 2>/dev/null | tr -d '\r')"
echo "EMULATOR_SMOKE_API=${API_LEVEL} SDK=${sdk} ABI=${abi} MODEL=${model} SERIAL=${SERIAL}" | tee "$out/device.txt"
case "$sdk" in '' | *[!0-9]*) sdk_num=0 ;; *) sdk_num="$sdk" ;; esac

# --- 2. 预装 + 预授权 -------------------------------------------------------
if [ ! -f "$apk" ]; then
  echo "APK 不存在，先构建：$apk"
  (cd "$root/app" && flutter build apk --debug --no-pub --target-platform android-x64)
fi
: > "$out/grants.txt"
if [ -f "$apk" ]; then
  adb_s install -r -t "$apk" 2>&1 | tee "$out/install-apk.txt"
  run_grant() {
    echo "\$ adb shell $*" | tee -a "$out/grants.txt"
    adb_s shell "$@" 2>&1 | tee -a "$out/grants.txt" || true
  }
  if [ "$sdk_num" -ge 33 ]; then
    run_grant pm grant "$PKG" android.permission.POST_NOTIFICATIONS
  fi
  if [ "$sdk_num" -ge 31 ]; then
    run_grant appops set "$PKG" SCHEDULE_EXACT_ALARM allow
  fi
  if [ "$sdk_num" -ge 34 ]; then
    run_grant appops set "$PKG" USE_FULL_SCREEN_INTENT allow
  fi
  # 回读授权后的状态（按 SDK 档只回读存在的权限；失败也继续 —— 真正的信号是下面 flutter test 的结果）。
  {
    if [ "$sdk_num" -ge 33 ]; then
      echo "== pm POST_NOTIFICATIONS =="
      adb_s shell dumpsys package "$PKG" 2>/dev/null | grep -E "POST_NOTIFICATIONS" | head -3 || true
    fi
    if [ "$sdk_num" -ge 31 ]; then
      echo "== appops SCHEDULE_EXACT_ALARM =="
      adb_s shell appops get "$PKG" SCHEDULE_EXACT_ALARM 2>&1 || true
    fi
    if [ "$sdk_num" -ge 34 ]; then
      echo "== appops USE_FULL_SCREEN_INTENT =="
      adb_s shell appops get "$PKG" USE_FULL_SCREEN_INTENT 2>&1 || true
    fi
  } | tee -a "$out/grants.txt"
else
  echo "WARN: 找不到 $apk，跳过预装/预授权 —— API 33+ 可能被系统权限框挡住" | tee "$out/grants.txt"
fi

# 只留本次测试期间的 logcat，省得翻几十万行启动日志。
adb_s logcat -c >/dev/null 2>&1 || true

# --- 3. 跑 integration_test -------------------------------------------------
# 不 --no-pub：走一遍依赖检查（有缓存，几秒），确保插件注册表与工作区一致。
cd "$root/app" || exit 1
timeout 900 flutter test integration_test/app_smoke_test.dart \
  -d "$SERIAL" --reporter expanded 2>&1 | tee "$log"
rc=${PIPESTATUS[0]}
cd "$root" || true

# --- 4. 失败现场 ------------------------------------------------------------
adb_s logcat -d > "$out/logcat.txt" 2>&1 || true
adb_s exec-out screencap -p > "$out/screen.png" 2> "$out/screencap.err" || true

echo "EMULATOR_SMOKE_API=${API_LEVEL} EXIT=${rc} OUT=${out}"
exit "$rc"
