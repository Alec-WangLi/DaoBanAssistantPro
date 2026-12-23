#!/usr/bin/env bash
# scripts/device/device-tool.sh
#
# 真机辅助脚本（Git Bash / macOS / Linux）：检查 adb 设备、无线连接提示、备份提醒、
# 拉截图与 logcat、核对已装版本号。不修改 App 数据/系统设置、不写设备侧文件
# （截图走 adb exec-out）；pair/connect 仅建立 adb 连接。**不执行 uninstall / pm clear / 恢复备份**。
# 自测：bash scripts/device/test-device-tool.sh
# 远端真机链路（Redmi 无线 ADB + Tailscale + scrcpy）与安全注意见
# docs/decisions/device-testing.md；发版验收清单见 docs/release/DEVICE-CHECKLIST.md。
#
# 用法：
#   bash scripts/device/device-tool.sh hint
#   bash scripts/device/device-tool.sh remind
#   bash scripts/device/device-tool.sh status [--serial SERIAL]
#   bash scripts/device/device-tool.sh verify-version [--serial SERIAL] [--expect X.Y.Z]
#   bash scripts/device/device-tool.sh pull [--serial SERIAL] [--out DIR]
#   bash scripts/device/device-tool.sh pair <HOST:PAIR_PORT>       # 交互输入配对码
#   bash scripts/device/device-tool.sh connect <HOST:CONNECT_PORT>
#
# 注意：脚本在 2026-12-23 落地时无真机，只验证了语法、自测脚本（fake-adb 冒烟）与无设备分支；
# 真机行为需首次连机确认。
set -uo pipefail

PKG_DEFAULT="com.daoban.shiftassistantpro"
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
ADB="${ADB:-}"
SERIAL="${ANDROID_SERIAL:-}"
PKG="$PKG_DEFAULT"
EXPECT=""
TARGET=""
OUT=""

find_adb() {
  if [ -n "$ADB" ] && { command -v "$ADB" >/dev/null 2>&1 || [ -x "$ADB" ]; }; then
    return 0
  fi
  if command -v adb >/dev/null 2>&1; then
    ADB="$(command -v adb)"
    return 0
  fi
  if [ -x "$ROOT/toolchain/android-sdk/platform-tools/adb.exe" ]; then
    ADB="$ROOT/toolchain/android-sdk/platform-tools/adb.exe"
    return 0
  fi
  if [ -x "$ROOT/toolchain/android-sdk/platform-tools/adb" ]; then
    ADB="$ROOT/toolchain/android-sdk/platform-tools/adb"
    return 0
  fi
  echo "ERROR: 找不到 adb。请安装 Android SDK Platform Tools 并把 platform-tools 加入 PATH，或设 ADB=/path/to/adb。" >&2
  return 127
}

usage() {
  cat <<'EOF'
用法：bash scripts/device/device-tool.sh <命令> [选项]

命令：
  hint                      打印 Redmi 无线调试 + Tailscale + scrcpy 步骤与安全提醒
  remind                    打印装包 / 导入备份前的备份与还原提醒
  status                    列出设备、系统版本、当前已装包与版本号
  verify-version            核对已装 versionName（--expect 时不一致退出 1）
  pull                      拉取截图、logcat、包/闹钟/前台信息到 work/device-artifacts/
  pair HOST:PORT            调用 adb pair（配对码由 adb 交互提示输入）
  connect HOST:PORT         调用 adb connect 并列出设备
  help                      本帮助

通用选项：
  --serial, -s SERIAL       指定设备（也可用环境变量 ANDROID_SERIAL）
  --pkg NAME                包名，默认 com.daoban.shiftassistantpro
  --expect X.Y.Z            仅 verify-version：期望的 versionName
  --out DIR                 仅 pull：输出目录
EOF
}

print_hint() {
  cat <<'EOF'
== 远端真机链路（Redmi 无线 ADB + Tailscale + scrcpy）==

1) 电脑与备用 Redmi 都安装 Tailscale 并登录同一 tailnet，确认能看到对方的 100.x 地址。
2) 手机：设置 → 关于手机 → 连点版本号开开发者选项；打开「USB 调试」「无线调试」
   （小米另开「USB 调试（安全设置）」，否则 scrcpy 可能报 INJECT_EVENTS）。
   要验闹钟时，在 App「我的 → 权限」里按提示开小米「后台弹出界面」「锁屏显示」。
