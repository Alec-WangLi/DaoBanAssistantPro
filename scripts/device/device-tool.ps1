# scripts/device/device-tool.ps1
#
# Helper for real-device checks on Windows PowerShell 5.1 / PowerShell 7.
# It NEVER uninstalls, clears app data, writes device files, or restores backups
# (screenshots use adb exec-out; pair/connect only establish an adb connection).
# Self-test: bash scripts/device/test-device-tool.sh
# ASCII-only on purpose: PowerShell 5.1 mis-reads UTF-8 without BOM Chinese text.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File scripts\device\device-tool.ps1 hint
#   powershell -NoProfile -ExecutionPolicy Bypass -File scripts\device\device-tool.ps1 remind
#   powershell -NoProfile -ExecutionPolicy Bypass -File scripts\device\device-tool.ps1 status [-Serial SERIAL]
#   powershell -NoProfile -ExecutionPolicy Bypass -File scripts\device\device-tool.ps1 verify-version [-Serial SERIAL] [-Expect X.Y.Z]
#   powershell -NoProfile -ExecutionPolicy Bypass -File scripts\device\device-tool.ps1 pull [-Serial SERIAL] [-Out DIR]
#   powershell -NoProfile -ExecutionPolicy Bypass -File scripts\device\device-tool.ps1 pair -Target HOST:PAIR_PORT
#   powershell -NoProfile -ExecutionPolicy Bypass -File scripts\device\device-tool.ps1 connect -Target HOST:CONNECT_PORT
#
# Not run against a real phone as of 2026-12-23 (batch 4): syntax + hint/remind + no-device branch only.

[CmdletBinding()]
param(
  [Parameter(Position = 0)][string]$Command = "help",
  [Parameter(Position = 1)][string]$Target = "",
  [string]$Serial = $env:ANDROID_SERIAL,
  [string]$Pkg = "com.daoban.shiftassistantpro",
  [string]$Expect = "",
  [string]$Out = ""
)

$ErrorActionPreference = "Stop"
$Root = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$script:AdbPath = $null

function Find-Adb {
  if ($script:AdbPath) { return $script:AdbPath }
  if ($env:ADB) {
    if (Get-Command $env:ADB -ErrorAction SilentlyContinue) { $script:AdbPath = $env:ADB; return $script:AdbPath }
    if (Test-Path $env:ADB) { $script:AdbPath = $env:ADB; return $script:AdbPath }
  }
  $cmd = Get-Command adb -ErrorAction SilentlyContinue
  if ($cmd) { $script:AdbPath = $cmd.Source; return $script:AdbPath }
  $candidates = @(
    (Join-Path $Root "toolchain\android-sdk\platform-tools\adb.exe"),
    (Join-Path $Root "toolchain/android-sdk/platform-tools/adb.exe")
  )
  foreach ($c in $candidates) {
    if (Test-Path $c) { $script:AdbPath = $c; return $script:AdbPath }
  }
  throw "adb not found. Add Android SDK platform-tools to PATH, or set ADB to adb.exe."
}

function Invoke-Adb {
  param([string[]]$AdbArgs = @())
  $adb = Find-Adb
  $old = $ErrorActionPreference
  $ErrorActionPreference = "Continue"
  try {
    $lines = & $adb @AdbArgs 2>&1 | ForEach-Object { "$_" }
    $code = $LASTEXITCODE
  } finally {
    $ErrorActionPreference = $old
  }
  return @{ Output = @($lines); Code = $code }
}

function Get-AdbText {
  param([string[]]$AdbArgs = @())
  $r = Invoke-Adb -AdbArgs $AdbArgs
  return (($r.Output -join "`n").Trim())
}

