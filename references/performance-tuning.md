# Windows 系统性能调优

> 覆盖电源、视觉、磁盘、网络、文件系统、索引、Defender 与常见误区。风险分级：🟢 **LOW** · 🟡 **MEDIUM** · 🔴 **HIGH** · ⛔ **CRITICAL**；只推实测有效项。

---

## 一、电源计划与视觉效果

- **电源计划（默认保持「平衡」）**：现代 CPU Boost 下"平衡"与"高性能"差距极小（t14 只读检查，不自动改计划）。仅台式机且用户要求长期渲染/编译/游戏时切「高性能」（`powercfg /setactive 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c`，回退平衡 `381b4222-f694-41f0-9685-ff5bb260df2e`）或工作站启用「卓越性能」（`powercfg -duplicatescheme e9a42b02-d5df-448d-aa00-03f14749eb61`）。笔记本用系统电源模式，不改电源计划（AC/DC CPU 上限可用 `/setacvalueindex`/`/setdcvalueindex ... SUB_PROCESSOR PROCTHROTTLEMAX`）。
- **视觉效果**：系统属性 › 高级 › 性能设置选「调整为最佳性能」后，**必保留「平滑屏幕字体边缘」(ClearType)、「显示缩略图」、「显示窗口阴影」**；可关控件/任务栏/窗口最大最小化/淡入淡出及指针阴影。老机器有感，新机几乎无感。

---

## 二、磁盘、文件系统与搜索索引

- **TRIM 与碎片整理**：用 `Get-PhysicalDisk | Select FriendlyName, MediaType` 区分（`4`=SSD, `3`=HDD）。Windows 默认开启 TRIM（`fsutil behavior query DisableDeleteNotify` 为 `0`）并每周自动优化；**禁对 SSD 碎片整理**，仅 HDD 按需 `defrag C: /O /V`（SSD 手动触发 `defrag D: /O /L`）。磁盘写入缓存：台式+UPS 可开启（🟡 MEDIUM），笔记本保默认防断电丢数据。现代 SSD TBW 充足，索引写入损耗可忽略。
- **文件系统**：`NtfsDisableLastAccessUpdate` Win10 1803 起默认系统管理（`fsutil behavior query disablelastaccess` 查，不盲改）；8.3 短文件名已默认禁用；NTFS `$LogFile`（64 MB）一般不动。
- **搜索索引**：`control /name Microsoft.IndexingOptions` 只索引用户库/开始菜单/Outlook，**排除系统盘根与大型代码库**；不用 Outlook 全文搜索时，可用 MFT 搜索工具 **Everything** 替代并评估禁用 `WSearch`。

---

## 三、网络性能优化与断网排障

### 3.1 TCP / Nagle / DoH
- **TCP 自适应复位（🟢 LOW）**：部分加速器会篡改关闭，确保千兆跑满：
  ```cmd
  netsh int tcp set global autotuninglevel=normal
  ```
  `Get-NetTCPSetting | Select SettingName, CongestionProvider`（Win11 默认 `CUBIC`）。游戏有线网卡跳 ping 可尝试在网卡属性关闭「节能以太网 (EEE) / 环保节能」（因驱动而异）。
- **Nagle 算法（🟡 MEDIUM，仅电竞联机）**：普通上网无收益。网传写全局 `Tcpip\Parameters` 无效，**必须写入活跃网卡具体接口 `HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\{AdapterGUID}`**（`TcpAckFrequency=1`、`TCPNoDelay=1`），先 `Set-WcoRegistryValue` 留痕，无效即撤销。
- **DoH 加密 DNS（🟢 LOW）**：Win11 在 WiFi/以太网属性设加密 DNS；部分网络可能变慢，改前后测速。

