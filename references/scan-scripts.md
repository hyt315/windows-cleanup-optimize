# 扫描与清理脚本模板库（索引）

<!-- skill-doctor: allow-block SEC002（命令示例路径用 <用户名> / %USERPROFILE% 占位，无真实用户路径） -->

模板源码统一位于 `scripts/templates/tNN-*.ps1`（t01–t25 共 **25 个模板**），公共安全底层位于 `scripts/lib/Wco.Common.psm1`。

**通用执行规则（全部模板共用，不再在每节重复）**
1. **默认行为**：25 个模板**全部支持直接运行**；只读模板直接输出报告，写操作模板（T7 / T8 / T21 / T22）**默认只演练**，显式加 `-Apply` 才执行，并写入 `%TEMP%\wco\session_*\changes.json` 与 `undo.ps1`。
2. **运行语法**：`powershell -NoProfile -ExecutionPolicy Bypass -File <脚本> [参数]`（需管理员的 HKLM/服务/驱动/计划任务在非管理员下会明确拒绝或标「未检查」）。
3. **编码与路径安全**：全部 `.ps1`/`.psm1` 强制 **UTF-8 BOM**（防止 PowerShell 5.1 中文乱码）；文件操作统一用 `-LiteralPath`（避免 `[Steam]` 方括号通配符误伤）；体积统计统一走 `Measure-WcoDirectory`（**不进入 Junction/符号链接/云占位符**，避免 D 盘数据被双计进 C 盘，但硬链接如 WinSxS 仍按上限估算）。

---

## 〇、全量扫描主脚本（`scripts/full_scan.ps1`）

阶段 1 的唯一只读全量入口（支持 `-Quick` 跳过全盘级 T2/T4 遍历）：
- **双报告输出**：同时写入 `%TEMP%\wco\full_scan_<时间>.txt`（完整明细）与 `summary_<时间>.txt`（精简分诊摘要：**默认先读摘要**，含 `[PRE]`/`[T0]`/`[T9]`/`[T11]`/`[T13]`/`[T14]`/`[T21]`/`[ENV]`/`[EXT]` 关注项/`[PERSONA]`/`[CHK]`/`[SUM]`，仅钻取明细时按段读完整报告）。
- **内置覆盖**：运行前检查 `[PRE]`、开机实测 `[T0]`（事件 100 最近 5 次均值）、目录与更新包 `[T1]`–`[T5]`/`[T5E]`/`[T17]`、自启/服务/Shell/WMI/快捷方式 `[T10]`–`[T19]`、内存与 `SysMain`/Memory Compression 基线 `[T13]`、环境健康 `[ENV]`（禁用核心 PnP 设备、`PATH` 死项/重复、断裂联接点）、扩展审计 `[EXT]`（t23/t24/t25）、用户画像反推 `[PERSONA]` 与分段状态自证 `[CHK]`（未检查绝不报干净）。

---

## 一至八、25 个脚本模板全索引