3) 手机点「无线调试 → 使用配对码配对设备」，记下 IP/端口/配对码：
     bash scripts/device/device-tool.sh pair <手机IP或Tailscale IP>:<配对端口>
   配对端口与连接端口可能不同；配对码一次性且会过期。
   官方要求同一无线网络；Tailscale 是 VPN 虚拟网络，mDNS 不一定跨网，可能需要显式
   使用 100.x 地址 + 手机显示的连接端口执行 connect（本仓库未实机验证）。
4) 连接并检查：
     bash scripts/device/device-tool.sh connect <手机IP或Tailscale IP>:<连接端口>
     bash scripts/device/device-tool.sh status
5) 投屏（scrcpy 只从官方 GitHub Releases 下载）：
     scrcpy --serial=<手机IP或Tailscale IP>:<端口>
6) 旧方式（重启后失效，无配对码保护，仅限私有网络）：
     USB 连一次 → adb tcpip 5555 → 拔线 → adb connect <手机IP>:5555

== 安全提醒 ==
- 不要把 5555 端口转发到公网；只在私有局域网或 Tailscale 内使用，优先 Android 11+ TLS 配对。
- Tailscale ACL 未写 acls 段时默认 allow all；请显式收紧到只有你的电脑可访问测试机端口。
- 配对码不要截图外传；不用时在手机「无线调试 → 已配对设备」忘记工作站。
- logcat / 截图 / 备份可能含个人数据，只留本机 work/，对外发前脱敏。
EOF
}

print_remind() {
  cat <<'EOF'
== 装包 / 导入备份前提醒 ==
1) 先在 App「我的 → 数据备份 → 导出备份」生成 .dshbackup，并复制到电脑记录 SHA-256。
2) 用 status / verify-version 记录当前包名、versionName、versionCode 与签名是否一致。
3) 覆盖安装必须同签名；出现 INSTALL_FAILED_UPDATE_INCOMPATIBLE 时不要直接卸载旧包。
4) 不要在主力机装改包名的测量包或跑 flutter drive（会卸载正式包，见 docs/decisions/perf-testing.md）。
5) 测试结束按清单还原用户备份、删测试闹钟/待办、恢复系统字号与语言，并确认正式包仍在。
EOF
}

adb_devices_raw() {
  "$ADB" devices -l 2>&1 | tr -d '\r'
}

device_serials() {
  adb_devices_raw | awk 'NR > 1 && $2 == "device" { print $1 }'
}

# 只取精确匹配 Package [<pkg>] 的段，避免把 .debug 等前缀相同包误当目标包。
package_section() {
  awk -v pkg="$PKG" '
    index($0, "Package [" pkg "]") > 0 { found=1; insec=1; next }
    insec && index($0, "Package [") > 0 { insec=0; next }
    insec { print }
    END { if (!found) exit 2 }
  '
}

resolve_serial() {
  if [ -n "$SERIAL" ]; then
    printf '%s\n' "$SERIAL"
    return 0
  fi
  local serials count
  serials="$(device_serials)"
  count="$(printf '%s\n' "$serials" | grep -c . || true)"
  if [ "$count" -eq 1 ]; then
    printf '%s\n' "$serials"
    return 0
  fi
  echo "== adb devices -l ==" >&2
  adb_devices_raw >&2
  if [ "$count" -eq 0 ]; then
    echo "未发现已授权的设备。请先按 hint 完成 USB / 无线调试连接（若显示 unauthorized，请在手机上允许调试）。" >&2
    return 2
  fi
  echo "发现多台设备，请用 --serial 指定其中一台（或设 ANDROID_SERIAL）：" >&2
  printf '%s\n' "$serials" >&2
  return 2
}

