#!/usr/bin/env bash
# scripts/device/test-device-tool.sh
#
# 离线自测（fake adb，不需要真机）：覆盖 device-tool.sh / device-tool.ps1 的参数缺值、
# verify-version 包段头、pull 成功/失败退出码、截图 exec-out 不写设备文件、PS connect 退出码。
# 运行：bash scripts/device/test-device-tool.sh
set -u

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
TMPROOT="$ROOT/work/tmp"
mkdir -p "$TMPROOT"
TESTDIR="$TMPROOT/device-selftest-$$-$(date +%s)"
mkdir -p "$TESTDIR"
trap 'rm -rf "$TESTDIR"' EXIT

PASS=0
FAIL=0
ok() { PASS=$((PASS + 1)); echo "PASS $1"; }
bad() { FAIL=$((FAIL + 1)); echo "FAIL $1${2:+: $2}"; }
eq() { if [ "$2" = "$3" ]; then ok "$1"; else bad "$1" "got=$2 want=$3"; fi; }
nonempty() { if [ -s "$2" ]; then ok "$1"; else bad "$1" "$2 empty/missing"; fi; }

FAKE="$TESTDIR/fake-adb.sh"
cat > "$FAKE" <<'EOF'
#!/usr/bin/env bash
log="${FAKE_ADB_LOG:-/dev/null}"
printf '%s\n' "$*" >> "$log" 2>/dev/null || true
mode="${FAKE_MODE:-ok}"

if [ "${1:-}" = "devices" ]; then
  printf 'List of devices attached\nFAKE123\tdevice product:redmi model:2311DRK48C device:redmi transport_id:1\n'
  exit 0
fi
if [ "${1:-}" = "connect" ]; then
  if [ "$mode" = "connect-fail" ]; then
    echo "failed to connect to '$2': Connection refused"
    exit 1
  fi
  echo "connected to $2"
  exit 0
fi
if [ "${1:-}" = "pair" ]; then
  exit 0
fi
if [ "${1:-}" = "-s" ]; then shift 2; fi
cmd="${1:-}"; shift || true

case "$cmd" in
  exec-out)
    if [ "${1:-}" = "screencap" ]; then
      case "$mode" in
        shot-empty) exit 0 ;;
        shot-fail) exit 1 ;;
        *) printf '\211PNG\r\n\032\nFAKEPNG'; exit 0 ;;
      esac
    fi
    exit 1
    ;;
  shell)
    sub="${1:-}"; shift || true
    case "$sub" in
      true)
        if [ "$mode" = "shell-fail" ]; then exit 1; fi
        exit 0
        ;;
      getprop)
        if [ "$mode" = "shell-fail" ]; then exit 1; fi
        case "${1:-}" in
          ro.product.manufacturer) echo Redmi ;;
          ro.product.model) echo 2311DRK48C ;;
          ro.build.version.release) echo 15 ;;
          ro.build.version.sdk) echo 35 ;;
          ro.miui.ui.version.name) echo OS2.0 ;;
          *) echo '' ;;
        esac
        ;;
      dumpsys)
        if [ "$mode" = "shell-fail" ]; then exit 1; fi
        what="${1:-}"
        case "$what" in
          package)
            printf 'Packages:\n'
            printf '  Package [com.daoban.shiftassistantpro.debug] (decoy):\n'
            printf '    versionCode=999 minSdk=26 targetSdk=37\n'
            printf '    versionName=9.9.9\n'
            if [ "$mode" != "decoy-only" ]; then
              printf '  Package [com.daoban.shiftassistantpro] (abc):\n'
              printf '    versionCode=263 minSdk=26 targetSdk=37\n'
              printf '    versionName=0.15.15\n'
              printf '    firstInstallTime=2026-12-01 10:00:00\n'
              printf '    lastUpdateTime=2026-12-23 12:00:00\n'
              printf '    codePath=/data/app/~~abc/com.daoban.shiftassistantpro-xyz/base.apk\n'
            fi
            ;;
          alarm) echo 'Pending alarm batches: 1; com.daoban.shiftassistantpro' ;;
          activity) echo 'ACTIVITY com.daoban.shiftassistantpro/.MainActivity' ;;
          window) echo '  mCurrentFocus=Window{abc u0 com.daoban.shiftassistantpro/.MainActivity}' ;;
          *) echo 'unknown dumpsys' ;;
        esac
        ;;
      *) exit 1 ;;
    esac
    ;;
  logcat)
    if [ "$mode" = "logcat-fail" ]; then exit 1; fi
    printf '12-23 12:00:00.000 123 123 I AlarmReceiver: fake log line\n'
    ;;
  *) exit 1 ;;
