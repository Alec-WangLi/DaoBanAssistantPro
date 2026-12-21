# scripts/test_release_gates.ps1
#
# release.ps1 的 B1（第 8 步 latest.json 提交/推送查退出码）与 B4（签名闸门内置证书
# SHA-256 常量）的守卫测试。用法：pwsh -NoProfile -File scripts/test_release_gates.ps1
#
# 行为验证用「把第 8 步那一块源码原样抽出来、放进临时 git 仓库真跑」的办法，
# 不碰真正的发布流程（不建 Release、不碰 dist/ 与 GitHub）。
$ErrorActionPreference = 'Stop'

$root = Split-Path $PSScriptRoot -Parent
$releasePath = Join-Path $root 'scripts\release.ps1'
$src = [System.IO.File]::ReadAllText($releasePath)

$failures = New-Object System.Collections.Generic.List[string]
function Check([bool]$cond, [string]$msg) {
    if (-not $cond) { $script:failures.Add($msg) }
}

# ---------- 0. 语法解析（0 error） ----------
$parseErrors = $null
[void][System.Management.Automation.Language.Parser]::ParseFile($releasePath, [ref]$null, [ref]$parseErrors)
Check ($parseErrors.Count -eq 0) "release.ps1 有语法错误：$($parseErrors | Out-String)"

# ---------- B4. 签名闸门 ----------
$expected = '265d09b28fd06b1985b7a091adebd7ae978ee5763e7708b5afac71efcedce893'
Check ($src -match ("\`$expectedCertSha256\s*=\s*'" + $expected + "'")) 'B4: 缺 $expectedCertSha256 常量（或值不对）'
Check ($src -match '\$apkDigest\.ToLowerInvariant\(\)\s*-ne\s*\$expectedCertSha256') 'B4: 签名校验没有把 APK 摘要与 $expectedCertSha256 比对'

# 用真值/假值演练比较表达式本身（大小写、冒号归一）
$realUpper = '26:5D:09:B2:8F:D0:6B:19:85:B7:A0:91:AD:EB:D7:AE:97:8E:E5:76:3E:77:08:B5:AF:AC:71:EF:CE:DC:E8:93' -replace ':', ''
Check (($realUpper.ToLowerInvariant() -ne $expected) -eq $false) 'B4: 真证书摘要（大写无冒号）应等于常量'
Check (('deadbeef' -ne $expected) -eq $true) 'B4: 假摘要应判为不一致'

# ---------- B1. 第 8 步 ----------
$m = [regex]::Match($src, '(?s)\$dirty = @\(git status --porcelain -- latest\.json\)(.*?)# ---- 8b\.')
Check $m.Success 'B1: 找不到第 8 步 latest.json 提交块'
if ($m.Success) {
    $block = $m.Value
    Check ($block -match 'git add latest\.json[\s\S]*?if \(\$LASTEXITCODE -ne 0\)') 'B1: git add 后缺退出码检查'
    Check ($block -match 'git commit -m [\s\S]*?if \(\$LASTEXITCODE -ne 0\)') 'B1: git commit 后缺退出码检查'
    Check ($block -match 'git push origin HEAD\s*\r?\n\s*if \(\$LASTEXITCODE -ne 0\)') 'B1: git push 后缺退出码检查'
    Check ($block -match 'git diff --cached --quiet') 'B1: 缺「无暂存改动就跳过提交」的判断'

    # 行为：在临时仓库里真跑这一块
    $tmp = Join-Path ([System.IO.Path]::GetTempPath()) ('release-gate-' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $tmp | Out-Null
    $oldLoc = Get-Location
    $oldEap = $ErrorActionPreference
    try {
        $bare = Join-Path $tmp 'origin.git'
        $repo = Join-Path $tmp 'work'
        & git init --bare -q $bare 2>$null | Out-Null
        & git init -q $repo 2>$null | Out-Null
        & git -C $repo config user.email 't@example.com' 2>$null | Out-Null
        & git -C $repo config user.name 't' 2>$null | Out-Null
        $manifest = Join-Path $repo 'latest.json'
        [System.IO.File]::WriteAllText($manifest, '{"version":"0.0.1"}', [System.Text.UTF8Encoding]::new($false))
        & git -C $repo add latest.json 2>$null | Out-Null
        & git -C $repo commit -q -m 'init' 2>$null | Out-Null
        & git -C $repo remote add origin $bare 2>$null | Out-Null
        & git -C $repo push -q origin HEAD 2>$null | Out-Null
        $countBefore = @(& git -C $repo rev-list --count HEAD 2>$null)[0]

        $Version = '9.9.9'
        $manifestPath = $manifest
        $root = $repo
        $sb = [scriptblock]::Create($block)
        Set-Location $repo
        $ErrorActionPreference = 'Continue'

        # 1) 有改动 → 提交并推送到 origin
        [System.IO.File]::WriteAllText($manifest, '{"version":"9.9.9"}', [System.Text.UTF8Encoding]::new($false))
        & $sb *> $null
        $countAfter = @(& git -C $repo rev-list --count HEAD 2>$null)[0]
        Check ($countAfter -eq ([int]$countBefore + 1)) "B1 行为: 有改动时应新增 1 个提交（前 $countBefore 后 $countAfter）"
        $lastMsg = @(& git -C $repo log -1 --format=%s 2>$null)[0]
        # 输出被 8-bit 控制台代码页转码过，只比 ASCII 前缀与版本号（不把中文拿去比）。
        Check ($lastMsg -like 'chore(release):*v9.9.9*') "B1 行为: 提交信息不对（$lastMsg）"
        $localHead = @(& git -C $repo rev-parse HEAD 2>$null)[0]
        $remoteHead = @(& git -C $bare rev-parse HEAD 2>$null)[0]
        Check ($localHead -eq $remoteHead) 'B1 行为: 提交后应已推送到 origin'

        # 2) 无改动 → 跳过提交
        $before = @(& git -C $repo rev-list --count HEAD 2>$null)[0]
        & $sb *> $null
        $after = @(& git -C $repo rev-list --count HEAD 2>$null)[0]
        Check ($after -eq $before) "B1 行为: latest.json 无改动时不应产生新提交（前 $before 后 $after）"

        # 3) 推送失败 → 必须 throw（不能静默打印成功）
        & git -C $repo remote set-url origin (Join-Path $tmp 'missing.git') 2>$null | Out-Null
        [System.IO.File]::WriteAllText($manifest, '{"version":"9.9.10"}', [System.Text.UTF8Encoding]::new($false))
        $threw = $false
        try { & $sb *> $null } catch { $threw = $true }
        Check $threw 'B1 行为: git push 失败时必须 throw'
    } catch {
        Check $false "B1 行为测试自身异常：$_"
    } finally {
        Set-Location $oldLoc
        $ErrorActionPreference = $oldEap
        Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
    }
}

if ($failures.Count -gt 0) {
    Write-Host "FAIL（$($failures.Count)）"
    foreach ($f in $failures) { Write-Host "  - $f" }
    exit 1
}
Write-Host 'PASS: release.ps1 语法 OK；B1 第 8 步退出码检查 + 行为（成功提交/无改动跳过/推送失败 throw）；B4 证书指纹常量与比较'
exit 0
