# 流氓软件 / 捆绑软件 / 广告载体识别清单

> 识别特征与置信度权威来源为 [`data/bloatware-catalog.json`](../data/bloatware-catalog.json)（共 **64 个家族**，供 `full_scan.ps1` / T11 / T16 / T25 自动调用）。本文聚焦**判读逻辑、特殊家族、IFEO 弹窗静音、劫持载体与替代方案**；完整卸载流程见 `software-uninstall.md`。

---

## 使用方式与多路径检测

1. **只读盘点**：先跑 T25（程序清单对照 JSON，签名/发行主体命中=高置信度；仅名字相似=低置信度「疑似」；未收录第三方=未知第三方，不建议处置），再辅以 T11（进程）、T16（Shell 扩展）、T19（快捷方式）、T23（浏览器/网络劫持）、T24（17 类扩展自启）。
2. **判读铁律**：
   - **看签名和路径，不看文件名**：部分广告模块会随机改名伪装成安全软件，用 `Get-AuthenticodeSignature` 看签名者与安装目录归属。
   - **同厂商混存**：金山（WPS/毒霸）、腾讯（QQ/桌面整理/电脑管家）下并存正常工具与推广组件，不能按发行主体一刀切。
   - **反查真实安装路径**：严禁假设软件只装在默认目录。优先 `Get-WcoInstalledProgram` 读 HKLM / WOW6432Node / HKCU 三处卸载键取 `InstallLocation`/`UninstallString`，其次扫多盘候选根目录与 `Get-Process` 进程路径。
   - 隐藏项：`SystemComponent=1` 或无 `UninstallString` 的控制面板不可见项由 T25 单独列出。

---

## 高频家族分类判读（明细见 JSON）

| 类别 | 典型代表（特征/行为） | 默认处置 | 关键注意事项 |
|---|---|---|---|
| **安全/跑分/驱动捆绑** | 360 全家桶、2345 安全卫士、金山毒霸、鲁大师、驱动精灵/驱动人生、腾讯电脑管家 | ❌ 卸载（火绒安全 ✅ 保留） | 360 含内核/过滤驱动（`360AvFlt`/`360Box`/`360FsFlt`/`360SelfProtection`），用 `Win32_SystemDriver` 或管理员 `fltmc filters` 查，按 `software-uninstall.md` 360 节顺序先关自保卸载再重启 |
| **下载与网盘** | 迅雷（服务 `XLServicePlatform`/`ThunderNetwork`）、百度网盘（`YunDetectService`）、夸克网盘 | ⚠️ 保留本体，按需关常驻服务与自启 | 退出界面后服务仍后台常驻；QQ 旋风（已停服）可清残留 ❌ |
| **输入法** | 搜狗输入法（`SogouCloud`/`SGDownload`/`SogouNews`）、2345 输入法 ❌、QQ 输入法 ⚠️ | ⚠️ 搜狗/QQ 输入法通常关广告推送即可 | 搜狗打字会随输入法拉起云候选与弹窗下载器 |
| **桌面/壁纸** | 360 桌面助手、金山桌面、魔镜壁纸、好桌道、小鸟壁纸等 | ❌ 卸载（腾讯 DeskGo ✅ 保留） | 需先问用户是否主动安装 |
| **浏览器与广告资讯** | 2345/360/QQ/搜狗浏览器、UC PC 残留、Flash 中心（已停服 ❌）、今日热点/热点资讯、2345 看图王/好压、"XX 看图/PDF/压缩"、吓唬式清理/修复工具 | ❌ 卸载 | 重点关注抢默认程序与首页劫持；购物比价扩展同步查浏览器策略与扩展列表 |
| **办公与媒体** | WPS Office（`wpscenter.exe`/`ksobulletin.exe`）、福昕阅读器 ⚠️、快压 `KuaiZip` ❌、美图秀秀、暴风/PPS/PPTV 残留 ❌ | ⚠️ WPS 保留本体关广告/任务；其余按需卸载 | WPS 升级任务自愈三层修复见 `software-uninstall.md` WPS 专项 |

### 需实机确认的低置信家族（2019–2026 社区安全报告线索）

