# Windows 服务优化参考手册

> 风险等级：**✅ 安全禁用** · **⚠️ 谨慎禁用** · **❌ 绝对不动**。一律经 `Set-WcoServiceStartType`（先演练、确认后再 `-Apply`）自动记录原启动类型（`auto` / `delayed-auto` / `demand`）并生成 `undo.ps1`；删残留服务在停用观察后再走 `Remove-WcoService`。

---

## 一至十四、按类别服务评估清单

| 类别 | 服务名（显示名 / 说明） | 风险 | 处置与注意事项 |
|---|---|---|---|
| **遥测与诊断** | `DiagTrack`、`DusmSvc`（移动宽带统计） | ✅ | 可安全禁用（`DusmSvc` 仅台式机） |
| | `dmwappushservice`（WAP 推送路由） | ✅(个人) | **企业/Intune/MDM 或 UWF 托管设备绝不要禁** |
| | `diagnosticshub.standardcollector.service` | ✅(非开发) | VS ETW 诊断采集；用 VS 性能分析的开发者保留 |
| | `DPS`（诊断策略服务）、`diagsvc` | ⚠️ | 禁用会导致 Windows 疑难解答失效，**建议保留** |
| **搜索与索引** | `WSearch`（Windows Search） | ⚠️ | 索引关闭会令资源管理器/Outlook/开始菜单搜索变慢；SSD 可视需求用 Everything 替代再禁 |
| **Xbox / 游戏** | `XblAuthManager`、`XblGameSave`、`XboxGipSvc`、`XboxNetApiSvc`、`BcastDVRUserService` | ✅/⚠️ | 不用 Xbox / 游戏录制可禁；**`GamingServices`（Microsoft Store/XGP 游戏必需）游戏玩家必留 ⚠️** |
| **打印 / 传真 / 远程 / 验证 / 蓝牙 / 其他** | `Fax`、`RemoteRegistry`（安全风险强推禁用）、`lfsvc`、`MapsBroker`、`WerSvc`、`PcaSvc`、`WMPNetworkSvc`、`RetailDemo`、`wisvc`、`OneSyncSvc`（不用 MS 账户同步） | ✅ | 大多数可安全禁用 |
| | `Spooler`（打印）、`TermService`/`SessionEnv`/`UmRdpService`（远程桌面）、`WbioSrvc`（Hello 生物识别）、`SCardSvr`/`SCPolicySvc`/`CertPropSvc`/`ScDeviceEnum`（智能卡）、`BTAGService`/`BthAvctpSvc`/`bthserv`（蓝牙）、`TabletInputService`、`WFDSConMgrSvc` | ⚠️ | 仅确认全不用对应硬件/功能时禁用 |
| | `AppXSvc`（Store 应用部署）、`InstallService`、`WpnService`（Toast 通知） | ⚠️ 勿禁 | 禁后 Store/Terminal/winget 更新或微信/IDE 通知全部失效 |
| **SysMain / 内存管理** | `SysMain`（Superfetch） | ⚠️ 留 | **SSD + ≥8 GB 建议保留**（`Get-PhysicalDisk` 查 `MediaType=4`）。**关键机制**：禁 `SysMain` 叠加 `DisablePagingExecutive=1` 会令 `Memory Compression` 完全停摆；恢复自动与 `0` 后当场热启可能报 SCM `7023`（参数错误），属内核需冷初始化正常现象，重启即自动上线（见 `memory-optimization.md`） |
| **Defender / 安全** | `WinDefend`、`mpssvc`、`SecurityHealthService` | ❌ | **绝对不动**（开发目录改用 Dev Drive，见 `performance-tuning.md`） |
| **第三方自动更新** | `AdobeARMservice`、`AdobeUpdateService`、`GoogleUpdate*`、`JavaUpdateSched`、`QianwenUpdater*`、`WPS*`（保留本体可行，但禁用前先看 `software-uninstall.md` 三层防复活）；`NVIDIA*Update`（驱动可选留）；`Steam Client Service` ❌ 保留 | ✅/⚠️ | 先跑 `Get-Service` 核实确切服务名后再禁用 |
| **Win11 现代后台与 AI** | **小组件**：Pro/企业/教育版可用 `reg add "HKLM\SOFTWARE\Policies\Microsoft\Dsh" /v AllowNewsAndInterests /t REG_DWORD /d 0 /f`（家庭版在 设置›个性化›任务栏 关按钮）<br>**Windows 聚焦**：家庭/专业版在 设置›个性化›锁屏界面 关花絮提示（策略 `DisableWindowsSpotlightFeatures` **仅企业/教育版生效**）<br>**`CDPUserSvc`**：不用跨设备协同可改手动<br>**Copilot / Recall**（用户主动要求才动）：设 › 应用 卸载 Copilot；设 › 隐私和安全性 › Recall 和快照 关闭删照或可选功能取消勾选（**禁删 WebView2**） | ✅/⚠️ | 组策略/系统开关为主，保留回退路径；画图/记事本/Edge AI 在各自设置关闭 |