| # | 模板脚本 | 类型 | 用途与关键边界 / 注意事项 |
|---|---|---|---|
| **1** | [`t01-scan-user-profile.ps1`](../scripts/templates/t01-scan-user-profile.ps1) | 只读 | 分层扫描 `$env:USERPROFILE` / `AppData\Local` / `Roaming` / `Programs`，支持直跑与点源 `Measure-Directory`。函数累加外部变量须用 `$script:` 作用域，大盘扫描建议设足够超时。 |
| **2** | [`t02-scan-nonsystem-drive.ps1`](../scripts/templates/t02-scan-nonsystem-drive.ps1) | 只读 | 非系统盘根目录一级展开（`Measure-NonSystemDrive`，禁全盘 `-Recurse`）；`full_scan` 自动枚举全部非 `C:` 固定磁盘（含 Dev Drive）。 |
| **3** | [`t03-detect-roaming-leftovers.ps1`](../scripts/templates/t03-detect-roaming-leftovers.ps1) | 只读 | `AppData\Roaming` 与已安装程序/开始菜单/运行进程交叉比对（`Get-WcoResidualStatus`）。**只标 🟡 疑似残留**（需核对改名/公司名/商店应用）；卸后精查优先用 `Find-WcoLeftover`。 |
| **4** | [`t04-detect-install-dir-leftovers.ps1`](../scripts/templates/t04-detect-install-dir-leftovers.ps1) | 只读 | 安装目录（Program Files / Local Programs）残留交叉比对。必核对子目录内最近修改时间与公司名多套件混装；内置 `$knownSys` 过滤系统壳；非标准安装路径需用 Uninstall 注册表反查（pitfalls 28）。 |
| **5** | [`t05-detect-updater-leftovers.ps1`](../scripts/templates/t05-detect-updater-leftovers.ps1) | 只读 | 扫 A/B/C/D 四类更新器与安装缓存（AppData/安装目录 `updater`、`SoftwareDistribution`、下载/Temp 大安装包）。`pending\installer.exe` 须对比安装包与已安装版本防删待装更新；确认残留归 🟢 第一档。 |
| **6** | [`t06-test-reparsepoint.ps1`](../scripts/templates/t06-test-reparsepoint.ps1) | 只读 | 删除前预检，按 `LinkType`/`Target` 区分 `[JUNCTION]`/`[SYMBOLICLINK]`、`[BROKEN-LINK]` 与 `[REPARSE/CLOUD-PLACEHOLDER]`。活跃/断裂联接点只删壳（`[IO.Directory]::Delete($p, $false)` / `rmdir`，PS 5.1 严禁 `Remove-Item -Recurse`）；云占位目录不删，交云盘客户端处理。 |
| **7** | [`t07-safe-recycle.ps1`](../scripts/templates/t07-safe-recycle.ps1) | 写(演练) | `Invoke-WcoRecycle` 统一入口。三道预检任一不过即 `Blocked` 拒绝：① 卷无回收站（U盘/网络盘）② 设为直接删除 ③ 超过容量上限——绝不退化为永久删除。 |
| **8** | [`t08-clean-temp-locked.ps1`](../scripts/templates/t08-clean-temp-locked.ps1) | 写(演练) | 清理 `%LOCALAPPDATA%\Temp`，逐文件走安全回收并跳过被占用锁文件（不阻塞）。 |
| **9** | [`t09-verify-report.ps1`](../scripts/templates/t09-verify-report.ps1) | 只读 | 验证阶段汇总剩余空间与权限状态，提醒清空回收站。 |
| **10** | [`t10-audit-startup.ps1`](../scripts/templates/t10-audit-startup.ps1) | 只读 | 审计 Run / RunOnce / RunOnceEx / Policies\Explorer\Run / 启动文件夹、关联 `StartupApproved` 开关状态与幽灵记录，并列第三方计划任务（对应 `startup-audit.md`）。 |
| **11** | [`t11-detect-bloatware-process.ps1`](../scripts/templates/t11-detect-bloatware-process.ps1) | 只读 | 对照 `data/bloatware-catalog.json` 批量识别运行中流氓软件进程/服务/任务并标置信度（对应 `bloatware-catalog.md`）。 |
| **12** | [`t12-snapshot-services.ps1`](../scripts/templates/t12-snapshot-services.ps1) | 只读 | 导出优化前服务状态与启动类型快照（对应 `services-optimization.md`）。 |
| **13** | [`t13-baseline-memory.ps1`](../scripts/templates/t13-baseline-memory.ps1) | 只读 | 记录物理内存基线，只读排查 `SysMain`、内存压缩（`Get-MMAgent` / 进程）与 `DisablePagingExecutive` 停摆异常（含重启热启 7023 提示，对应 `memory-optimization.md`）。 |
| **14** | [`t14-show-power-visual.ps1`](../scripts/templates/t14-show-power-visual.ps1) | 只读 | 查当前电源计划与视觉效果策略（对应 `performance-tuning.md`）。 |
| **15** | [`t15-detect-memory-leak.ps1`](../scripts/templates/t15-detect-memory-leak.ps1) | 只读 | 两次间隔采样对比 WorkingSet/PrivateMemory/Handle 增量，定位持续增长泄漏进程（对应 `memory-optimization.md`）。 |
| **16** | [`t16-audit-shell-extensions.ps1`](../scripts/templates/t16-audit-shell-extensions.ps1) | 只读 | 审计右键菜单与图标覆盖（禁通配 `HKCR:\*`，直接读 HKLM/HKCU/WOW6432Node Classes 与 `CLSID\{GUID}`）。通过 `Get-WcoShellBloatPattern` 过滤高误报日常工具，以实现 DLL 微软签名判良性，「未知」不自动禁用。 |
| **17** | [`t17-detect-ai-model-caches.ps1`](../scripts/templates/t17-detect-ai-model-caches.ps1) | 只读 | 调用 `Get-WcoAiDevTarget` 探测本地大模型（Ollama/LM Studio/HF/ModelScope/PyTorch）、包/虚拟化（uv/Gradle/AVD）及 2025–2026 AI IDE/Agent 目录。 |
| **18** | [`t18-audit-resident-daemons.ps1`](../scripts/templates/t18-audit-resident-daemons.ps1) | 只读 | 核查软件退出后仍常驻的后台守护服务路径、状态与数字签名。 |
| **19** | [`t19-audit-wmi-lnk-hijack.ps1`](../scripts/templates/t19-audit-wmi-lnk-hijack.ps1) | 只读 | WMI 四类永久事件订阅只读排查（非管理员明确报未检查）+ `Get-WcoShortcutArgument` `.lnk`/`.url` 推广参数审计（PWA 需人工确认）。 |
| **20** | [`t20-locate-popup-window.ps1`](../scripts/templates/t20-locate-popup-window.ps1) | 只读 | Win32 API 实时捕获弹窗窗口对应进程与可执行路径。 |
| **21** | [`t21-query-compactos.ps1`](../scripts/templates/t21-query-compactos.ps1) | 写(可选) | 无参只读 `compact.exe /compactos:query`；`-Enable`/`-Disable` 演练，加 `-Apply` 执行。约省 2.75–3.7 GB（Win10 1607 实测参考），低速盘/CPU 可能略降速，归 🟡 MEDIUM。 |
| **22** | [`t22-analyze-winsxs.ps1`](../scripts/templates/t22-analyze-winsxs.ps1) | 写(可选) | 无参只读 `/AnalyzeComponentStore`；`-Cleanup -Apply` 仅执行安全 `/StartComponentCleanup`，**不提供 `/ResetBase`**。 |
| **23** | [`t23-audit-browser-hijack.ps1`](../scripts/templates/t23-audit-browser-hijack.ps1) | 只读 | 浏览器劫持与网络诊断：Chrome/Edge/Firefox 策略、Native Messaging、快捷方式参数、WinINet（死端口监听与 `Connections` 二进制/拨号 `byte[8]`）/WinHTTP、hosts、DNS、近 180 天根证书、多网关与虚拟网卡抢占、TCP 静态排除端口、无线电池节能（`startup-audit.md`、`bloatware-catalog.md`）。`Secure Preferences` 仅提示重置。 |
| **24** | [`t24-audit-autostart-extended.ps1`](../scripts/templates/t24-audit-autostart-extended.ps1) | 只读 | **17 类扩展自启与系统异常审计**（对应 `startup-mechanisms.md`）：含 Run 全景+StartupApproved 幽灵、Winlogon、IFEO/SilentProcessExit、AppInit_DLLs、文件关联、Active Setup、BootExecute、LSA、打印监视器、Winsock、计划任务（隐藏任务差集/孤儿/重复通道）、WMI（支持 `-SkipWmi`）、非微软驱动+孤儿服务/驱动+近 7 天 SCM `7000/7023/7026` 报错、Win11 RestartApps、Edge 加速策略、Store StartupTask 及 **§17 隐藏 MSIX 唤醒组件（`Get-WcoHiddenMsixWakeup` + `BackgroundAccessApplications`）**。IFEO/Winlogon/LSA/驱动类发现属 🔴 HIGH 只报不改。 |
| **25** | [`t25-inventory-programs.ps1`](../scripts/templates/t25-inventory-programs.ps1) | 只读 | 盘点三处 Uninstall 键（含 `SystemComponent=1`）+ 商店应用并对照 `bloatware-catalog.json` 打分（签名命中=高、仅名像=低、未知第三方不建议处置；支持 `-Json` 对比"卸了又回来"、`software-uninstall.md`）。 |

