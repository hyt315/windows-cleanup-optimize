# 模板 13：baseline-memory（v2.2.2，补充 SysMain / Memory Compression / DisablePagingExecutive 检查）
# 用法见 references/scan-scripts.md 第 13 节。

# 实时内存状态
New-Item -ItemType Directory -Path "$env:TEMP\wco" -Force | Out-Null   # v2.0：输出统一放 %TEMP%\wco
$mem = Get-CimInstance Win32_OperatingSystem
$totalGB = [math]::Round($mem.TotalVisibleMemorySize / 1MB, 2)
$freeGB = [math]::Round($mem.FreePhysicalMemory / 1MB, 2)
$usedGB = $totalGB - $freeGB
$usedPct = [math]::Round($usedGB / $totalGB * 100, 1)
Write-Host "物理内存: 总 $totalGB GB / 可用 $freeGB GB / 已用 $usedGB GB ($usedPct%)"

# SysMain / 内存压缩 / 内核换页配置（只读排查常见“优化脚本”反噬）
$sysMain = Get-Service -Name 'SysMain' -ErrorAction SilentlyContinue
$mcProc = Get-Process -Name 'Memory Compression' -ErrorAction SilentlyContinue
$mmReg = Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management' -ErrorAction SilentlyContinue
$dpe = if ($mmReg) { $mmReg.DisablePagingExecutive } else { $null }
$mmAgentComp = $null
try { $mmAgentComp = (Get-MMAgent -ErrorAction Stop).MemoryCompression } catch { $mmAgentComp = $null }

$sysMainDesc = if ($sysMain) { "$($sysMain.Status) ($($sysMain.StartType))" } else { '未知' }
$mcDesc = if ($null -ne $mmAgentComp) { "MMAgent=$mmAgentComp" } elseif ($mcProc) { 'Running' } else { '未运行' }
Write-Host "SysMain: $sysMainDesc | 内存压缩: $mcDesc | DisablePagingExecutive: $(if ($null -ne $dpe) { $dpe } else { '未知' })"
if (($sysMain -and $sysMain.StartType -eq 'Disabled') -or ($dpe -eq 1) -or ($mmAgentComp -eq $false)) {
    Write-Host "[关注] 检测到 SysMain 禁用 / DisablePagingExecutive=1 / 内存压缩停摆：16 GB 及以下现代 SSD 机器可能出现切窗卡顿与可用内存虚紧；恢复后若当前会话热启 SysMain 报 7023（参数错误），重启一次即可初始化。" -ForegroundColor Yellow
}

# Top 10 内存占用进程
Get-Process | Sort-Object WorkingSet -Descending | Select-Object -First 10 |
    Format-Table Name, Id, @{N='WS_MB';E={[math]::Round($_.WorkingSet/1MB,1)}} -AutoSize

# 提交字节（虚拟内存）
Get-Counter '\Memory\Committed Bytes' -ErrorAction SilentlyContinue | Select-Object -ExpandProperty CounterSamples |
    Select-Object CookedValue, Path

# 导出基线（用于泄漏检测对比）
$baselineFile = "$env:TEMP\wco\memory_baseline_$(Get-Date -Format 'yyyyMMdd_HHmmss').csv"
Get-Process | Select-Object Name, Id, @{N='WS_MB';E={[math]::Round($_.WorkingSet/1MB,1)}} |
    Export-Csv $baselineFile -NoTypeInformation
Write-Host "基线已记录: $baselineFile"
