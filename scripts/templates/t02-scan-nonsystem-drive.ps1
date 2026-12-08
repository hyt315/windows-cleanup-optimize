# 模板 2：scan-nonsystem-drive（从 references/scan-scripts.md 抽出，v2.2.3）
# 用法：
#   .\t02-scan-nonsystem-drive.ps1 -DriveLetter D   # 直接扫描非系统盘根目录
#   . .\t02-scan-nonsystem-drive.ps1; Measure-NonSystemDrive -DriveLetter E  # 也可点源调用
# v2.1.2：体积改用 Measure-WcoDirectory（不进 junction/符号链接，不重复计数）。
param(
    [string]$DriveLetter = 'D'
)
if (-not (Get-Module -Name 'Wco.Common')) {
    Import-Module (Join-Path $PSScriptRoot '..\lib\Wco.Common.psm1')
}

function Measure-NonSystemDrive {
    param([string]$DriveLetter = "D")
    $root = "${DriveLetter}:\"
    if (-not (Test-Path -LiteralPath $root)) { return }
    Get-ChildItem -LiteralPath $root -Directory -Force -ErrorAction SilentlyContinue | ForEach-Object {
        $m = Measure-WcoDirectory -Path $_.FullName
        [PSCustomObject]@{
            Name      = $_.Name
            SizeMB    = [math]::Round($m.Bytes / 1MB, 0)
            FullPath  = $_.FullName
            Hidden    = if ($_.Attributes -match 'Hidden') { 'Y' } else { 'N' }
            LastWrite = $_.LastWriteTime.ToString('yyyy-MM-dd')
        }
    } | Sort-Object SizeMB -Descending
}

if ($MyInvocation.InvocationName -ne '.') {
    Measure-NonSystemDrive -DriveLetter $DriveLetter | Format-Table -AutoSize
}