# Return only the exact "Package [<pkg>]" section, so a .debug or similarly
# prefixed package can never be mistaken for the target package.
function Get-PackageSection {
  param([string]$Dump, [string]$Package)
  $marker = "Package [$Package]"
  $in = $false
  $found = $false
  $section = @()
  foreach ($line in ($Dump -split "`n")) {
    if ($line.Contains($marker)) { $in = $true; $found = $true; continue }
    if ($in -and $line.Contains("Package [")) { $in = $false; continue }
    if ($in) { $section += $line }
  }
  if (-not $found) { return $null }
  return ($section -join "`n")
}

function Get-DeviceSerials {
  $r = Invoke-Adb -AdbArgs @("devices", "-l")
  $serials = @()
  foreach ($line in $r.Output) {
    if ($line -match '^(\S+)\s+device(\s|$)') { $serials += $Matches[1] }
  }
  return @($serials)
}

function Resolve-Serial {
  if ($Serial) { return $Serial }
  $serials = @(Get-DeviceSerials)
  if ($serials.Count -eq 1) { return $serials[0] }
  Write-Host "== adb devices -l =="
  Write-Host (Get-AdbText -AdbArgs @("devices", "-l"))
  if ($serials.Count -eq 0) {
    Write-Host "No authorized device found. Follow 'hint' to connect over USB or wireless debugging (unauthorized = allow debugging on the phone)." -ForegroundColor Yellow
    exit 2
  }
  Write-Host "Multiple devices found. Pass -Serial <serial> (or set ANDROID_SERIAL):" -ForegroundColor Yellow
  foreach ($s in $serials) { Write-Host "  $s" }
  exit 2
}

function Show-Hint {
  @"
== Remote device chain (Redmi wireless ADB + Tailscale + scrcpy) ==

1) Install Tailscale on PC and spare Redmi, sign in to the same tailnet, and confirm both
   100.x addresses are reachable.
2) Phone: enable Developer options and turn on USB debugging + Wireless debugging
   (on Xiaomi also enable USB debugging (Security settings); otherwise scrcpy may hit INJECT_EVENTS).
   For alarm checks, enable MIUI 'Background pop-up' and 'Lock screen display' as prompted in Me -> Permissions.
3) Phone: Wireless debugging -> Pair device with pairing code. Note IP, port and pairing code:
     .\scripts\device\device-tool.ps1 pair -Target <phone-ip-or-tailscale-ip>:<pair-port>
   Pairing port and connect port may differ; the pairing code is one-time and expires.
   Android docs assume the same wireless network. Tailscale is a VPN virtual network and mDNS may not
   cross it; if auto-discovery fails, use the phone's 100.x address and the connect port shown on the
   phone / by 'adb mdns track-services --proto-text'. This combination is NOT tested on a real phone here.
4) Connect and inspect:
     .\scripts\device\device-tool.ps1 connect -Target <phone-ip-or-tailscale-ip>:<connect-port>
     .\scripts\device\device-tool.ps1 status
5) Mirror/control (download scrcpy only from official GitHub Releases):
     scrcpy --serial=<phone-ip-or-tailscale-ip>:<port>
6) Legacy path (lost after reboot; no pairing-code protection; private network only):
     USB once -> adb tcpip 5555 -> unplug -> adb connect <phone-ip>:5555

== Security ==
- Never port-forward 5555 to the public internet. Prefer Android 11+ TLS wireless debugging on LAN/Tailscale.
- Tailscale ACL defaults to allow-all when no 'acls' section exists; restrict access to your PC -> test phone port.
- Do not share pairing codes. Forget the workstation on the phone when done.
- logcat / screenshots / backups may contain personal data; keep them in local work/ and redact before posting.
"@ | Write-Host
}

function Show-Remind {
  @"
== Before installing / importing a backup ==
1) In the app: Me -> Data backup -> Export backup (.dshbackup). Copy it to the PC and record SHA-256.
2) Record package, versionName, versionCode and signature (status / verify-version).
3) Overwrite installs require the same signing key. On INSTALL_FAILED_UPDATE_INCOMPATIBLE do NOT uninstall.
4) Never install renamed measurement packages or run flutter drive on the primary phone
   (it can uninstall the official package; see docs/decisions/perf-testing.md).
