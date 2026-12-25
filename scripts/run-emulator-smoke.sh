#!/usr/bin/env bash
# scripts/run-emulator-smoke.sh
#
# 在**已启动并可 adb 访问**的 Android 模拟器上跑 integration_test 流程（默认运行
# app/integration_test/*_test.dart 全部文件，按文件名排序），并把测试日志 / logcat /
# 失败截图 / 授权记录落到一个目录供 CI 上传 artifact。
# 由 .github/workflows/android-emulator.yml 的 android-emulator-runner `script:` 调用 ——
# 那个 action 把 script 按行拆开、每行单独 `sh -c`（src/script-parser.ts），
# 所以这里是仓库内的整文件脚本，不把多行逻辑塞进 `script:`。
#
# 流程：
#   1. 设备信息（SDK / ABI / 型号）。
#   2. 预装 debug APK（供后续各文件预授权用；APK 不存在时先构建）。
#   3. 逐个测试文件（各自独立进程）：
#      a. `pm clear` 清应用数据 —— 同一安装内 sqlite DB 会跨文件持久（SharedPreferences
#         虽被 setMockInitialValues 换成内存 mock，DB 不会），清一次才能保证每个文件
#         从干净库开始；pm clear 同时会清掉已授权限与 appops。注意：flutter test 收尾
#         会卸载包（logcat: `pkg removed`），所以第 2 个文件起包通常已不存在、
#         `pm clear` 返回 `Failed` —— 这是预期，记为 `not-installed`（下一个
#         flutter test 会 `adb install -t -r` 全新安装，库本来就是空的）；只有包在而
#         pm clear 仍失败才记 `Failed (...)`（见 `data-isolation.txt`）；
#      b. 按 SDK 档重新预授权（API 33+ POST_NOTIFICATIONS、API 31+ 精确闹钟、
#         API 34+ 全屏通知）：冷启动首帧后 HomeShell 调 AlarmService.requestPermissions()
#         → flutter_local_notifications 23.2.0 在未授权时会弹系统权限框 / 拉起
#         ACTION_REQUEST_SCHEDULE_EXACT_ALARM / ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT
#         设置页；后两者把宿主 Activity 压到后台、Flutter 停帧，集成测试会挂到超时；
#      c. `logcat -c`；`timeout $FILE_TIMEOUT flutter test <file> -d <serial>`：
#         flutter 工具会自己 `adb install -t -r` 重装「集成测试入口」的 APK（同包名
#         同签名），按 Android 更新语义保留已授运行时权限与 appops，再启动；
#      d. 每个文件独立产物目录 `$out/<文件名去掉 _test>/`：`integration-test.log`、
#         `result.txt`、`grants.txt`、`data-isolation.txt`；失败时另落 `logcat.txt`、
#         `screen.png`、`screencap.err`；
#      e. 单个文件失败 / 超时不影响后面的文件继续跑；整体有总预算 `OVERALL_TIMEOUT`
#         （默认 2100s = 35 分钟，超预算的剩余文件记为 SKIP，整体非零退出）。
#         预算与 workflow job `timeout-minutes: 60` 自洽：模拟器启动 + 预取 + 构建
#         约 10–12 分钟（冷 runner 上界）+ 本脚本预算 35 分钟 ≈ 47 分钟 < 60 分钟。
#   4. 顶层的 `summary.txt` 汇总每个文件的结果；另落顶层 logcat.txt / screen.png
#      （兼容旧 artifact 文件名）；退出码 = 0 仅当全部文件通过。
#
# 测试文件选择：
#   · 默认：`integration_test/*_test.dart` 全部（helpers.dart 不匹配）；
#   · 命令行位置参数（优先；逐个保留路径边界，含空格路径也能用）或环境变量
#     `TEST_FILES`（按空白 / 逗号分隔，文件名不含空白 / 逗号）覆盖，路径相对
#     `app/`（如 `integration_test/app_smoke_test.dart`）或相对仓库根
#     （`app/integration_test/...`）均可。
#   · 例（只跑一个文件）：
#       API_LEVEL=30 bash scripts/run-emulator-smoke.sh integration_test/app_smoke_test.dart
#
# 可调环境变量：
#   API_LEVEL（输出目录命名，默认 unknown）、ANDROID_SERIAL（默认 emulator-5554）、
#   SMOKE_APK（默认 app/build/.../app-debug.apk）、TEST_FILES、
#   FILE_TIMEOUT（单文件秒数，默认 480）、OVERALL_TIMEOUT（总预算秒数，默认 2100，
#   <=0 表示不限）。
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
apk="${SMOKE_APK:-$root/app/build/app/outputs/flutter-apk/app-debug.apk}"
FILE_TIMEOUT="${FILE_TIMEOUT:-480}"
OVERALL_TIMEOUT="${OVERALL_TIMEOUT:-2100}"