### 3.2 代理/VPN 关后断网、多网关抢占与无线节能排障（对应 T23）
1. **死代理与 `Connections` 二进制残留**：异常退出/关机常留 `ProxyEnable=1` 死端口或使 `HKCU\...\Internet Settings\Connections`（`DefaultConnectionSettings` / `SavedLegacySettings` / PPPoE 拨号项）第 8 字节保持 `0x02`/`0x03`/`0x08`/坏 PAC/乱码项名，导致重启仍断网直至重开代理。修复：先备份 `Connections`，同步 `ProxyEnable=0`、清 `AutoConfigURL`、清理编码损坏项后逐连接调 `wininet.dll!InternetSetOptionW(75)`（直连）+ `InternetSetOption(39/37)` + `DnsFlushResolverCache()`；守护脚本宜监听 `SessionEnding`/`WM_QUERYENDSESSION`。
2. **虚拟网卡与多物理网卡假网关（🟡 MEDIUM）**：`VMnet8`/`TAP-Windows`/`QMTAP` 带默认网关或低 `InterfaceMetric` 会在关代理后吞噬直连；应清虚拟网卡默认网关并设高跃点数（`Set-NetIPInterface -InterfaceMetric 500`）、清闲置 `vmware_bridge` 绑定或 `pnputil /remove-device` 清幽灵网卡。无线主网+有线接桥接光猫时，DHCP 下发的不可路由假网关（如 `192.168.1.1`）会致设置主页与拨号转圈超时，备份原配置后移除假网关/调高跃点数。`netsh int ipv4 show excludedportrange protocol=tcp` 若遗留带 `*` 静态排除端口占用调试端口，核实后 `delete excludedportrange`。
3. **Edge 休眠标签 / 无线电池节能**：`HKLM\...\Edge\SleepingTabsTimeout = 15` 会致切标签 15s 重载，可调为 `900` 或默认；笔记本电池模式下电源子项无线节能索引（GUID `12bbebe6-58d6-4636-95bb-3217ef867c1a`）设为 2/3 会增首包延迟，建议改 `1` 低节能：`powercfg /setdcvalueindex SCHEME_CURRENT 19cbb8fa-5279-450e-9fac-8a3d5fedd0c1 12bbebe6-58d6-4636-95bb-3217ef867c1a 1` + `powercfg /setactive SCHEME_CURRENT`。
4. **IPv6 泄漏**：仅当用户确认 VPN 仅接管 IPv4 发生泄漏时才评估主网卡禁用 `ms_tcpip6`；平时保持默认。

---

## 四、Defender 与开发目录（Dev Drive 优先，排除项属 🟠 HIGH）

- **首选 Dev Drive**：Win11 22621.2338+（ReFS，≥50 GB，建议 ≥16 GB 内存），设置 › 系统 › 存储 › 高级存储设置 › 磁盘和卷 创建；必须满足**受信任（`fsutil devdrv query/trust D:`）+ Defender 实时保护开启**才启用低开销异步"性能模式"（VHD 移动或重挂载后需重新 `trust`）。已有分区不可原地转换；包缓存迁移见 `drive-migration-official.md`。
- **排除路径（🟠 HIGH 最后手段，须逐项确认）**：`Add-MpPreference -ExclusionPath` 会彻底跳过实时拦截，**严禁排除整盘/`%USERPROFILE%`/`Downloads` 或 `-ExclusionProcess` 进程**；仅可针对具体项目 `node_modules`/`target`/`build` 或 JetBrains/Gradle 缓存添加（不穿透其中 junction，须对目标单独加），回退 `Remove-MpPreference`。

---

## 常见误区辟谣 & 诊断原则

- **禁用 `SysMain` 不会提速**：SSD + ≥8 GB 关掉不仅慢冷启动，叠加 `DisablePagingExecutive=1` 还会令内存压缩停摆（`memory-optimization.md`）。
- **不关 Windows Update / Defender**：提速 <1% 而风险极高；Win10 停服后更不可关。
- **不装“xx 优化大师”**（假清理工作集 `EmptyWorkingSet` + 装广告），**32 GB+ 内存对普通办公无显著收益**。
- **防单帧幻觉与伪优化反噬**：① `nvidia-smi` 须连续多秒采样（如 `-l 1`）防止桌面瞬时唤醒误判 `P0` 死锁；② `Kernel-Processor-Power` Event `37` 对照 `Kernel-General` ID `12` 开机时间，仅开机 1 分钟内发生属 BIOS/EC 启动交接；近 30 天无 `Display`/`nvlddmkm` TDR 报错时勿缩短 `TdrDelay`；③ 排查 `Get-PnpDevice` 确认 `ACPI\PNP0100*`/`ROOT\COMPOSITEBUS\*`/`ROOT\UMBUS\*` 未被脚本误禁，对早于装机且有效签名的 OEM 驱动勿盲删。

---

## 快速操作清单与验证对比

- **低风险快做**：保持电源「平衡」、视觉保留字体平滑、按需禁用 `DiagTrack`（与非 MDM 机 `dmwappushservice`）、开发目录上 Dev Drive、审计自启（`startup-audit.md`）并排查内存泄漏/bloatware。
- **对比指标**：开机耗时（T0）、空闲可用内存 `(Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory`（避免中文系统找不到英文性能计数器）、进程/计划任务/服务数、`powercfg /getactivescheme`。
