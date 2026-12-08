# Windows 自启动机制全清单（Startup Mechanisms）

> 依据 Microsoft Learn / Sysinternals Autoruns 与 MITRE ATT&CK 整理。优先用只读脚本 **T10 / T24 / T23** 或微软官方 **Autoruns** 全盘核查，可逆禁用均走 `Wco.Common.psm1`（演练 → `-Apply` → `undo.ps1`）。

---

## 自启动机制全清单与处置矩阵

> 依据等级：**🟢 微软官方文档** · **🟡 高可信第三方（MITRE，路径已核）** · **🔴 工具分类/社区**。纠偏：网传 `Explorer\Run` 为讹传，实际生效的是 `Policies\Explorer\Run`（#6）。

| # | 机制（Autoruns 类） | 核心位置 / 触发特征 | 依据 | 只读检查 & 可逆处置 / 边界 |
|---|---|---|---|---|
| **1** | Run / RunOnce / RunOnceEx（**l**） | HKLM / HKCU / WOW6432Node `\Software\Microsoft\Windows\CurrentVersion\Run(Once/OnceEx)`（前缀 `!` 成功才删、`*` 安全模式执行；HKLM\RunOnce 仅管理员触发） | 🟢 | T10 / T24。禁用首选 `Set-WcoStartupApproved -Enabled $false`（同任务管理器，保留 Run 值可逆）；删除仅作确认后的第二步 |
| **2** | RunServices / Once（**l**） | HKLM / HKCU `...\CurrentVersion\RunServices(Once)` | 🟡 | `reg query` 快查；WinNT 系历史遗留，通常为空 |
| **3** | 启动文件夹（**l**） | `[Environment]::GetFolderPath('Startup')` / `'CommonStartup'` | 🟢 | T10 / T24。UAC 会拦提权项；先 `Set-WcoStartupApproved -Scope HKCU-StartupFolder`，确认不要后走 T7 回收 |
| **4** | 任务计划程序（**t**） | `%SystemRoot%\System32\Tasks` 与 `TaskCache\Tree`（Logon/Boot/Idle/Unlock/Event/Registration 触发等价自启） | 🟢 | T10 / T24（必须带 `-TaskPath`）。`Disable-WcoScheduledTask` 禁用；`Remove-WcoScheduledTask`（拒 `\Microsoft\`）仅清残留 |
| **5** | Winlogon（**w**） | `HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon`（`Shell` 默认 `explorer.exe`、`Userinit` 默认 `userinit.exe,`、`Notify`、`Taskman`、`AutoAdminLogon`） | 🟢 | **🔴 只检不改**：T24 对比默认值，陌生 DLL/篡改交安全软件 |
| **6** | 策略 Run 键（**l**） | HKLM / HKCU `...\Policies\Explorer\Run` | 🟡 | T10 / T24。先查策略写入方（软件/IT），不盲删 |
| **7** | 启动文件夹重定向（**l**） | `HKCU\...\Explorer\User Shell Folders` 值 `Startup` | 🟢🟡 | 核查是否被改指向非标准路径 |
| **8** | Active Setup（**—**） | `HKLM\SOFTWARE\Microsoft\Active Setup\Installed Components\<组件>\StubPath` | 🟡 | T24 列非微软 StubPath（过滤 System32 后逐个核对 HKLM/HKCU 版本差异） |
| **9** | AppInit_DLLs / AppCertDlls（**d**） | HKLM `Windows NT\CurrentVersion\Windows` 值 `AppInit_DLLs`、`LoadAppInit_DLLs`（含 WOW6432Node）；`Session Manager\AppCertDlls` | 🟢🟡 | **🔴 只检不改**：官方明确不推荐；**开启安全启动时 AppInit 被禁用** |
| **10** | BootExecute（**b**） | `HKLM\SYSTEM\CurrentControlSet\Control\Session Manager` 值 `BootExecute`（默认 `autocheck autochk *`） | 🟢 | **🔴 不要碰**：smss.exe 内核早期执行 |
| **11** | IFEO / SilentProcessExit（**h**） | `...\Image File Execution Options\<exe>` `Debugger`；`SilentProcessExit\<exe>` `MonitorProcess`/`ReportingMode`（配 `GlobalFlag`） | 🟢🟡 | **🔴 只检不改**：系统自身含 `MitigationOptions` 合法子键，只核查 `Debugger`/`MonitorProcess` |
| **12** | 服务（Auto / Delayed-Auto）（**s**） | `HKLM\SYSTEM\CurrentControlSet\Services\<名>`（Start=2） | 🟢 | T12 / T18 / T24 核 `PathName` 是否落入用户目录/Temp；`Set-WcoServiceStartType -StartType disabled` |
| **13** | 内核 / 过滤驱动（**s**） | `Services\<驱动>`（Start=0/1/2） | 🟢 | T24（非微软驱动+签名）+ `Win32_SystemDriver` / `fltmc filters`。**🔴 禁改启动类型**，卸后孤儿驱动包手工 `pnputil` |
| **14** | 登录脚本 / UserInitMprLogonScript（**l**） | GPO 登录脚本；`HKCU\Environment\UserInitMprLogonScript` | 🟡 | 域环境询问 IT 后处置 |
| **15** | KnownDLLs（**k**） | `HKLM\...\Session Manager\KnownDLLs` | 🟢 | **🔴 不要碰**：篡改即全局 DLL 劫持 |
| **16** | StartupApproved + 商店 StartupTask（**l**） | 任务管理器/设置 › 应用 › 启动（`...\StartupApproved\Run\|Run32\|StartupFolder`；商店 `windows.startupTask`） | 🟢 | T10 / T24 §1/16。`Set-WcoStartupApproved` 仅管 Run/启动文件夹，StartupTask 在系统设置关 |
| **17** | Shell 扩展 / 延迟加载对象（**e**） | `shellex\ContextMenuHandlers`、`ShellIconOverlayIdentifiers`、`ShellServiceObjectDelayLoad` | 🔴 | T16（基于签名区分微软/第三方与特征库命中）。用软件内开关或卸载，不手删 CLSID |
| **18** | WMI 永久事件订阅（**m**） | `root\subscription` 四类：`__EventFilter`、`CommandLineEventConsumer`、`ActiveScriptEventConsumer`、`__FilterToConsumerBinding` | 🟢🟡 | T19 / T24（需管理员；失败报「未检查」绝不报干净）。**🔴 CRITICAL 清除见下文** |
| **19** | LSA 包（**r**） | `HKLM\...\Control\Lsa` 值 `Security`/`Authentication`/`Notification Packages` | 🟡 | **🔴 不要碰**：加载进 `lsass`，出现陌生 DLL 立即交安全软件 |
| **20** | IE BHO 加载项（**i**） | `...\Explorer\Browser Helper Objects\{CLSID}` | 🔴 | IE 在 Win11 已退役，通常无需处理 |
| **21** | 屏幕保护程序（**—**） | `HKCU\Control Panel\Desktop` 值 `SCRNSAVE.EXE` | 🟡 | `reg query` 快查 |
| **22** | 文件关联打开命令劫持（**h**） | `HKLM\SOFTWARE\Classes\exefile\shell\open\command`（默认 `"%1" %*`），`batfile`/`cmdfile`/`htmlfile` 同理 | 🟡 | **🔴 只检不改**：T24 对比默认值，异常交安全软件 |
| **23** | Winsock LSP / 网络提供程序（**n**） | `netsh winsock show catalog`、`NetworkProvider\Order` | 🟡 | T24。仅 🟠 HIGH 且用户同意后执行 `netsh winsock reset` + 重启，不手删项 |
| **24** | 打印监视器（**p**） | `HKLM\...\Control\Print\Monitors` | 🟡 | T24 列非默认项；卸载对应虚拟打印软件，不手删 |
| **25** | Win11 RestartApps（**—**） | `HKCU\...\Winlogon` 值 `RestartApps`（设置 › 账户 › 登录选项 › 自动保存可重启应用） | 🟢 | T24 §14；在设置中关闭即可 |
| **26** | Office 加载项 / 浏览器策略（**—**） | `Software\Microsoft\Office\<应用>\Addins` `LoadBehavior`；Chrome/Edge/Firefox 策略与快捷方式 | 🟢🔴 | Office 内置加载项管理器停用；浏览器见 T23 / T19 |

---

## 现代 Windows 10 / 11 特有启动来源

- **隐藏 MSIX / 商店唤醒配套包**（`T24` 第 17 节）：清单声明 `AppListEntry="none"` + `windows.backgroundTasks`（`systemEvent`/`timer`）+ `runFullTrust`，可**绕过常规自启与已禁用服务**定时拉起后台进程（`pitfalls.md` #85）。处置：核实无主程序/解码依赖后再卸载；若主程序安装包内置 `.msix` 会静默重装，须同步在 `HKCU\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications\<PackageFamilyName>` 设 `Disabled=1`、`DisabledByUser=1` 锁为「从不」。
- **重启/更新后恢复的应用**：Win11 登录选项 `RestartApps` 与 Win32 `RegisterApplicationRestart`，直接在 设置 › 账户 › 登录选项 与应用内关闭。
- **Edge 启动加速 / OneDrive / 小组件 / WPBT**：Edge 见 `startup-audit.md`；OneDrive 在自身设置关开机启动；小组件在任务栏设置关或 Pro/企业版策略 `AllowNewsAndInterests`；厂商 **WPBT**（`System32\wpbbin.exe`，固件投放）只读说明，解释重装系统后OEM助手重现，不默认禁用。

---

## 核心高频机制精要

- **StartupApproved 12 字节开关**：任务管理器/设置禁用 Run 或启动文件夹项时**不删 Run 值**，而是写 12 字节二进制（首字节 **`02`/`06` = 启用**，**`03`/`07` = 禁用**，第 5–12 字节为禁用 FILETIME；无记录 = 默认启用）。部分软件运行时会重写开关或 Run 值，须先关软件内开关（浏览器见 `startup-audit.md`）。`Win32_StartupCommand` 不区分启用/禁用状态，审计以 T10 为准。
- **隐藏计划任务（Tarrask）**：删除 `TaskCache\Tree\<任务>` 下 `SD` 值后，GUI 和 `schtasks` 均不可见；T24 用管理员权限对「注册表 Tree 与 `Get-ScheduledTask` 做差集」检出。
- **WMI 永久事件订阅**：触发器 + 消费者 + 绑定写入 `root\subscription`，不留磁盘常规自启痕迹（激活/劫持脚本常用 `ActiveScriptEventConsumer` 改快捷方式）。干净环境为空或仅系统默认（如 `SCM Event Log Filter`）。**清除（🔴 CRITICAL，不可一键撤销）**：管理员确认三件套归属并先 `Export-Clixml <会话目录>\wmi_<名>.xml` 留档，再严格按 **绑定 → 消费者 → 过滤器** 顺序 `Remove-CimInstance`；拿不准交给安全软件。

---

## 普通用户核心审计顺序（8 项最高性价比） & 高危红线

1. **审计重点 8 项**：① Run/RunOnce + StartupApproved（T10）② 双启动文件夹 ③ 设置›应用›启动 ④ 登录/开机/空闲触发的非微软计划任务（尤其 `\` 根下）⑤ 非微软自动/延迟启动服务 `PathName` ⑥ Winlogon `Userinit`/`Shell`/`Notify`（只读）⑦ Active Setup 非 System32 `StubPath` ⑧ `AppInit_DLLs` 是否非空。
2. **只检不改红线**：#5 Winlogon、#9 AppInit、#10 BootExecute、#11 IFEO/SilentProcessExit、#13 驱动、#15 KnownDLLs、#18 WMI、#19 LSA、#22 打开命令劫持、#23 Winsock，一般均由安全软件处理或交由专业判断。

---

## 官方工具 Autoruns（Sysinternals）用法

- 从 [Microsoft Learn Autoruns 页](https://learn.microsoft.com/zh-cn/sysinternals/downloads/autoruns) 下载，管理员运行 `Autoruns64.exe` → Options 勾选 **Hide Microsoft Entries**。
- **只取消勾选（可逆移入 `AutorunsDisabled`），不要点 Delete**。
- 命令行导出全量 CSV（默认不上传哈希）：`autorunsc64.exe -accepteula -a * -c -h -s -m > Autostart-Report.csv`；仅在用户单独同意上传 VirusTotal 时加 `-v -vt`（单加 `-vt` 不查询），导出后过滤签名失败与非零检出。

---

## 相关文档

- 软件内彻底关自启（Edge/Chrome）与禁用步骤 → `startup-audit.md` | 服务治理 → `services-optimization.md` | 广告识别 → `bloatware-catalog.md` | 避坑 → `pitfalls.md`