5) After testing: restore the user backup, remove test alarms/todos, restore system font/language,
   and confirm the official package is still installed.
"@ | Write-Host
}

function Show-Status {
  Write-Host "ADB=$(Find-Adb)"
  Write-Host "== adb devices -l =="
  Write-Host (Get-AdbText -AdbArgs @("devices", "-l"))
  $s = Resolve-Serial
  Write-Host "== device (serial=$s) =="
  Write-Host ("manufacturer=" + (Get-AdbText -AdbArgs @("-s", $s, "shell", "getprop", "ro.product.manufacturer")))
  Write-Host ("model=" + (Get-AdbText -AdbArgs @("-s", $s, "shell", "getprop", "ro.product.model")))
  Write-Host ("android=" + (Get-AdbText -AdbArgs @("-s", $s, "shell", "getprop", "ro.build.version.release")))
  Write-Host ("sdk=" + (Get-AdbText -AdbArgs @("-s", $s, "shell", "getprop", "ro.build.version.sdk")))
  Write-Host ("miui=" + (Get-AdbText -AdbArgs @("-s", $s, "shell", "getprop", "ro.miui.ui.version.name")))
  Write-Host "== package ($Pkg) =="
  $dump = Get-AdbText -AdbArgs @("-s", $s, "shell", "dumpsys", "package", $Pkg)
  $section = Get-PackageSection -Dump $dump -Package $Pkg
  if ($null -ne $section) {
    $lines = @($section -split "`n" | Where-Object { $_ -match 'versionName=|versionCode=|firstInstallTime=|lastUpdateTime=|codePath=' })
    $lines | Select-Object -First 8 | ForEach-Object { Write-Host $_ }
  } else {
    Write-Host "NOT INSTALLED ($Pkg)"
  }
  Write-Host ""
  Show-Remind
}

function Verify-Version {
  $s = Resolve-Serial
  $dump = Get-AdbText -AdbArgs @("-s", $s, "shell", "dumpsys", "package", $Pkg)
  $section = Get-PackageSection -Dump $dump -Package $Pkg
  if ($null -eq $section) {
    Write-Host "FAIL: exact Package [$Pkg] section not found (not installed or dumpsys anomaly, serial=$s)" -ForegroundColor Red
    exit 1
  }
  $ver = ""
  $code = ""
  if ($section -match 'versionName=([^\s]+)') { $ver = $Matches[1] }
  if ($section -match 'versionCode=(\d+)') { $code = $Matches[1] }
  if (-not $ver) {
    Write-Host "FAIL: versionName not found inside Package [$Pkg] section (serial=$s)" -ForegroundColor Red
    exit 1
  }
  Write-Host "installed: pkg=$Pkg versionName=$ver versionCode=$code serial=$s"
  if ($Expect) {
    if ($ver -ne $Expect) {
      Write-Host "MISMATCH: expected=$Expect installed=$ver" -ForegroundColor Red
      exit 1
    }
    Write-Host "OK: versionName matches $Expect"
  }
}

function Save-Text {
  param([string]$Path, [string]$Text)
  Set-Content -Path $Path -Value $Text -Encoding UTF8
}

function Save-AdbTextFile {
  param([string]$Path, [string[]]$AdbArgs = @(), [switch]$RequireNonEmpty)
  $r = Invoke-Adb -AdbArgs $AdbArgs
  $text = ($r.Output -join "`n")
  if ($r.Code -ne 0) {
    Write-Host ("WARN: adb failed (exit=" + $r.Code + "): " + ($AdbArgs -join " ")) -ForegroundColor Yellow
    $script:PullFailed = $true
  }
  if ($RequireNonEmpty -and -not $text.Trim()) {
    Write-Host ("WARN: empty output: " + ($AdbArgs -join " ")) -ForegroundColor Yellow
    $script:PullFailed = $true
  }
  Save-Text -Path $Path -Text $text
}

