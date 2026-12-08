# 常见陷阱与实战教训

**主题速查**：§1 [安全底线](#一安全底线绝不默认做)(1–14) · §2 [删除与权限](#二删除回收站与权限)(15–25) · §3 [扫描与误判](#三扫描与误判)(26–41) · §4 [自启动](#四自启动)(42–50) · §5 [卸载与流氓软件](#五卸载与流氓软件)(51–56) · §6 [迁移](#六迁移)(57–65) · §7 [性能与内存误区](#七性能与内存误区)(66–90)

---

## 一、安全底线（绝不默认做）

1. **不手删 `C:\Windows\WinSxS`。** System32 大量文件是指向 WinSxS 的硬链接，普通求和会虚高。只用官方 `Dism.exe /Online /Cleanup-Image /AnalyzeComponentStore` 与 `/StartComponentCleanup`（[MS Learn WinSxS](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/clean-up-the-winsxs-folder)）。

2. **不默认加 `/ResetBase`。** 执行 `/StartComponentCleanup /ResetBase` 后，**现有**已装更新将无法卸载；仅在用户明确知情并要求时执行。

3. **Win11 24H2 磁盘清理"约 8.63 GB 更新残留清不掉"是历史显示问题。** 微软 2024-10 已通过 KB5044384 缓解并移出已知问题列表，切勿因此手删 WinSxS。

4. **不碰 `C:\Windows\Installer` 与 `C:\ProgramData\Package Cache`。** 删后会导致 Office/VS/SQL Server 无法更新、修复或卸载（报 installation source is not available）。只读，用官方卸载程序卸载无用软件。

5. **不手删 DriverStore。** `C:\Windows\System32\DriverStore\FileRepository` 只能用 `pnputil /enum-drivers` 与 `pnputil /delete-driver oemXX.inf /uninstall`（见 `system-cleanup.md`）；扫描只测体积，>2 GB 时提示。

6. **不默认清卷影副本。** `vssadmin delete shadows /all` 会抹除全部系统还原点与"以前的版本"。只读查 `vssadmin list shadowstorage`，仅空间极紧且用户明确确认后才执行。

7. **不关 Windows Defender 提速。** 开发目录首选 Dev Drive；排除项属 🟠 HIGH 最后手段，仅排除可再生构建产物，不排整盘，**严禁 `-ExclusionProcess` 排除进程**（见 `performance-tuning.md`）。

8. **Defender 排除路径通配符有边界。** 文件夹 `*` 仅匹配一层（如 `D:\code\*\node_modules`），且**排除目录不会穿透其中的重解析点/junction**——junction 目标目录须单独排除（[MS Learn Exclusions](https://learn.microsoft.com/en-us/defender-endpoint/configure-extension-file-exclusions-microsoft-defender-antivirus)）。

9. **不关 Windows Update 提速。** 收益近零且风险极高，用"使用时段"避开工作时间即可；Win10 停服后更不可关。

10. **页面文件不要设为 0 或套固定倍数。** 微软推荐"系统管理的大小"。完整蓝屏转储需页面文件约 `内存 + 257 MB`；`0x3B`/`0x1A` 属蓝屏而非应用崩溃（[MS Learn Page File](https://learn.microsoft.com/en-us/troubleshoot/windows-client/performance/how-to-determine-the-appropriate-page-file-size-for-64-bit-versions-of-windows)）。

11. **休眠文件：`powercfg /h /type reduced` 缩约 30% 但移除休眠选项。** 若曾自定义大小先 `powercfg /h /size 0` 再改类型；`powercfg -h off` 会同时关快速启动，须用户确认不用休眠与快速启动（[Compact OS](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/compact-os)）。

12. **CompactOS 不是默认动作。** `compact.exe /compactos:query` 查询、`/compactos:always` 启用（Win10 1607 参考约省 2.75–3.7 GB）、`/compactos:never` 可逆；低速 CPU/机械盘可能略变慢，须用户同意。

13. **IFEO `Debugger` 静音弹窗属 🟠 HIGH，默认不做。** 属 MITRE T1546.012 劫持技术，Defender 报 `Behavior:Win32/ifeoDebugger.DB` 清除、EDR 告警，且按 exe 名全局生效。仅前述手段失效且用户同意时指向完整路径 `systray.exe`（禁用 `rundll32.exe`/空值）；回退只删 `Debugger` 值（详见 `bloatware-catalog.md` §9）。

14. **改注册表、驱动、系统组件前必留后路。** 注册表经 `Set-WcoRegistryValue` / `Remove-WcoRegistryKey`（先 `reg export` + `undo.ps1`）；动驱动/DISM 前先 `Checkpoint-Computer`（管理员，24 小时内限 1 个）。开 BitLocker 时用 `manage-bde -status C:` 核实恢复密钥已备份；纯进回收站清理无需还原点。

---

## 二、删除、回收站与权限

15. **移入回收站不释放空间。** 阶段 5/6 必须提醒用户清空回收站。

16. **以下命令永久删除不进回收站：** `rd /s /q`、`del`、`Remove-Item`、`Shift+Delete`、`robocopy /MIR`。统一用 `Invoke-WcoRecycle`（模板 7），在无回收站（U 盘/网络盘）、设为直接删除、超上限或策略未知时拒绝退化为永久删除。

17. **Temp 大量文件被锁属正常现象。** 正运行程序占用直接跳过，重启后再清；小目录（<10 MB）大面积锁定时直接跳过。

18. **`Program Files` 回收失败报错有误导性。** 非管理员下可能报 "This function is not supported on this system"，实为权限不足应提权；超长路径（>260）单独报错，勿混作占用。

19. **区分需要管理员的操作。** HKCU 不需要；HKLM、服务、根目录 `\` 计划任务（`schtasks /change` 即使属当前用户也报 Access denied）、驱动、DISM、`powercfg /h` 需管理员。普通项与提权项拆分脚本（`Start-Process powershell -Verb RunAs`）；`powercfg /setactive` 遇拒再提权（存疑）。

20. **原生命令失败要看退出码。** `schtasks`/`sc`/`reg` 失败不抛异常，切勿被 `| Out-Null` 吞掉错误，必须检查 `$LASTEXITCODE` 或用 `Start-Process -Wait -PassThru`。

21. **提权进程写日志用绝对路径。** 异账户 UAC 提权后 `$env:TEMP` 与 `HKCU` 可能指向管理员账户；日志传绝对路径/显式 `-OutDir`，HKCU 修改留回普通用户会话执行。

22. **临时/诊断脚本写到 `$env:TEMP\wco\` 并清理。** 勿散落在用户目录。

23. **`HKCR\*` 通配符枚举极慢。** HKCR 合并几十万节点，应分路径直查 `HKLM/HKCU\Software\Classes\{*,Directory,Directory\Background,Drive}\shellex\ContextMenuHandlers`。

24. **系统更新缓存只走官方方式。** 传递优化：磁盘清理或 `Delete-DeliveryOptimizationCache -Force`（[官方 FAQ](https://learn.microsoft.com/en-us/windows/deployment/do/waas-delivery-optimization-faq)）；`SoftwareDistribution` 只清 `Download`，或停 `wuauserv`/`bits`/`cryptsvc` 后把 `SoftwareDistribution` 与 `System32\catroot2` 改名 `.old` 再重启服务。

25. **浏览器和聊天软件缓存优先应用内清理。** 直接删私有数据库目录易损坏聊天记录或浏览器配置。

---

## 三、扫描与误判

26. **"疑似残留"不等于确认残留。** `DisplayName` 与目录名常不匹配（如 `VMware`、`Tencent`、`Kingsoft`、`JetBrains` 或商店应用）。未匹配项只标「疑似」，用 `Find-WcoLeftover` 打分交用户拍板。

27. **软件改名会导致交叉比对失配。** 改名后 `AppData` 旧目录名保留而注册表 `DisplayName` 变更时，须核查 `Get-Process` 路径避免误杀现役软件。

28. **勿用硬编码路径判"未装"。** 先 `Get-WcoInstalledProgram` 反查三处卸载注册表 `InstallLocation`，再扫多盘候选根与进程路径。

29. **非系统盘根目录 32 位十六进制隐藏目录多为视频流缓存。** 内含 `.ts`/`.m3u8`/`.hls`；先看 `LastWriteTime`，近期写入说明播放器在用，删除会打断播放且会自动重建。

30. **第三方软件搬家会留多种备份命名。** 如 `原目录名 - AppData`、`软件名_搬家目录_<数字>`；确认对应软件已卸载或 C 盘无 junction 指向后再回收。

31. **不能只凭顶层目录 `LastWriteTime` 判孤儿。** 搬家目标父目录时间很旧但内层软件仍活跃写入，须逐层核查子目录写入时间及 C 盘 junction 指向。

32. **非系统盘带版本号的 IDE 目录多为旧版残留。** 含版本号 + 半年以上未写入 + 卸载注册表无记录 → 标疑似旧版交用户确认。

33. **乱码目录名不代表损坏。** 老工具按 GBK 建的目录可显示乱码，用 `[IO.Directory]::GetDirectories()` 读真名并检查内容，严禁直接当作残留删除（实为现役聊天数据等高风险目录）。

34. **非系统盘只做根目录一级展开。** 禁止整盘 `-Recurse`，大目录再按需下钻一层。

35. **超大目录统计辅以 WizTree / TreeSize Free。** 它们直读 NTFS MFT，秒级核对并按文件 ID 对硬链接去重。

36. **硬链接会被普通遍历重复计算。** WinSxS 与微信 4.x 新旧目录迁移均含大量硬链接（[微信官方 FAQ](https://kf.qq.com/faq/250710MraIZj250710QniyAr.html)），释放空间应按上限估算说明。

37. **扫描绝不读取云文件占位符内容。** 算哈希或读流会触发 OneDrive/iCloud 自动下载水合；遍历跳过 `ReparsePoint` / `SparseFile` / `RecallOnDataAccess` 仅读属性长度，本地实际占用提示用户去云盘客户端查看。

38. **PS 5.1 `Get-ChildItem -Recurse` 会钻入 junction。** 遍历统计必须在进入目录前拦截 `ReparsePoint`（统一用 `Measure-WcoDirectory`），并用 `-LiteralPath` 防 `[`/`]` 被当通配符。

39. **Electron 应用更新器缓存常年堆积。** 扫 `*updater*`/`pending` 目录，与卸载列表核对后清理；可先用版本配置核查是否为未安装更新包。

40. **Python 全局 `site-packages` 易膨胀。** 建议改用 `uv venv` 等项目虚拟环境，勿反复手删全局包。

41. **WSL2 `ext4.vhdx` 不会自动回收空闲块。** WSL 内 `sudo fstrim -av`，再运行 `wsl --manage <发行版> --compact`（WSL 3.0.1+，见 `wsl --help`）或 `wsl --shutdown` 后 `diskpart compact vdisk`；`sparseVhd` 仍属实验特性，不默认推荐（见 `drive-migration-official.md`）。

---

## 四、自启动

42. **浏览器自启关后复发：需三步逆向闭环。** ① 关浏览器自身开关 → ② 写 `Policies` 组策略锁死防回写 → ③ 用 `Set-WcoStartupApproved` 关 Run 项（顺序不可反，命令见 `startup-audit.md`）。

43. **Chrome 没有 Startup Boost（启动提升）。** Startup Boost 属 Edge 专属；Chrome 对应机制是"关闭后继续运行后台应用"（`BackgroundModeEnabled`）+ Run 项。

44. **"开机直接弹出 Edge 窗口"查两处。** Edge ≥153 策略 `LaunchEdgeOnWindowsStartupEnabled = 0`；Win11 设置 › 账户 › 登录选项"自动保存可重启应用"（`RestartApps`）。

45. **任务管理器禁用不删 Run 值，只写 StartupApproved。** 路径 `...\Explorer\StartupApproved\{Run,Run32,StartupFolder}`：首字节 `02`/`06` 启用、`03`/`07` 禁用，缺省即启用；审计必读此状态，禁用统一走 `Set-WcoStartupApproved`。

46. **隐藏自启点用 Autoruns + T24 查全。** 覆盖 Winlogon、Active Setup、AppInit、策略 Run、IFEO、WMI、隐藏任务等 20+ 处；Autoruns 取消勾选即可逆禁用（详见 `startup-mechanisms.md`）。

47. **`msedgewebview2.exe` 不是 Edge 自启。** 属桌面应用内嵌 WebView2 运行时，核查 Edge 自启只看 `msedge.exe`，禁止卸载 WebView2。

48. **"复活型"软件必先切源头：** WPS 改 `HKCU\Software\Kingsoft\Office\6.0\Common\updateinfo` 的 `UpdateMode` 与 `LastUpdateMode` 为 `manual` 再禁任务与 `wpscloudsvr`；网盘/迅雷需单禁 `YunDetectService`/`XLServicePlatform`/`ThunderNetwork` 服务；搜狗须在设置关云候选/资讯并禁任务（防火墙规则写 exe 绝对路径）。

49. **服务禁用可能被计划任务/修复服务拉回。** 需同步检查关联计划任务；Windows Update 服务原本就不应禁用。

50. **调整服务/任务后部分效果滞后体现。** 如关 Windows Search 后对 Outlook 的影响需重启观察，勿立即盲目回退。

---

## 五、卸载与流氓软件

51. **卸完并重启复扫才算完成。** 卸载器结束仅能汇报"已启动卸载程序"，经 `Get-WcoInstalledProgram` + `Find-WcoLeftover` 复扫消失后才能称"已卸载"。

52. **自保护软件（360 等）按序升级处置。** 先软件内关自保 → 官方卸载 → 重启（**重启前勿删驱动文件**）→ 建还原点进安全模式（设置›恢复›高级启动，Win10/11 F8 无效）；**禁止先 `Stop-Process -Force` 硬杀或用 `Remove-Item` 删驱动**，绝不 `irm | iex`。

53. **钉钉保镖（`AlibabaProtect`）标准卸载残留处置。** 官方卸载 → 重启 → 仍在则 停止→禁用→`Remove-WcoService`（不行则安全模式），禁用 `sc delete` + `rd /s /q` 硬删。

54. **WPS 卸载后 Kingsoft 目录体量大。** 可清理旧版 `addons\pool\win-i386\` 与产品子键，**严禁删 `HKCU\Software\Kingsoft` 共享根键**。

55. **禁止用服务通配符批量删除。** `360*`、`*2345*` 易误伤且 `Get-Service` 看不到驱动；必须核对 `PathName` 逐项操作。

56. **首页改回又秒还原属驱动/服务级劫持。** 停反复改注册表，用 T23/T24/T25 定位写入源并交安全软件清理。

---

## 六、迁移

57. **软件本体装 D 盘不等于 AppData 搬走。** IDE 与 AI 客户端缓存常仍写 C 盘 AppData，优先找内置数据路径设置/环境变量，再考虑 `mklink-migration.md`。

58. **微软从未官方支持用 junction 搬 AppData。** 官方文件夹重定向列表亦不含 `AppData\Local`（[Folder Redirection](https://learn.microsoft.com/en-us/windows-server/storage/folder-redirection/folder-redirection-using-group-policy)），junction 仅作兼容预检后的兜底。

59. **跨盘复制统一用 `robocopy` 且必带 `/XJ`。** `robocopy` 默认跟随 junction（`/XJ` 排除它）且默认保留稀疏文件属性（`/sparse` 默认 yes，可用 `fsutil sparse queryflag` 核实）；`xcopy` 默认复制链接指向目标，已不再推荐。推荐参数 `/E /XJ /COPY:DAT /DCOPY:DAT /R:1 /W:1` 并核对文件数+体积，写入 `.ps1` 避免 bash/cmd 参数误解析（[robocopy](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/robocopy)）。

60. **微信 / QQ / 腾讯会议禁止用 mklink 迁移。** 必须用各自内置"存储位置/文件管理"迁移（见 `chat-apps-migration.md`）。

61. **微信 4.x 迁移存储后 `%APPDATA%\Tencent\xwechat` 仍留 C 盘。** 退出后仅安全清理 `log`/`crashinfo` 等临时子目录，严禁删除 `config`/`login`。

62. **OneDrive 不支持同步 junction / 符号链接。** 会卡在"正在处理更改"或同步失败（[OneDrive 限制](https://support.microsoft.com/en-us/office/restrictions-and-limitations-in-onedrive-and-sharepoint-64883a5d-228e-48f5-b3d2-eb39e07630fa)），必须用内置变更文件夹位置。

63. **Chrome 程序目录禁止用 junction 迁移。** Chrome 127+ 应用绑定加密与路径强绑定，易致解密失败、闪退或默认浏览器异常；须卸载重装到 D 盘或仅迁数据目录，MSIX/Store 目录亦慎用 junction。

64. **迁移后必做三步验证。** ① `(Get-Item <路径> -Force).LinkType` 为 `Junction` 且指向目标盘；② 在 C 盘原路径建测试文件于目标盘可见；③ 一周后复查原盘未回涨（或 ProcMon 验证无绕过重写入）。

65. **AI 模型与包缓存用官方环境变量迁移，不用 mklink。** 如 `OLLAMA_MODELS`、`HF_HOME`（详见 `drive-migration-official.md`），设置后重启对应服务/终端。

---

## 七、性能与内存误区

66. **不推荐任何"内存清理"工具。** 强清工作集（`EmptyWorkingSet`）与待机列表制造"可用内存变多"假象，后续需重新从盘硬读回来反而更卡。

67. **内存占用 80% 不等于紧张。** Windows 主动用空闲内存做磁盘缓存（可用 = 空闲 + 待机），持续极低可用 + 高硬错误率才算瓶颈。

68. **SSD + ≥8 GB 机器勿随手禁用 `SysMain`。** 先查 `Get-PhysicalDisk | Select MediaType`，SSD 上 `SysMain` 有助冷启动与内存压缩协同。

69. **TRIM 保持 Windows 默认开启即可。**

70. **Windows Search 索引范围忌覆盖大型代码仓。** 只索引用户库与开始菜单，找源码用 Everything 降低后台 I/O。

71. **电源计划默认「平衡」。** 「卓越性能」会关掉节能项拉低笔记本续航，仅在台式机且用户要求时启用。

72. **视觉效果选"调整为最佳性能"须勾回"平滑屏幕字体边缘"。** 否则文字发虚。

73. **NTFS 最后访问时间先查再动。** 新版 Windows 已默认为"系统管理"（`fsutil behavior query disablelastaccess`），勿盲改。

74. **Nagle/TCP 调参（`TcpAckFrequency`/`TCPNoDelay`）对普通上网无收益。** 若个别联机游戏实测需要，须写到对应网卡接口键 `HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\{GUID}` 下（全局键不生效），先备份并测速无效即回退。

75. **DoH（DNS over HTTPS）在部分网络环境会拖慢解析。** 切换前后测速，变慢即还原。

76. **零收益高风险伪优化一律不做。** 禁用保留存储、彻底关搜索索引、禁 IPv6、改 `SvcHostSplitThresholdInKB` 合并 svchost、把服务全改手动——易致更新、搜索或网络崩溃。

77. **代理/VPN 退出后断网：查死端口、`Connections` 与 IPv6 泄漏。** 客户端异常退出常遗留 `ProxyEnable=1` 指向死端口 `127.0.0.1:<port>`；改注册表后需调 `wininet.dll!InternetSetOption`（39/37）+ `DnsFlushResolverCache()` 立刻刷新浏览器；确认仅 IPv4 代理存在泄漏时再按需评估 `ms_tcpip6`（`performance-tuning.md` §四）。

78. **虚拟机虚拟网卡（`VMnet8`/`VirtualBox`/`TAP-Windows`/`QMTAP`）误配默认网关或低跃点数会劫持直连。** 关掉 VPN 后直连流量被黑洞网关吞噬；清理虚拟网卡假网关并将 `InterfaceMetric` 调高（如 `500`）。

79. **浏览器切标签卡顿：排查 Edge `SleepingTabsTimeout` 极短策略与电池模式下无线网卡节能索引。** `HKLM\SOFTWARE\Policies\Microsoft\Edge\SleepingTabsTimeout=15` 会导致 15 秒重载；笔记本用电池时电源子项无线节能索引（GUID `12bbebe6-58d6-4636-95bb-3217ef867c1a`）设为 2/3 会增首包延迟，建议调回 `1`（低节能）。

80. **卸载后仍后台常驻：核查独立安全/反作弊子组件（`edrAgent`/`Edrservice`、`WeGameProcService`/`WeGameDriver764`、`npggsvc`）、孤儿任务与 `StartupApproved` 幽灵。** 这类组件常独立注册卸载与驱动，用 T24 检出目标文件已失踪的孤儿任务/服务/驱动与遗留虚拟网卡。

81. **自建开机/登录脚本弹黑框：`powershell.exe`/`pwsh.exe` 直接跑必由 `conhost.exe` 闪黑框且占高内存，改 `wscript.exe //B //NoLogo wrapper.vbs` 调用 `WScript.Shell.Run ..., 0, False` + 互斥锁即可彻底零窗口运行（内存约 ~25 MB vs 140 MB）。**

82. **Win11 Recall 快照（`%LOCALAPPDATA%\CoreAIPlatform.00\UKP\{GUID}`）与 2025–2026 AI IDE/Agent 目录（`.workbuddy*`/`.zcode`/`.meituan-catpaw`/`DoubaoWork`/`*-updater`）静默占数十 GB。** 先由用户确认现役工具，仅清理已装完 `*-updater\pending` 并在系统设置关闭不需要的 Recall 快照。

83. **关代理或重启后 `ProxyEnable=0` 仍断网：`HKCU\...\Internet Settings\Connections` 二进制（`DefaultConnectionSettings`/`SavedLegacySettings` 及拨号项 `byte[8]` 的 `0x02/0x04/0x08` 标志与失效 PAC）未复位。** 清理编码异常连接项后逐连接调用 `InternetSetOptionW(75)` 复位直连（`performance-tuning.md` §四）。

84. **有线口接桥接光猫误拿 DHCP 假网关抢占路由，或容器/虚拟机遗留 `vmware_bridge` 绑定与 `excludedportrange` 静态端口占用。** 核查多默认网关跃点数抢占与带 `*` 静态端口段，备份后精准清理。

85. **关掉软件自启与服务后仍开机偷跑：排查隐藏 MSIX/商店唤醒配套包（`AppListEntry="none"` + `windows.backgroundTasks` `systemEvent`/`timer` + `runFullTrust`）。** 先核 `AppxManifest.xml` 无主程序/解码依赖再经同意卸载；若主程序含 `.msix` 会静默重装，须写入 `HKCU\...\BackgroundAccessApplications\<PackageFamilyName>` `Disabled=1`/`DisabledByUser=1` 锁死为「从不」。

86. **禁用 `SysMain` 叠加 `DisablePagingExecutive=1` 会令 16 GB 机器内存压缩完全停摆，恢复后当前会话热启可能报 `7023`。** 改回自动与 `0` 后热启因内核启动未初始化压缩存储而报 7023 属正常现象，重启即上线，勿误判回退。

87. **第三方"低延迟优化脚本"误禁核心 PnP 设备与盲删 OEM 出厂驱动。** 核查 `Get-PnpDevice` 中 `ACPI\PNP0100*`（计时器）、`ROOT\COMPOSITEBUS\*`、`ROOT\UMBUS\*` 是否为 `CM_PROB_DISABLED`；对签名有效且早于装机时间的 OEM 依赖驱动勿凭名字陌生直接删除。

88. **区分 `ReparsePoint` 类型：勿把空 `LinkType`/`Target` 云占位目录当断裂 Junction；搬家迁移后同步修复服务 `ImagePath` 错配。** OneDrive/iCloud 占位目录 `LinkType` 与 `Target` 为空；清理真死链壳在 PS 5.1 必用 `[IO.Directory]::Delete($p, $false)` 或 `rmdir`（禁 `Remove-Item -Recurse`）。浏览器等迁回后须同步修正 `GoogleChromeElevationService` 等服务旧路径，消除 Event `7000` 报错。

89. **Electron / Chromium 桌面端瘦身：先核 `config.json` 的 `curVersion` 与 `readyInstaller` 再删孤儿更新包；手动只清 `Cache`/`Code Cache`/`GPUCache`/`Dawn*Cache`/`v8-compile-cache`/`wasm`/`Service Worker\CacheStorage`，严禁碰 `Local Storage`/`IndexedDB`/`Network` 及乱码父目录下近期活跃的现役数据。**

90. **性能诊断坚持"连续采样 + 时间轴交叉核对"，杜绝单帧幻觉与过度调参。** ① GPU 频率功耗连续多秒采样 `nvidia-smi` 防瞬时 `P0` 误判；② `Kernel-Processor-Power` Event `37` 对照 `Kernel-General` ID `12` 开机时间，仅开机 1 分钟内一次属 BIOS/EC 启动交接；③ 近 30 天无 `Display`/`nvlddmkm` TDR 报错勿强改短 `TdrDelay` 至 2 秒，免得重负载渲染误触发驱动重置。