---

## 用户画像推荐方案

- **家庭用户**：禁用 ✅ 遥测（非托管机）、Xbox 非核心、RemoteRegistry、Fax、WerSvc、MapsBroker、lfsvc、智能卡/不用 Hello、第三方冗余更新；按需评估 Spooler/WSearch；保留 SysMain 与安全服务。
- **开发者**：在家庭基础上可加禁 `OneSyncSvc`、`BcastDVRUserService`；**保留** `SysMain`、VS 诊断（若用 `diagnosticshub`）、`WSearch`、`TermService`、`AppXSvc`、`InstallService`、`WpnService` 与全部 Defender（开发目录用 Dev Drive）。
- **游戏玩家**：**保留** `SysMain`、`GamingServices`、`BcastDVRUserService`、NVIDIA 更新；禁用遥测、智能卡/生物识别与 WerSvc。
- **笔记本用户**：**保留所有电源管理服务**、蓝牙（若用外设）与 `SysMain`；按需禁用遥测、传真与冗余更新。

---

## 标准化操作与精确回退

1. **备份快照 + 还原点**：先运行 `t12-snapshot-services.ps1` 导出含 `ScStart`（`auto` / `delayed-auto` / `demand`）的基线 CSV；管理员 `Checkpoint-Computer -Description "BeforeServicesOpt"`。
2. **演练 → 执行 → 生成 undo**：
   ```powershell
   Import-Module .\scripts\lib\Wco.Common.psm1
   Set-WcoServiceStartType -Name DiagTrack -StartType disabled         # 演练（含原值读取）
   Set-WcoServiceStartType -Name DiagTrack -StartType disabled -Apply  # 执行
   Export-WcoUndo                                                      # 生成 undo.ps1
   ```
   卸后残留服务需先停止禁用再走 `Remove-WcoService -Name <svc> [-Apply]`（先 `reg export`）。
3. **回退原则**：运行 `undo.ps1` **恢复原有启动类型（绝非一律 auto）**；手工用 `sc config <服务> start= <原 ScStart>`，或从 `t12` 导出的 CSV 批量读取 `ScStart` 恢复（不用无法识别的 `Automatic`/`Manual` 属性），必要时 `Get-ComputerRestorePoint` + `Restore-Computer`。

---

## 绝对不要禁用的核心服务

> `RpcSs`、`DcomLaunch`、`PlugPlay`、`Power`、`WinDefend`、`mpssvc`、`SecurityHealthService`、`Schedule`、`UserManager`、`ProfSvc`、`EventLog`、`BITS`、`wuauserv`、`AudioSrv`、`Themes`、`SamSs`、`KeyIso`、`LSM`、`LanmanServer`、`LanmanWorkstation`、`AppXSvc`。（`lsass.exe` / `winlogon.exe` 是进程非服务；含 `Rpc`/`Dcom`/`Power`/`Defend`/`mps`/`Schedule`/`BITS`/`wuauserv`/`EventLog` 关键词默认保留。）
