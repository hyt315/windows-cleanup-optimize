# 自启动项审计与禁用（Startup Audit）

> 默认原则**"关开关、不删项"**：Run / 启动文件夹走 `Set-WcoStartupApproved`（等同任务管理器开关），计划任务走 `Disable-WcoScheduledTask`，服务走 `Set-WcoServiceStartType`。先演练、确认后再 `-Apply`，`Export-WcoUndo` 生成回退脚本。

---

## 一、机制概览与审计模板（只读）

Windows 有 20+ 启动点（全清单见 `startup-mechanisms.md`）。日常主要治理：Run/RunOnce（HKCU/HKLM/WOW6432Node）、双启动文件夹、计划任务（登录/开机/空闲/解锁触发）、自动服务与商店 `StartupTask`。
- **StartupApproved 机制**：禁用不删 Run 值，只在 `...\Explorer\StartupApproved\{Run,Run32,StartupFolder}` 写 12 字节值（首字节偶数 **`02`/`06` = 启用**，奇数 **`03`/`07` = 禁用**，缺省即启用），审计必读它否则会误报已关项。
- **审计入口**：T10（常规 Run/启动文件夹 + StartupApproved 状态 + 任务）、T24（17 类扩展自启、隐藏任务、WMI、驱动、**第 17 节隐藏 MSIX 唤醒组件**；非管理员报「未检查」绝不当干净）、T23（浏览器策略/代理/hosts/DNS/证书）、T19（快捷方式/WMI）、T11/T25（特征库匹配）与 Sysinternals Autoruns（兜底查全）。
- **现代 Windows 启动源**：Win11 `RestartApps`（设置 › 账户 › 登录选项关）、商店 `uap5:StartupTask`（设置 › 应用 › 启动关）、**隐藏 MSIX 唤醒组件**（`AppListEntry="none"` + `windows.backgroundTasks` + `runFullTrust`，T24 §17 检出：无依赖经同意卸载，防静默重装同步写 `HKCU\...\BackgroundAccessApplications\<PackageFamilyName>` `Disabled=1`/`DisabledByUser=1`）、OneDrive（设置取消开机启动）、小组件（任务栏设置关）、厂商 WPBT（只读说明不默认禁用）。

---

## 二、浏览器专项：Edge / Chrome 彻底关闭自启动

**先切开关层（浏览器设置 + Policies 防回写），再关执行层 Run 项**，否则重启/更新即被重写。**纠偏：Chrome 没有「启动提升 / Startup Boost」，那是 Edge 专属。**

1. **Microsoft Edge**：
   - UI：`edge://settings/system` 关「启动提升」与「后台运行」；`ms-settings:startupapps` 关 Edge；Win11 登录选项关"自动保存可重启应用"（`RestartApps` 致开机弹窗口）；`EdgeUpdate` 任务与 `msedgewebview2.exe`（桌面控件渲染）不影响自启，勿关。
   - **命令（演练 → 加 `-Apply` → `Export-WcoUndo`）**：
     ```powershell
     # 1) 策略层防写回（管理员；写入后设置页变灰锁定）
     Set-WcoRegistryValue -Key 'HKLM\SOFTWARE\Policies\Microsoft\Edge' -Name StartupBoostEnabled -Value 0 -Type DWord
     Set-WcoRegistryValue -Key 'HKLM\SOFTWARE\Policies\Microsoft\Edge' -Name BackgroundModeEnabled -Value 0 -Type DWord
     Set-WcoRegistryValue -Key 'HKLM\SOFTWARE\Policies\Microsoft\Edge' -Name LaunchEdgeOnWindowsStartupEnabled -Value 0 -Type DWord  # Edge 153+ 防开机弹窗
     # 2) 执行层禁用 AutoLaunch
     (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run').PSObject.Properties.Name |
         Where-Object { $_ -like 'MicrosoftEdgeAutoLaunch_*' } | ForEach-Object { Set-WcoStartupApproved -Name $_ -Scope HKCU-Run -Enabled $false }
     ```
     （用户不便点 UI 且无需管理员时，可在 `HKCU\Software\Microsoft\Edge` 补写同值作社区路径兜底。）
2. **Google Chrome**：
   - UI：`chrome://settings/system` 关「关闭 Google Chrome 后继续运行后台应用」；`GoogleUpdate`（`gupdate`/`gupdatem`）仅负责更新勿关。
   - **策略层 + 执行层（管理员，演练 → `-Apply` → `Export-WcoUndo`）**：
     ```powershell
     Set-WcoRegistryValue -Key 'HKLM\SOFTWARE\Policies\Google\Chrome' -Name BackgroundModeEnabled -Value 0 -Type DWord
     (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run').PSObject.Properties.Name |
         Where-Object { $_ -like 'GoogleChromeAutoLaunch_*' } | ForEach-Object { Set-WcoStartupApproved -Name $_ -Scope HKCU-Run -Enabled $false }
     ```
3. **验证（重启后未手动开浏览器）**：`tasklist` 无 `msedge.exe` / `chrome.exe`（`msedgewebview2.exe` 属正常）；重跑 T10 显示 `AutoLaunch_*` 已禁用。

---

## 三、按机制可逆禁用、常见识别与回退

```powershell
# 1) Run 键（HKCU-Run / HKLM-Run / HKLM-Run32）与启动文件夹（HKCU-StartupFolder / HKLM-StartupFolder）
Set-WcoStartupApproved -Name '<值名或文件名.lnk>' -Scope HKCU-Run -Enabled $false   # 加 -Apply 执行
# 确认不再需要的启动文件夹 .lnk，可用 t07-safe-recycle.ps1 回收

# 2) 计划任务（必查完整 TaskPath，根目录 "\" 常需管理员；删除 Remove-WcoScheduledTask 仅清卸后残留）
Get-ScheduledTask | Where-Object { $_.TaskName -like 'WpsUpdate*' } | Select-Object TaskPath, TaskName, State
Disable-WcoScheduledTask -TaskPath '\' -TaskName 'WpsUpdateLogonTask_<用户名>'      # 加 -Apply 执行
```

- **自建脚本零窗口实践 & 幽灵清理**：自建登录脚本若直接调 `powershell.exe`/`pwsh.exe` 会闪黑框；改用 `wscript.exe //B //NoLogo "<脚本>\wrapper.vbs"` 隐式调用并配命名互斥锁（`Threading.Mutex`）防重入。软件删了 Run 值留下的无宿主开关由 `Get-WcoStartupApprovedGhost`（T10/T24）检出。
- **分级速查**：🟢 明确无用更新器（如 `QianwenUpdater*`、`AdobeARM` 征询后）→ 可逆禁用；WPS 任务须走 `software-uninstall.md` 三层防复活；🟠 用户主动保留（`DeskGo`、`WallpaperEngine`、`Steam`）→ **不动**；🔴 系统核心（`SecurityHealth` 等）→ **绝不动**。
- **回退与验证**：运行 `%TEMP%\wco\session_*\undo.ps1`；浏览器策略回退仅删对应值（不删整键）；建议**完整重启**（非快速启动关机）后重跑 T10 确认未写回。

相关：`startup-mechanisms.md`（全清单/Autoruns）· `services-optimization.md` · `bloatware-catalog.md` · `pitfalls.md`（42–50）