---

## 九、公共模块函数一览（`scripts/lib/Wco.Common.psm1`）

所有**写**函数默认只演练，加 `-Apply` 才执行；经 `Add-WcoChange` 记入 `changes.json` 并由 `Export-WcoUndo` 生成 `undo.ps1`。HKLM / 服务 / 驱动 / 计划任务在非管理员下直接拒绝。

| 函数 | 读/写 | 作用与关键保护 | 撤销方式 |
|---|---|---|---|
| `Test-WcoAdmin` | 读 | 判断是否管理员（UAC 过滤令牌返回 False） | — |
| `Start-WcoSession` / `Get-WcoSession` / `Import-WcoSession` / `Add-WcoChange` / `Export-WcoUndo` | 记录 | 管理 `%TEMP%\wco\session_*` 台账并生成可重复执行的 `undo.ps1` | — |
| `Get-WcoRecycleBinPolicy` / `Get-WcoItemSizeMB` / `Measure-WcoDirectory` | 读 | 读卷回收站策略；不进入 Junction/云占位符安全测体积 | — |
| `Invoke-WcoRecycle -Path [-Apply]` | 写 | 移入回收站（无回收站/直接删除/超上限/策略未知/Junction 一律 `Blocked`） | 回收站还原 |
| `Set-WcoServiceStartType -Name -StartType [-Apply]` | 写 | 改服务启动类型并记录原值（含 `delayed-auto`） | 恢复原启动类型 |
| `Remove-WcoService -Name [-Apply]` | 写 | 要求已停已禁用；拒微软/系统/关键服务；先 `reg export` | `reg import` 后重启 |
| `Set-WcoRegistryValue` / `Remove-WcoRegistryKey` / `Test-WcoProtectedRegistryKey` | 写/查 | 改删前自动 `reg export`；拒绝根键与共享键 | `reg import` |
| `Get-WcoStartupApproved` / `Get-WcoStartupApprovedGhost` / `Get-WcoStartupItem` / `Set-WcoStartupApproved` | 读/写 | 读写 12 字节 StartupApproved（`02/06` 启用、`03/07` 禁用）等同任务管理器开关；**关 Run/启动文件夹首选** | 恢复原字节或删新建值 |
| `ConvertTo-WcoStartupApprovedData` / `ConvertFrom-WcoStartupApprovedData` | 辅助 | StartupApproved 二进制编解码辅助 | — |
| `Disable-WcoScheduledTask` / `Remove-WcoScheduledTask` | 写 | 禁用任务或导出 XML 后删除（拒绝 `\Microsoft\` 任务） | 重新启用 / 导入 XML |
| `Get-WcoInstalledProgram` / `Invoke-WcoUninstall` | 读/写 | 读三处 Uninstall 键；演练或交互运行 `msiexec /x`/厂商卸载器（禁静默猜参，报「已启动卸载程序」） | 不可撤销 |
| `Remove-WcoAppxPackage -Name [-AllUsers] [-Provisioned] [-Apply]` | 写 | 卸载商店应用，硬拒框架/系统/商店/WebView2/VCLibs/安全中心 | 提示商店/`winget` 重装 |
| `Find-WcoLeftover` / `Get-WcoInstalledIndex` / `Get-WcoResidualStatus` / `Get-WcoNameMatch` / `Test-WcoPathUnder` / `Test-WcoIdMatch` / `Get-WcoReparseAncestor` | 读 | 卸载后残留打分与交叉比对（≤4 字符不做模糊匹配、强扣仍在用目录、跳过 Junction） | — |
| `Get-WcoFileSigner` / `Resolve-WcoExecutablePath` / `Get-WcoWmiSubscription` / `Get-WcoShortcutArgument` / `Get-WcoShellExtension` / `Get-WcoBloatwareCatalog` / `Get-WcoCatalogHit` / `Get-WcoListProp` / `Get-WcoProp` | 读 | 签名缓存解析、可执行文件路径规范化、WMI/快捷方式/Shell 扩展只读枚举与特征库命中判定 | — |
| `Get-WcoAiDevTarget` | 读 | 返回统一去重的 AI 模型与开发框架缓存目录清单（`full_scan [T5E]/[T17]` 与 T17 单一事实源） | — |
| `Get-WcoShellBloatPattern` | 读 | 从特征库提取 Shell 扩展关键词并剔除高误报日常工具与噪声词 | — |
| `Get-WcoHiddenMsixWakeup` | 读 | 解析 `AppxManifest.xml` 检出 `AppListEntry="none"` + `windows.backgroundTasks`（`systemEvent`/`timer`）+ `FullTrust` 隐藏唤醒包 | — |

> 驱动包不提供自动删除：先 `pnputil /enum-drivers`，确需清理时（🔴 HIGH）手动 `pnputil /export-driver` 备份再 `pnputil /delete-driver`。所有审计输出仅写 `%TEMP%\wco`，不写入用户目录。