> 以下在 JSON 中多为 `low` 置信度，T25 仅标「疑似」，不可无确认直接处置：
- **金山 `kbasesrv`**：常随驱动精灵卸载静默投放，广告模块 `kwhcommonpop.exe` 会随机改名，主程序卸载后服务仍在。
- **驱动人生系伪装组件**：带签名却自称 Realtek 音频管理器的 `realtek.exe`、`AERTSrv.exe`、`DTLPlugs`。
- **鲁大师推广链 / 2345 `commander` / 巧压 / 快压展盟系**：云控改配置与锁首页（如 `computercenter.exe`、`master_ai_main.exe`、`QiaoZipSvcHost.exe`、右键 DLL `KuaiZipShell.dll` 拉起 `UpdateChecker.exe`、`KZTui.exe`、无快捷方式的服务定时拉起 `commandtools.exe`/`DTPageSet.exe`）。
- **主页劫持与过滤驱动类**：Vaultify（`vaultify_service.exe` + Shell 扩展改 Chrome/Edge `Preferences`）、拉法日历（网络过滤驱动 `dll.sys` + `ExpFc.dll`）、"小马"等激活工具（过滤驱动自保 + WMI `ActiveScriptEventConsumer` 改快捷方式——**强删驱动可致断网或无法开机**）、仿冒官网安装包（竞价下载站投放后门）。
- **驱动/服务级锁首页特征**：主页"改回又立即恢复"或删策略后立刻重建，说明存在驱动/服务级劫持，**停止反复改注册表**，交给火绒或 Windows 安全中心离线扫描处理。

### 国际软件 / OEM 助手 / 商店预装

- **McAfee / Norton 试用版**：先用 设置 › 应用 卸载，不干净再用厂商专用清除工具，卸载后确认 Windows Defender 已恢复启用。
- **OEM 助手**（Lenovo Vantage / HP Support Assistant / Dell SupportAssist / ASUS Armoury Crate / MyASUS / Acer Care Center / 华为电脑管家）：负责驱动、固件、BIOS 与电源/风扇控制，**默认保留 ⚠️**，只关推送通知。
- **商店预装推广**（Candy Crush 等）：可安全卸载 ❌；**严禁卸载** Microsoft Store、App Installer、WebView2、VCLibs / UI.Xaml / .NET 框架包、Windows 安全中心（`Remove-WcoAppxPackage` 已硬拦截）。

---

## 9. 不卸载只静音：弹窗处理（含 IFEO 风险）

对工作必需的软件（WPS / 搜狗 / 网盘），按安全优先级从低风险向高风险递进：
1. **应用内关闭**资讯、热点、广告推送开关。
2. **关闭系统通知**：设置 › 系统 › 通知（Win10：通知和操作）逐个关闭。
3. **禁用推送/更新计划任务或服务**（`Disable-WcoScheduledTask`、`Set-WcoServiceStartType`，可完整回退）。
4. **抓弹窗进程**：运行 T20（`t20-locate-popup-window.ps1`）定位前台窗口 PID/路径；通知气泡或无焦点弹窗抓不到时让用户先点一下弹窗。
5. **最后手段：IFEO 静音（🟠 HIGH，须用户明确同意）**。

### IFEO 屏蔽的风险与操作边界

- **本身属劫持技术（MITRE T1546.012）**：Microsoft Defender 会检测为 `Behavior:Win32/ifeoDebugger.DB` 并自动清除，企业 EDR 会告警。
- **按 exe 名全局生效**：严禁用于 `updater.exe`、`setup.exe` 等通用文件名；仅针对专用弹窗进程（实机核对）：WPS `wpscenter.exe`/`ksobulletin.exe`、搜狗 `SGDownload.exe`/`SogouNews.exe`、Flash 中心 `FFNewTask.exe`、2345 好压 `HaoZipPopup.exe`。
- **路径要求**：`Debugger` 只填展开后且经 `Test-Path` 验证存在的完整系统退出程序路径（如 `C:\Windows\System32\systray.exe`）；**严禁用 `rundll32.exe`**、空字符串或不存在路径（会弹报错框）；32 位程序视实测确认是否需同步写 WOW6432Node。软件升级改名后失效。
- **可逆命令（管理员，演练 → `-Apply` → `Export-WcoUndo`）**：
  ```powershell
  $ifeo = 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options'
  Set-WcoRegistryValue -Key "$ifeo\wpscenter.exe" -Name Debugger -Value "$env:SystemRoot\System32\systray.exe" -Type String -Kind ifeo -Risk HIGH -Apply
  ```
- **回退**：优先运行生成的 `undo.ps1`；手动撤销时**只删 `Debugger` 值**（`reg delete "...\Image File Execution Options\wpscenter.exe" /v Debugger /f`），**不要删整个子键**（里面可能有 `MitigationOptions` 等系统值）。