function Pull-Artifacts {
  $s = Resolve-Serial
  $safe = $s -replace '[:/]', '_'
  $stamp = Get-Date -Format "yyyyMMdd-HHmmss"
  if (-not $Out) { $Out = Join-Path $Root "work\device-artifacts\$safe-$stamp" }
  New-Item -ItemType Directory -Force -Path $Out | Out-Null
  $script:PullFailed = $false

  $probe = Invoke-Adb -AdbArgs @("-s", $s, "shell", "true")
  if ($probe.Code -ne 0) {
    Write-Host ("FAIL: device unreachable (serial=$s): " + ($probe.Output -join " ")) -ForegroundColor Red
    exit 1
  }

  $manufacturer = Get-AdbText -AdbArgs @("-s", $s, "shell", "getprop", "ro.product.manufacturer")
  $model = Get-AdbText -AdbArgs @("-s", $s, "shell", "getprop", "ro.product.model")
  $android = Get-AdbText -AdbArgs @("-s", $s, "shell", "getprop", "ro.build.version.release")
  $sdk = Get-AdbText -AdbArgs @("-s", $s, "shell", "getprop", "ro.build.version.sdk")
  $miui = Get-AdbText -AdbArgs @("-s", $s, "shell", "getprop", "ro.miui.ui.version.name")
  if (-not $model.Trim()) {
    Write-Host "WARN: model empty" -ForegroundColor Yellow
    $script:PullFailed = $true
  }
  $deviceLines = @(
    "serial=$s",
    "pkg=$Pkg",
    ("captured_at=" + (Get-Date -Format "yyyy-MM-dd HH:mm:ss")),
    ("manufacturer=" + $manufacturer),
    ("model=" + $model),
    ("android=" + $android),
    ("sdk=" + $sdk),
    ("miui=" + $miui)
  )
  Save-Text -Path (Join-Path $Out "device.txt") -Text ($deviceLines -join "`n")

  Save-AdbTextFile -Path (Join-Path $Out "package.txt") -AdbArgs @("-s", $s, "shell", "dumpsys", "package", $Pkg) -RequireNonEmpty
  Save-AdbTextFile -Path (Join-Path $Out "alarm.txt") -AdbArgs @("-s", $s, "shell", "dumpsys", "alarm") -RequireNonEmpty
  Save-AdbTextFile -Path (Join-Path $Out "activity.txt") -AdbArgs @("-s", $s, "shell", "dumpsys", "activity", "activities") -RequireNonEmpty

  $winRaw = Invoke-Adb -AdbArgs @("-s", $s, "shell", "dumpsys", "window")
  if ($winRaw.Code -ne 0) {
    Write-Host ("WARN: dumpsys window failed (exit=" + $winRaw.Code + ")") -ForegroundColor Yellow
    $script:PullFailed = $true
  }
  $winLines = @($winRaw.Output | Where-Object { $_ -match 'mCurrentFocus|mFocusedApp' })
  Save-Text -Path (Join-Path $Out "window.txt") -Text ($winLines -join "`n")

  Write-Host "Capturing logcat (may contain personal data)..."
  Save-AdbTextFile -Path (Join-Path $Out "logcat.txt") -AdbArgs @("-s", $s, "logcat", "-d", "-v", "threadtime") -RequireNonEmpty

  # Screenshot via adb exec-out directly to a local file. Start-Process redirects the
  # process stdout as raw bytes (PowerShell 5.1 pipeline redirection would decode it as text).
  $shotPath = Join-Path $Out "screen.png"
  $errPath = Join-Path $Out "screen.err.txt"
  $shotOk = $false
  try {
    $p = Start-Process -FilePath (Find-Adb) -ArgumentList @("-s", $s, "exec-out", "screencap", "-p") -RedirectStandardOutput $shotPath -RedirectStandardError $errPath -NoNewWindow -Wait -PassThru
    if ($p.ExitCode -eq 0 -and (Test-Path $shotPath) -and ((Get-Item $shotPath).Length -gt 0)) {
      $shotOk = $true
    } else {
      Write-Host ("WARN: screenshot failed (exit=" + $p.ExitCode + ")") -ForegroundColor Yellow
    }
  } catch {
    Write-Host ("WARN: screenshot error: " + $_.Exception.Message) -ForegroundColor Yellow
  }
  if (-not $shotOk) {
    if (Test-Path $shotPath) { Remove-Item $shotPath -Force -ErrorAction SilentlyContinue }
    $script:PullFailed = $true
  }
  if (Test-Path $errPath) { Remove-Item $errPath -Force -ErrorAction SilentlyContinue }

  if ($script:PullFailed) {
    Write-Host "FAIL: artifact capture incomplete (see WARN above), OUT=$Out" -ForegroundColor Red
    Get-ChildItem $Out | Select-Object Name, Length | Format-Table -AutoSize | Out-String | Write-Host
    exit 1
  }
  Write-Host "OUT=$Out"
  Get-ChildItem $Out | Select-Object Name, Length | Format-Table -AutoSize | Out-String | Write-Host
}