adb_s() { adb -s "$SERIAL" "$@"; }

sdk="$(adb_s shell getprop ro.build.version.sdk 2>/dev/null | tr -d '\r')"
abi="$(adb_s shell getprop ro.product.cpu.abi 2>/dev/null | tr -d '\r')"
model="$(adb_s shell getprop ro.product.model 2>/dev/null | tr -d '\r')"
echo "EMULATOR_SMOKE_API=${API_LEVEL} SDK=${sdk} ABI=${abi} MODEL=${model} SERIAL=${SERIAL}" | tee "$out/device.txt"
case "$sdk" in '' | *[!0-9]*) sdk_num=0 ;; *) sdk_num="$sdk" ;; esac

# --- 2. 预装 debug APK（预授权用）-------------------------------------------
if [ ! -f "$apk" ]; then
  echo "APK 不存在，先构建：$apk"
  (cd "$root/app" && flutter build apk --debug --no-pub --target-platform android-x64)
  rc=$?
  if [ "$rc" -ne 0 ]; then
    echo "EMULATOR_SMOKE_API=${API_LEVEL} EXIT=${rc} OUT=${out} (build apk failed)"
    exit "$rc"
  fi
fi
if [ ! -f "$apk" ]; then
  echo "EMULATOR_SMOKE_API=${API_LEVEL} EXIT=1 OUT=${out} (apk missing after build: $apk)"
  exit 1
fi
# 预装失败（签名冲突 / 空间不足 / 包管理器拒绝等）就没有可预授权的包，后续每个文件都会
# 被系统权限框 / 设置页挡住而挂到超时 —— 这里立刻失败，保留 install-apk.txt 原文与退出码。
adb_s install -r -t "$apk" 2>&1 | tee "$out/install-apk.txt"
install_rc=${PIPESTATUS[0]}
if [ "$install_rc" -ne 0 ] || ! grep -q "Success" "$out/install-apk.txt"; then
  [ "$install_rc" -eq 0 ] && install_rc=1
  echo "EMULATOR_SMOKE_API=${API_LEVEL} EXIT=${install_rc} OUT=${out} (install apk failed, see install-apk.txt)"
  exit "$install_rc"
fi

# --- 3. 测试文件列表 ---------------------------------------------------------
# 归一化成相对 `$root/app` 的路径（如 integration_test/app_smoke_test.dart）。
normalize_rel() {
  local f="$1"
  f="${f#./}"
  f="${f#"$root"/}"
  f="${f#app/}"
  printf '%s' "$f"
}

files=()
if [ "$#" -gt 0 ]; then
  # 位置参数逐个入数组，保留含空格路径的边界。
  for f in "$@"; do
    files+=("$(normalize_rel "$f")")
  done
elif [ -n "${TEST_FILES:-}" ]; then
  # 环境变量按空白 / 逗号切成数组（文件名不含空白 / 逗号；含空格路径请用位置参数）。
  IFS=$' \t\n,' read -r -a env_files <<< "$TEST_FILES"
  for f in "${env_files[@]}"; do
    [ -n "$f" ] && files+=("$(normalize_rel "$f")")
  done
