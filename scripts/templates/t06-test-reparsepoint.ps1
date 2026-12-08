# 模板 6：test-reparsepoint（v2.2.3，区分 Junction/SymbolicLink/断裂链接/云占位符；支持直接运行与点源加载）
# 用法：
#   .\t06-test-reparsepoint.ps1 -Path "D:\Apps\Example"
#   . .\t06-test-reparsepoint.ps1; Test-ReparsePoint "D:\Apps\Example"
param(
    [string]$Path
)

function Test-ReparsePoint {
    param([string]$Path)
    if ([string]::IsNullOrWhiteSpace($Path) -or -not (Test-Path -LiteralPath $Path)) { return $false }
    $item = Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
    if (-not $item) { return $false }
    if (-not ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return $false }

    $linkType = [string]$item.LinkType
    $targets = @($item.Target | Where-Object { $_ })
    $targetStr = if ($targets.Count -gt 0) { $targets -join ', ' } else { '' }

    if ($linkType -in @('Junction', 'SymbolicLink', 'SymbolicLinkDirectory', 'HardLink') -or $targetStr) {
        $primary = if ($targets.Count -gt 0) { [string]$targets[0] } else { '' }
        $exists = if ($primary) { Test-Path -LiteralPath $primary } else { $false }
        if ($primary -and -not $exists) {
            Write-Host "[BROKEN-LINK] $Path -> $targetStr (目标已不存在；清理死链壳用 [IO.Directory]::Delete(`$p, `$false) 或 rmdir，PS 5.1 严禁 Remove-Item -Recurse)"
        } else {
            $tag = if ($linkType) { $linkType.ToUpperInvariant() } else { 'REPARSE-LINK' }
            Write-Host "[$tag] $Path -> $targetStr"
        }
    } else {
        # OneDrive / iCloud 等按需云文件根/占位目录也有 ReparsePoint 属性，但 LinkType 与 Target 均为空
        Write-Host "[REPARSE/CLOUD-PLACEHOLDER] $Path (非传统 Junction，可能是云文件占位目录，勿按死链删除)"
    }
    return $true
}

if ($MyInvocation.InvocationName -ne '.') {
    if ([string]::IsNullOrWhiteSpace($Path)) {
        Write-Host '用法：.\t06-test-reparsepoint.ps1 -Path <目录路径>（或先 . .\t06-test-reparsepoint.ps1 再调用 Test-ReparsePoint <路径>）'
    } else {
        $isRp = Test-ReparsePoint -Path $Path
        if (-not $isRp) {
            if (Test-Path -LiteralPath $Path) {
                Write-Host "[NORMAL] $Path (普通目录/文件，非 ReparsePoint)"
            } else {
                Write-Host "[ABSENT] $Path (路径不存在)"
            }
        }
    }
}