function Invoke-PairOrConnect {
  param([string]$Mode)
  if (-not $Target) {
    Write-Host "Usage: .\scripts\device\device-tool.ps1 $Mode -Target <HOST:PORT>" -ForegroundColor Red
    exit 2
  }
  $adb = Find-Adb
  $code = 1
  $old = $ErrorActionPreference
  $ErrorActionPreference = "Continue"
  try {
    if ($Mode -eq "pair") {
      Write-Host "Private network / Tailscale only. Pairing code is one-time and expires; do not share screenshots."
      & $adb pair $Target
      $code = $LASTEXITCODE
    } else {
      Write-Host "Use the phone's Tailscale 100.x address and connect port; never expose 5555 publicly."
      & $adb connect $Target
      $code = $LASTEXITCODE
      # Capture connect's exit code BEFORE listing devices; devices -l can succeed
      # even when connect failed and would otherwise overwrite $LASTEXITCODE.
      & $adb devices -l | Out-Host
    }
  } finally {
    $ErrorActionPreference = $old
  }
  exit $code
}

switch ($Command.ToLower()) {
  "help" {
@"
Usage: .\scripts\device\device-tool.ps1 <command> [options]

Commands:
  hint                      Print Redmi wireless debugging + Tailscale + scrcpy steps and security notes
  remind                    Print backup / restore reminders
  status                    List devices, Android version, installed package and version
  verify-version            Check installed versionName (exit 1 on mismatch with -Expect)
  pull                      Pull screenshot, logcat, package/alarm/activity info to work\device-artifacts\
  pair                      Call adb pair (use -Target HOST:PAIR_PORT; code is prompted interactively)
  connect                   Call adb connect (use -Target HOST:CONNECT_PORT)
  help                      Show this help

Options:
  -Serial SERIAL            Target device (also ANDROID_SERIAL)
  -Pkg NAME                 Package name (default com.daoban.shiftassistantpro)
  -Expect X.Y.Z             verify-version only: expected versionName
  -Out DIR                  pull only: output directory
  -Target HOST:PORT         pair / connect target
"@ | Write-Host
    exit 0
  }
  "hint" { Show-Hint; exit 0 }
  "remind" { Show-Remind; exit 0 }
}

try {
  $null = Find-Adb
} catch {
  Write-Host ("ERROR: " + $_.Exception.Message) -ForegroundColor Red
  exit 127
}

switch ($Command.ToLower()) {
  "status" { Show-Status; exit 0 }
  "verify-version" { Verify-Version; exit 0 }
  "pull" { Pull-Artifacts; exit 0 }
  "pair" { Invoke-PairOrConnect -Mode "pair" }
  "connect" { Invoke-PairOrConnect -Mode "connect" }
  default {
    Write-Host "Unknown command: $Command" -ForegroundColor Red
    exit 2
  }
}