else
  # 默认发现：glob 展开后按文件名排序（稳定顺序）。
  while IFS= read -r f; do
    [ -n "$f" ] && files+=("$(normalize_rel "$f")")
  done < <(cd "$root/app" && for f in integration_test/*_test.dart; do [ -f "$f" ] && printf '%s\n' "$f"; done | LC_ALL=C sort)
fi
if [ "${#files[@]}" -eq 0 ]; then
  echo "EMULATOR_SMOKE_API=${API_LEVEL} EXIT=1 OUT=${out} (no integration_test files found)"
  exit 1
fi

# --- 3b. 每个文件前的数据隔离 + 预授权 ---------------------------------------
grant_permissions() {
  # $1 = 追加写入的授权记录文件
  local g="$1"
  run_grant() {
    echo "\$ adb shell $*" >> "$g"
    adb_s shell "$@" 2>&1 | tee -a "$g" || true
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
  # 回读授权后的状态（按 SDK 档只回读存在的权限；失败也继续 —— 真正的信号是测试结果）。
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
  } >> "$g"
}

# --- 3c. 逐个文件跑 integration_test ----------------------------------------
: > "$out/summary.txt"
start_ts=$SECONDS
total=0
passed=0
failed=0
skipped=0
overall_rc=0

for rel in "${files[@]}"; do
  total=$((total + 1))
  base="$(basename "$rel")"
  stem="${base%_test.dart}"
  [ "$stem" = "$base" ] && stem="${base%.dart}"
  fdir="$out/$stem"
  mkdir -p "$fdir"
  flog="$fdir/integration-test.log"
  fres="$fdir/result.txt"

  if [ ! -f "$root/app/$rel" ]; then
    echo "STATUS=FAIL RC=2 FILE=$rel (file not found under app/)" | tee "$fres" | tee -a "$out/summary.txt"
    failed=$((failed + 1))
    [ "$overall_rc" -eq 0 ] && overall_rc=2
    continue
  fi

  elapsed=$((SECONDS - start_ts))
  if [ "$OVERALL_TIMEOUT" -gt 0 ] && [ "$elapsed" -ge "$OVERALL_TIMEOUT" ]; then
    echo "STATUS=SKIP RC=- FILE=$rel (overall budget ${OVERALL_TIMEOUT}s exhausted after ${elapsed}s)" | tee "$fres" | tee -a "$out/summary.txt"
    skipped=$((skipped + 1))
    [ "$overall_rc" -eq 0 ] && overall_rc=1
    continue
  fi

  echo "=== [$total/${#files[@]}] $rel ==="
  # 本文件耗时从「清数据」起算到测试与失败现场落盘完（不含之前文件累计）。
  file_start=$SECONDS
  # a) 清数据（sqlite DB 跨文件持久；同时清掉旧授权 / appops）。
  #    实际语义不变：总是先尝试 pm clear。结果分三类写入 data-isolation.txt：
  #      Success                        — 包在、已清干净；
  #      not-installed (...)            — 包不在（上一轮 flutter test 结束已卸载），本次
  #                                       pm clear 失败属预期，下一个 flutter test 全新安装；
  #      Failed (pm clear -> ...)       — 包在但 pm clear 失败（真异常，保留原始输出）。
  pm_out="$(adb_s shell pm clear "$PKG" 2>&1)"
  pm_rc=$?
  pm_raw="$(printf '%s' "$pm_out" | tr -d '\r\n')"
  if [ "$pm_rc" -eq 0 ] && [ "$pm_raw" = "Success" ]; then
    iso_status="Success"
  else
    list_out="$(adb_s shell pm list packages "$PKG" 2>/dev/null | tr -d '\r')"
    list_rc=${PIPESTATUS[0]}
    if [ "$list_rc" -eq 0 ] && ! printf '%s\n' "$list_out" | grep -qx "package:$PKG"; then
      iso_status="not-installed (pm clear -> ${pm_raw:-rc=$pm_rc}; package absent, next flutter test fresh-installs)"
    else
      iso_status="Failed (pm clear -> ${pm_raw:-rc=$pm_rc})"
    fi
  fi
  echo "$iso_status" > "$fdir/data-isolation.txt"
  echo "pm clear $PKG -> $iso_status"
  # b) 重新预授权。
  : > "$fdir/grants.txt"
  grant_permissions "$fdir/grants.txt"
  cat "$fdir/grants.txt" >> "$out/grants.txt"
  # c) 只留本文件测试期间的 logcat。
  adb_s logcat -c >/dev/null 2>&1 || true

  # 不 --no-pub：走一遍依赖检查（有缓存，几秒），确保插件注册表与工作区一致。
  (cd "$root/app" && timeout "$FILE_TIMEOUT" flutter test "$rel" -d "$SERIAL" --reporter expanded 2>&1) | tee "$flog"
  rc=${PIPESTATUS[0]}
  if [ "$rc" -eq 124 ]; then
    status="TIMEOUT"
  elif [ "$rc" -eq 0 ]; then
    status="PASS"
  else
    status="FAIL"
  fi

  # d) 失败现场（每个文件独立目录）。
  if [ "$status" != "PASS" ]; then
    adb_s logcat -d > "$fdir/logcat.txt" 2>&1 || true
    adb_s exec-out screencap -p > "$fdir/screen.png" 2> "$fdir/screencap.err" || true
  fi
  file_elapsed=$((SECONDS - file_start))
  echo "STATUS=$status RC=$rc FILE=$rel (${file_elapsed}s)" > "$fres"
  cat "$fres" >> "$out/summary.txt"
  echo "$(cat "$fres")"

  if [ "$status" = "PASS" ]; then
    passed=$((passed + 1))
  else
    failed=$((failed + 1))
    [ "$overall_rc" -eq 0 ] && overall_rc="$rc"
  fi
done

# --- 4. 顶层现场（兼容旧 artifact 文件名）+ 汇总 ------------------------------
adb_s logcat -d > "$out/logcat.txt" 2>&1 || true
adb_s exec-out screencap -p > "$out/screen.png" 2> "$out/screencap.err" || true

echo "FILES=${total} PASSED=${passed} FAILED=${failed} SKIPPED=${skipped} ELAPSED=$((SECONDS - start_ts))s" >> "$out/summary.txt"
cat "$out/summary.txt"
echo "EMULATOR_SMOKE_API=${API_LEVEL} EXIT=${overall_rc} OUT=${out} FILES=${total} PASSED=${passed} FAILED=${failed} SKIPPED=${skipped}"
exit "$overall_rc"
