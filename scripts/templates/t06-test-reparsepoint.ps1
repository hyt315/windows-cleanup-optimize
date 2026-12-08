# 模板 6：test-reparsepoint（v2.2.2，区分 Junction/SymbolicLink/断裂链接/云占位符）
# 用法见 references/scan-scripts.md 第 6 节。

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
