# 内存优化参考手册（含批判性分析）

> **核心真相**：第三方"内存清理工具"（360 内存清理、CCleaner、Mem Reduct、Razer Cortex 等）均为 **安慰剂或负优化**——调用 `EmptyWorkingSet` 强行把页从工作集移入 Standby / Modified 列表以制造"可用内存暴增"假象（Mem Reduct 甚至会清空 Standby 文件缓存），导致后续高频硬缺页与磁盘额外写入，机器反而更慢。

---

## 一、Windows 内存认知与无效清理对比

- **5 种状态**：`Free`/`Zeroed`（空闲）、`Standby`（文件缓存，可随时回收复用，**不应该被清空**）、`Modified`（待写回磁盘页）、`Active Working Set`（进程当前占用）。
- **核心判断指标**：**`Available = Free + Standby`**。物理内存使用率 80% 不等于内存紧张；仅当 Available 长期偏低（<500 MB）且伴随高频硬缺页时才需要治理。
- **监控原则**：用 CIM 读取 `Win32_OperatingSystem`（`FreePhysicalMemory`、VirtualMemory 差值），**避免硬编码 `Get-Counter` 英文计数器路径**（中文系统会找不到计数器）。常用官方工具：Sysinternals **RAMMap** / **Process Explorer**、`resmon.exe`、任务管理器。

---

## 二、真正有效的 5 类内存优化

1. **削减开机常驻与自启进程**：每个常驻省 50–200 MB，直接降低基线占用（见 `startup-audit.md`）。
2. **定位真实内存泄漏进程（对应 T15）**：运行 `t15-detect-memory-leak.ps1` 先打基线 CSV，等待 ~30 分钟后**再次运行对比**（按 `Id + Name` 双键与同一份基线比对 `WorkingSet` 增量 >50 MB；不可同次即刻自比）。常见于老版浏览器 GPU 进程、Java 应用、Electron/Adobe 旧版，处置靠升级或定时重启。
3. **浏览器 Memory Saver（内存节省程序）**：在 Chrome/Edge 设置 › 性能 打开，100+ 标签页通常可省 1–4 GB 且不影响后台音视频播放。
4. **开发/应用层参数上限**：JetBrains 在 Help › Change Memory Settings 调 `-Xmx`（`idea.max.intellisense.filesize` 只是分析文件上限，非内存设置）；VS Code 在 `settings.json` 设 `"typescript.tsserver.maxTsServerMemory": 4096` 并停用无用扩展；本机开发数据库保默认不套服务器 50%–70% 规则；Docker 用 `-m 4g`；Node 当前窗口用 `$env:NODE_OPTIONS="--max-old-space-size=4096"`；本地大模型按需限显存/加载规模。
5. **物理内存硬件边界**：4 GB→升 8 GB、8 GB→16 GB（多标签）、16 GB+IDE/Docker→32 GB。

---

## 三、页面文件与 `SysMain` / 内存压缩排查（必看）

- **页面文件（`pagefile.sys`）**：**保持「系统管理的大小」**（不要设 0，也不要套 1–1.5× 表格；蓝屏转储、SQL Server/部分应用必需）。用 `Get-CimInstance Win32_PageFileUsage` 核查 `PeakUsage` 与 `AllocatedBaseSize`；大小与迁移 D 盘规则唯一以 **`system-cleanup.md` "页面文件（pagefile.sys）"节**为准。
- **排查 `SysMain` 禁用 + `DisablePagingExecutive=1` 导致内存压缩停摆**：
  部分"极限优化脚本"会同时禁用 `SysMain` 并将 `HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management\DisablePagingExecutive` 设为 `1`。在 16 GB 及以下 SSD 电脑上，这会直接导致 `Memory Compression`（内存压缩）停摆并加剧卡顿。
  - **诊断**：跑 `t13-baseline-memory.ps1` 或 `full_scan.ps1 [T13]` 核查 `SysMain`、`Get-MMAgent.MemoryCompression` 与 `DisablePagingExecutive`。
  - **恢复与 7023 重启边界**：将 `SysMain` 设回 `Automatic` 并将 `DisablePagingExecutive` 改回 `0`。若当前会话原本就带着 `=1` 启动，热启 `SysMain` 或调用 `Enable-MMAgent -MemoryCompression` 会因内核启动未初始化压缩存储而报 `7023`（`The restart operation failed`）——属正常现象，**重启一次即可上线**（重启后用 `Get-Process 'Memory Compression'` 验证）。

---

## 四、检查清单 & 红线

- [ ] 减少不必要自启（`startup-audit.md`）
- [ ] 核查 `SysMain` / 内存压缩 / `DisablePagingExecutive` 未被伪优化脚本破坏（`T13`）
- [ ] 打开浏览器 Memory Saver 并用 `T15` 排查持续增长泄漏进程
- [ ] 确保页面文件启用（系统管理，禁设 0）；禁装"内存清理工具"、禁频繁调用 `EmptyWorkingSet`、禁关 Windows Defender
