#!/usr/bin/env bash
# scripts/run-emulator-smoke.sh
#
# 在**已启动并可 adb 访问**的 Android 模拟器上跑 integration_test 冒烟，
# 并把测试日志 / logcat / 截图落到一个目录供 CI 上传 artifact。
# 由 .github/workflows/android-emulator.yml 的 android-emulator-runner `script:` 调用 ——
# 那个 action 把 script 按行拆开、每行单独 `sh -c`（src/script-parser.ts），
# 所以这里必须是仓库内的整文件脚本，不能把多行逻辑塞进 `script:`。
#
# 本地等价（先起好模拟器，adb devices 能看到它）：
#   API_LEVEL=30 bash scripts/run-emulator-smoke.sh
#
# 输出目录：$RUNNER_TEMP/emulator-smoke-<API_LEVEL>（未设 RUNNER_TEMP 时落 work/tmp/）。
# 退出码 = `flutter test` 的退出码；测试失败也会先把 logcat / 截图留下来。
set -uo pipefail

API_LEVEL="${API_LEVEL:-unknown}"
SERIAL="${ANDROID_SERIAL:-emulator-5554}"
root="$(cd "$(dirname "$0")/.." && pwd)"
out="${RUNNER_TEMP:-$root/work/tmp}/emulator-smoke-${API_LEVEL}"
mkdir -p "$out"
log="$out/integration-test.log"

device_info() {
  # 失败也不让脚本停：这些只是给日志看的信号。
  local sdk abi model
  sdk="$(adb -s "$SERIAL" shell getprop ro.build.version.sdk 2>/dev/null | tr -d '\r')"
  abi="$(adb -s "$SERIAL" shell getprop ro.product.cpu.abi 2>/dev/null | tr -d '\r')"
  model="$(adb -s "$SERIAL" shell getprop ro.product.model 2>/dev/null | tr -d '\r')"
  echo "EMULATOR_SMOKE_API=${API_LEVEL} SDK=${sdk} ABI=${abi} MODEL=${model} SERIAL=${SERIAL}"
}

device_info | tee "$out/device.txt"
# 只留本次测试期间的 logcat，省得翻几十万行启动日志。
adb -s "$SERIAL" logcat -c >/dev/null 2>&1 || true

# 不 --no-pub：CI 里 `flutter pub get` 之后这里照常走一遍依赖检查（有缓存，几秒钟），
# 避免工作区状态与插件注册表不一致。单测/集成测试用 debug 构建，x86_64 原生库由
# app/android/app/build.gradle.kts 的 emulatorAbi 开关放行（CI 写进 gradle.properties）。
cd "$root/app" || exit 1
timeout 900 flutter test integration_test/app_smoke_test.dart \
  -d "$SERIAL" --reporter expanded 2>&1 | tee "$log"
rc=${PIPESTATUS[0]}
cd "$root" || true

# 失败现场：logcat（崩溃 / 权限拒绝 / 引擎日志）+ 一张当前屏截图。
adb -s "$SERIAL" logcat -d > "$out/logcat.txt" 2>&1 || true
adb -s "$SERIAL" exec-out screencap -p > "$out/screen.png" 2>&1 || true

echo "EMULATOR_SMOKE_API=${API_LEVEL} EXIT=${rc} OUT=${out}"
exit "$rc"