cmd="${1:-help}"
if [ $# -gt 0 ]; then shift; fi
need_value() {
  # $1 = 当前剩余位置参数个数；缺值直接退出，避免 shift 2 失败后原地死循环。
  if [ "$1" -lt 2 ] || [ -z "${2:-}" ]; then
    echo "错误：选项缺少参数值（用 help 看用法）" >&2
    usage >&2
    exit 2
  fi
}
while [ $# -gt 0 ]; do
  case "$1" in
    --serial|-s) need_value $# "${2:-}"; SERIAL="$2"; shift 2 ;;
    --pkg) need_value $# "${2:-}"; PKG="$2"; shift 2 ;;
    --expect) need_value $# "${2:-}"; EXPECT="$2"; shift 2 ;;
    --target) need_value $# "${2:-}"; TARGET="$2"; shift 2 ;;
    --out) need_value $# "${2:-}"; OUT="$2"; shift 2 ;;
    -h|--help) cmd="help"; shift ;;
    *)
      if [ "$cmd" = "pair" ] || [ "$cmd" = "connect" ]; then
        TARGET="${TARGET:-$1}"; shift
      else
        echo "未知参数：$1（用 help 看用法）" >&2; usage >&2; exit 2
      fi
      ;;
  esac
done

case "$cmd" in
  help) usage; exit 0 ;;
  hint) print_hint; exit 0 ;;
  remind) print_remind; exit 0 ;;
esac

find_adb || exit $?