esac
EOF
chmod +x "$FAKE"

SH="$ROOT/scripts/device/device-tool.sh"
PS1="$ROOT/scripts/device/device-tool.ps1"
export FAKE_ADB_LOG="$TESTDIR/calls.log"

# ---- 1. 缺值不得挂起（有 timeout 时用 timeout 3；124 视为挂死）----
if command -v timeout >/dev/null 2>&1; then
  for spec in "status --serial" "status --pkg" "verify-version --expect" "pull --out" "pair --target"; do
    out="$(ADB="$FAKE" FAKE_MODE=ok timeout 3 bash "$SH" $spec 2>&1)"; rc=$?
    eq "sh missing value [$spec] rc=2" "$rc" "2"
    case "$out" in *"缺少参数值"*) ok "sh missing value [$spec] message" ;; *) bad "sh missing value [$spec] message" "$out" ;; esac
  done
else
  echo "SKIP timeout-based missing-value hang test (timeout not found)"
fi

# ---- 2. verify-version 只看精确 Package [pkg] 段 ----
ADB="$FAKE" FAKE_MODE=ok bash "$SH" verify-version --expect 0.15.15 > "$TESTDIR/v-ok.out" 2>&1; rc=$?
eq "sh verify ignores .debug decoy" "$rc" "0"
if grep -q 'versionName=0.15.15' "$TESTDIR/v-ok.out" && ! grep -q '9.9.9' "$TESTDIR/v-ok.out"; then ok "sh verify reads real package version"; else bad "sh verify reads real package version" "$(cat "$TESTDIR/v-ok.out")"; fi
ADB="$FAKE" FAKE_MODE=ok bash "$SH" verify-version --expect 9.9.9 >/dev/null 2>&1; eq "sh verify mismatch rc=1" "$?" "1"
ADB="$FAKE" FAKE_MODE=decoy-only bash "$SH" verify-version --expect 0.15.15 > "$TESTDIR/v-decoy.out" 2>&1; eq "sh verify decoy-only rc=1" "$?" "1"
grep -q 'Package \[com.daoban.shiftassistantpro\]' "$TESTDIR/v-decoy.out" && ok "sh verify decoy-only reports package section missing" || bad "sh verify decoy-only message" "$(cat "$TESTDIR/v-decoy.out")"

# ---- 3. pull 成功：文件非空、PNG 字节正确、不写设备文件 ----
: > "$FAKE_ADB_LOG"
OUT_OK="$TESTDIR/pull-ok"
ADB="$FAKE" FAKE_MODE=ok bash "$SH" pull --out "$OUT_OK" > "$TESTDIR/pull-ok.out" 2>&1; rc=$?
eq "sh pull ok rc=0" "$rc" "0"
for f in device.txt package.txt alarm.txt activity.txt window.txt logcat.txt screen.png; do
  nonempty "sh pull ok $f" "$OUT_OK/$f"
done
printf '\211PNG\r\n\032\nFAKEPNG' > "$TESTDIR/expected.png"
if cmp -s "$OUT_OK/screen.png" "$TESTDIR/expected.png"; then ok "sh pull screenshot bytes exact"; else bad "sh pull screenshot bytes" "cmp differs"; fi
if grep -q 'exec-out screencap -p' "$FAKE_ADB_LOG" && ! grep -q 'shell screencap' "$FAKE_ADB_LOG" && ! grep -q 'shell rm' "$FAKE_ADB_LOG"; then
  ok "sh pull uses exec-out and never writes device files"
else
  bad "sh pull uses exec-out and never writes device files" "$(cat "$FAKE_ADB_LOG")"
fi

# ---- 4. pull 失败必须非 0 ----
for mode in shell-fail logcat-fail shot-empty shot-fail; do
  OUT_BAD="$TESTDIR/pull-$mode"
  ADB="$FAKE" FAKE_MODE="$mode" bash "$SH" pull --out "$OUT_BAD" > "$TESTDIR/pull-$mode.out" 2>&1; rc=$?
  if [ "$rc" -ne 0 ]; then ok "sh pull $mode nonzero rc=$rc"; else bad "sh pull $mode should fail" "rc=0"; fi
  grep -q 'FAIL:' "$TESTDIR/pull-$mode.out" && ok "sh pull $mode prints FAIL" || bad "sh pull $mode prints FAIL" "$(cat "$TESTDIR/pull-$mode.out")"