---

## 10. 快捷方式（.lnk / .url）参数劫持

推广软件常在桌面/开始菜单/任务栏 `.lnk` 目标后追加推广网址，或在桌面放 `.url` 广告图标。
- **只读排查**：统一跑 **T19**（`t19-audit-wmi-lnk-hijack.ps1`）、**T23** 第 4 节或调用 `Get-WcoShortcutArgument`（已覆盖桌面、开始菜单、任务栏固定目录及 `.url`）。
- **核对边界**：带 `--app=` 或特定网址参数的也可能是用户自建 PWA 网页应用，修改前先问用户。
- **修复**：用户确认后备份原 `.lnk` 到会话目录再清空 `$lnk.Arguments = ''; $lnk.Save()`，或走 T7 回收并重新固定；修好后又被改回说明存在后台守护/WMI，回查 T24/T25。

---

## 11. 其他广告与劫持载体

| 载体 | 只读检查入口 | 安全处置（严守边界） |
|---|---|---|
| **浏览器策略劫持** | T23 查 HKLM/HKCU `Policies\Google\Chrome`、`Microsoft\Edge`、`Mozilla\Firefox`；或访问 `edge://policy`、`chrome://policy` | 确认非单位 IT 下发后，仅删被写入的具体值（见 `software-uninstall.md`），**不删整个策略键** |
| **Native Messaging 宿主** | T23 查 Chrome/Edge/Firefox `NativeMessagingHosts\*` | 识别扩展可拉起的本地宿主程序，卸载对应扩展与宿主软件 |
| **浏览器配置直改**（`Preferences` / `Secure Preferences`） | T23 仅提示，不解析 | 浏览器 设置 › 重置设置；必要时新建配置文件 |
| **通知轰炸 / 系统推荐内容** | 设置 › 系统 › 通知；`edge://settings/content/notifications`、`chrome://settings/content/notifications` | 在系统设置里关：锁屏改图片/幻灯片并关花絮提示；开始菜单关推荐；隐私与安全›常规关设置建议；系统›通知关提示与建议。注：`DisableWindowsSpotlightFeatures` 策略**仅企业/教育版生效**，家庭/专业版用系统设置 |
| **hosts / 代理 / PAC / DNS** | T23 查 hosts 非注释行、WinINet（含死端口与 `Connections` 二进制单连接/拨号项）、WinHTTP、各网卡 DNS | 列给用户区分加速器/VPN/抓包工具。代理和 DNS 优先经设置/网卡恢复自动；**不推荐用 hosts 批量屏蔽广告域名** |
| **近期新增根证书** | T23 列 `Cert:\LocalMachine\Root`、`CurrentUser\Root` 近 180 天新增 | 来源不明先 `certmgr.msc` 导出备份再征求同意删除，拿不准交安全软件 |
| **文件关联被抢** | T23 / T25 只读列当前默认程序 | 仅通过 设置 › 应用 › 默认应用 改回；**禁止手改 `UserChoice`**（受系统哈希保护） |
| **右键菜单 / Winsock LSP** | T16（Shell 扩展）、T24（`netsh winsock show catalog`） | Shell 扩展用应用内开关或卸载，不手删 CLSID；LSP 异常属 🟠 HIGH，同意后 `netsh winsock reset` + 重启 |
| **卸载器套路 / "卸了又回来"** | T25 前后对比；识别挽留弹窗、反向勾选、"修复"伪装、URL 卸载项 | 追查同捆源、厂商助手、Windows Update 推送伴生包或 WPBT（ACPI 固件投放）；清源头而非反复卸载 |

---

## 替代软件推荐 & 下一步

- **常见干净替代**：安全中心 / 火绒（替 360/毒霸）、**7-Zip**（替好压/快压/巧压）、Edge/Chrome/Firefox 官网版（替 360/2345 浏览器）、SumatraPDF（替带广告 PDF）、CPU-Z/HWMonitor（替鲁大师）、Windows 更新+厂商官网（替驱动工具）、PotPlayer/VLC（替暴风）、微软拼音（替搜狗）、照片（替 XX 看图）。只从官网或 `winget` 下载。
- **命中后流转**：同意卸载 → `software-uninstall.md`；仅关自启 → `startup-audit.md`；仅去弹窗 → 本文第 9 节；用户保留 → 记录不动。