case "$cmd" in
  status)
    echo "ADB=$ADB"
    echo "== adb devices -l =="
    adb_devices_raw
    serial="$(resolve_serial)" || exit $?
    echo "== device (serial=$serial) =="
    adb_s() { "$ADB" -s "$serial" "$@"; }
    printf 'manufacturer=%s\n' "$(adb_s shell getprop ro.product.manufacturer 2>/dev/null | tr -d '\r')"
    printf 'model=%s\n' "$(adb_s shell getprop ro.product.model 2>/dev/null | tr -d '\r')"
    printf 'android=%s\n' "$(adb_s shell getprop ro.build.version.release 2>/dev/null | tr -d '\r')"
    printf 'sdk=%s\n' "$(adb_s shell getprop ro.build.version.sdk 2>/dev/null | tr -d '\r')"
    printf 'miui=%s\n' "$(adb_s shell getprop ro.miui.ui.version.name 2>/dev/null | tr -d '\r')"
    echo "== package ($PKG) =="
    dump="$(adb_s shell dumpsys package "$PKG" 2>&1 | tr -d '\r')"
    if section="$(printf '%s\n' "$dump" | package_section)"; then
      printf '%s\n' "$section" | grep -E 'versionName=|versionCode=|firstInstallTime=|lastUpdateTime=|codePath=' | head -8
    else
      echo "NOT INSTALLED ($PKG)"
    fi
    echo
    print_remind
    exit 0
    ;;
  verify-version)
    serial="$(resolve_serial)" || exit $?
    dump="$("$ADB" -s "$serial" shell dumpsys package "$PKG" 2>&1 | tr -d '\r')"
    if ! section="$(printf '%s\n' "$dump" | package_section)"; then
      echo "FAIL: 找不到精确的 Package [$PKG] 段（未安装或 dumpsys 输出异常，serial=$serial）" >&2
      exit 1
    fi
    ver="$(printf '%s\n' "$section" | sed -n 's/.*versionName=\([^ ]*\).*/\1/p' | head -n 1)"
    code="$(printf '%s\n' "$section" | sed -n 's/.*versionCode=\([0-9][0-9]*\).*/\1/p' | head -n 1)"
    if [ -z "$ver" ]; then
      echo "FAIL: $PKG 段内读不到 versionName（serial=$serial）" >&2
      exit 1
    fi
    echo "installed: pkg=$PKG versionName=$ver versionCode=$code serial=$serial"
    if [ -n "$EXPECT" ]; then
      if [ "$ver" != "$EXPECT" ]; then
        echo "MISMATCH: expected=$EXPECT installed=$ver" >&2
        exit 1
      fi
      echo "OK: versionName matches $EXPECT"
    fi
    exit 0
    ;;
  pull)
    serial="$(resolve_serial)" || exit $?
    safe="$(printf '%s' "$serial" | tr ':/' '__')"
    stamp="$(date +%Y%m%d-%H%M%S)"
    out="${OUT:-$ROOT/work/device-artifacts/${safe}-${stamp}}"
    mkdir -p "$out"
    adb_s() { "$ADB" -s "$serial" "$@"; }
    failed=0
    bad() { echo "WARN: $*" >&2; failed=1; }

    if ! adb_s shell true >/dev/null 2>&1; then
      echo "FAIL: 设备不可达（serial=$serial）" >&2
      exit 1
    fi

    if ! manufacturer="$(adb_s shell getprop ro.product.manufacturer 2>/dev/null | tr -d '\r')"; then bad "getprop manufacturer failed"; fi
    if ! model="$(adb_s shell getprop ro.product.model 2>/dev/null | tr -d '\r')"; then bad "getprop model failed"; fi
    if ! android="$(adb_s shell getprop ro.build.version.release 2>/dev/null | tr -d '\r')"; then bad "getprop android failed"; fi
    if ! sdk="$(adb_s shell getprop ro.build.version.sdk 2>/dev/null | tr -d '\r')"; then bad "getprop sdk failed"; fi
    if ! miui="$(adb_s shell getprop ro.miui.ui.version.name 2>/dev/null | tr -d '\r')"; then bad "getprop miui failed"; fi
    [ -n "${model:-}" ] || bad "model empty"
    {
      echo "serial=$serial"
      echo "pkg=$PKG"
      echo "captured_at=$(date '+%Y-%m-%d %H:%M:%S %z' 2>/dev/null || date)"
      echo "manufacturer=${manufacturer:-}"
      echo "model=${model:-}"
      echo "android=${android:-}"
      echo "sdk=${sdk:-}"
      echo "miui=${miui:-}"
    } > "$out/device.txt"

    if ! adb_s shell dumpsys package "$PKG" 2>/dev/null | tr -d '\r' > "$out/package.txt"; then bad "dumpsys package failed"; fi
    [ -s "$out/package.txt" ] || bad "package.txt empty"
    if ! adb_s shell dumpsys alarm 2>/dev/null | tr -d '\r' > "$out/alarm.txt"; then bad "dumpsys alarm failed"; fi
    [ -s "$out/alarm.txt" ] || bad "alarm.txt empty"
    if ! adb_s shell dumpsys activity activities 2>/dev/null | tr -d '\r' > "$out/activity.txt"; then bad "dumpsys activity failed"; fi
    [ -s "$out/activity.txt" ] || bad "activity.txt empty"
    if ! adb_s shell dumpsys window 2>/dev/null | tr -d '\r' > "$out/window.raw.txt"; then bad "dumpsys window failed"; fi
    grep -E 'mCurrentFocus|mFocusedApp' "$out/window.raw.txt" > "$out/window.txt" 2>/dev/null || true
    rm -f "$out/window.raw.txt"

    echo "抓取 logcat（可能含个人数据，勿外传）..." >&2
    if ! adb_s logcat -d -v threadtime 2>/dev/null | tr -d '\r' > "$out/logcat.txt"; then bad "logcat failed"; fi
    [ -s "$out/logcat.txt" ] || bad "logcat.txt empty"

    # 截图直接落本地（exec-out），不在设备 /sdcard 写临时文件。
    if ! adb_s exec-out screencap -p > "$out/screen.png" 2>/dev/null || [ ! -s "$out/screen.png" ]; then
      rm -f "$out/screen.png"
      bad "screenshot failed or empty"
    fi

    if [ "$failed" -ne 0 ]; then
      echo "FAIL: 抓取不完整（详见 WARN），OUT=$out" >&2
      ls -lh "$out" 2>/dev/null >&2 || true
      exit 1
    fi
    echo "OUT=$out"
    ls -lh "$out" 2>/dev/null || true
    exit 0
    ;;
  pair)
    if [ -z "$TARGET" ]; then
      echo "用法：bash scripts/device/device-tool.sh pair <HOST:PAIR_PORT>" >&2
      exit 2
    fi
    echo "提示：仅在私有网络/Tailscale 内配对；配对码一次性且会过期；不要截图外传。" >&2
    "$ADB" pair "$TARGET"
    exit $?
    ;;
  connect)
    if [ -z "$TARGET" ]; then
      echo "用法：bash scripts/device/device-tool.sh connect <HOST:CONNECT_PORT>" >&2
      exit 2
    fi
    echo "提示：Tailscale 场景用手机 100.x 地址与手机显示的连接端口；不要暴露 5555 到公网。" >&2
    "$ADB" connect "$TARGET" || exit $?
    echo "== adb devices -l =="
    adb_devices_raw
    exit 0
    ;;
  *)
    echo "未知命令：$cmd" >&2
    usage >&2
    exit 2
    ;;
esac