done
[ ! -e "$TESTDIR/pull-shot-empty/screen.png" ] && ok "sh pull shot-empty removes empty png" || bad "sh pull shot-empty leaves screen.png"
[ ! -e "$TESTDIR/pull-shot-fail/screen.png" ] && ok "sh pull shot-fail removes partial png" || bad "sh pull shot-fail leaves screen.png"

# ---- 5. PowerShell 版本（有 powershell/pwsh 时）----
PS_BIN="$(command -v powershell.exe 2>/dev/null || command -v powershell 2>/dev/null || command -v pwsh 2>/dev/null || true)"
if [ -n "$PS_BIN" ]; then
  WIN_TMP="$(cd "$TESTDIR" && pwd -W 2>/dev/null || pwd)"
  cat > "$TESTDIR/fake-adb.cmd" <<EOF
@echo off
bash "$WIN_TMP/fake-adb.sh" %*
EOF
  run_ps() {
    local mode="$1"; shift
    (cd "$ROOT" && TMP="$TESTDIR" TEMP="$TESTDIR" ADB="$WIN_TMP/fake-adb.cmd" FAKE_MODE="$mode" FAKE_ADB_LOG="$TESTDIR/ps-calls.log" \
      "$PS_BIN" -NoProfile -ExecutionPolicy Bypass -File scripts/device/device-tool.ps1 "$@")
  }
  : > "$TESTDIR/ps-calls.log"
  run_ps ok verify-version -Expect 0.15.15 > "$TESTDIR/ps-v-ok.out" 2>&1; rc=$?
  eq "ps verify ignores .debug decoy" "$rc" "0"
  grep -q 'versionName=0.15.15' "$TESTDIR/ps-v-ok.out" && ok "ps verify reads real package version" || bad "ps verify reads real package version" "$(cat "$TESTDIR/ps-v-ok.out")"
  run_ps decoy-only verify-version -Expect 0.15.15 >/dev/null 2>&1; eq "ps verify decoy-only rc=1" "$?" "1"
  run_ps ok verify-version -Expect 9.9.9 >/dev/null 2>&1; eq "ps verify mismatch rc=1" "$?" "1"

  OUT_PS="$WIN_TMP/ps-pull-ok"
  run_ps ok pull -Out "$OUT_PS" > "$TESTDIR/ps-pull-ok.out" 2>&1; rc=$?
  eq "ps pull ok rc=0" "$rc" "0"
  if [ -f "$TESTDIR/ps-pull-ok/screen.png" ] && cmp -s "$TESTDIR/ps-pull-ok/screen.png" "$TESTDIR/expected.png"; then ok "ps pull screenshot bytes exact"; else bad "ps pull screenshot bytes" "missing or differs"; fi
  if grep -q 'exec-out screencap -p' "$TESTDIR/ps-calls.log" && ! grep -q 'shell screencap' "$TESTDIR/ps-calls.log" && ! grep -q 'shell rm' "$TESTDIR/ps-calls.log"; then
    ok "ps pull uses exec-out and never writes device files"
  else
    bad "ps pull uses exec-out and never writes device files" "$(cat "$TESTDIR/ps-calls.log")"
  fi
  for mode in shell-fail logcat-fail shot-empty shot-fail; do
    run_ps "$mode" pull -Out "$WIN_TMP/ps-pull-$mode" > "$TESTDIR/ps-pull-$mode.out" 2>&1; rc=$?
    if [ "$rc" -ne 0 ]; then ok "ps pull $mode nonzero rc=$rc"; else bad "ps pull $mode should fail" "rc=0"; fi
  done
  run_ps connect-fail connect -Target 100.64.0.10:5555 > "$TESTDIR/ps-connect.out" 2>&1; rc=$?
  eq "ps connect keeps connect failure exit code" "$rc" "1"
else
  echo "SKIP PowerShell tests (powershell/pwsh not found)"
fi

echo "RESULT pass=$PASS fail=$FAIL"
[ "$FAIL" -eq 0 ]
