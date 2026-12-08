# 系统级安全清理

> 系统层面安全清理不碰用户私人文件，但部分需管理员权限。**普通用户永远优先走微软官方入口**，脚本只补覆盖不到的开发缓存、聊天软件与卸载残留。

---

## 一、微软官方清理入口（优先自助）

1. **设置 › 系统 › 存储 › 清理建议**（Win11）：按临时文件、大/不常用文件、云同步、未用应用四类核对清理。
2. **设置 › 系统 › 存储 › 存储感知**：默认关闭（空间不足且从未设置时 Windows 可能自动启用）。建议设为**磁盘空间不足时 / 每周**运行，回收站保留 **30 天**，临时文件开启，云内容 30 天转在线；**"下载"文件夹自动清理默认"从不"，替用户打开前必须确认**（且按不可找回对待）。仅作用于 C 盘，其他盘见"其他驱动器上的存储"。
3. **Win11 存储页 UAC 说明**：Build 26100/26200.7705（KB5074105）后整页触发 UAC，26100/26200.8524（KB5089573）已改为仅点进"临时文件"弹 UAC（属正常机制）。非提权临时文件不列"Windows 更新清理"时用管理员 `cleanmgr`。
4. **图形化引导**：Microsoft PC Assist / 微软电脑管家；`wsreset` 重置商店缓存；"新内容保存位置"把新文档/下载/应用改存 D 盘；OneDrive 开启文件按需。

---

## 二、`Windows.old` 与系统磁盘清理（`cleanmgr` / DISM）

- **`C:\Windows.old`（升级后 10 天回退包，🟠 HIGH，10–30 GB）**：删除即无法回退旧系统。10 天内默认不动；用户确认不回退后通过 **清理建议 / `cleanmgr` → "以前的 Windows 安装"** 清除，**禁止 `Remove-Item` 或改权限硬删**。
- **`cleanmgr`**：运行选 C 盘 → 必点**"清理系统文件"** → 勾选 Windows 更新清理（通常省 1–5 GB）、缩略图、传递优化、错误内存转储等；可用 `cleanmgr /sageset:99` 固化方案后 `cleanmgr /sagerun:99` 静默复用。
- **DISM 组件存储（WinSxS，参见 T22）**：
  - `Dism /Online /Cleanup-Image /ScanHealth`（只读）→ `/StartComponentCleanup`（安全清理被取代旧组件，命令行手动跑不留 30 天宽限期）。
  - **不默认加 `/ResetBase`**（加后现有已装更新将无法卸载）。Win11 24H2 曾报的 8.63 GB 更新清理显示问题微软已于 KB5044384 缓解，**任何情况都绝不手删 WinSxS**。
- **BitLocker 预检**：深度清理或建还原点前先 `manage-bde -status C:`，确认已开启加密时 48 位恢复密钥已在微软账户备份。

---

## 三、休眠文件、页面文件、转储与驱动/传递缓存

- **休眠文件（`hiberfil.sys`，约占物理内存 ~40%）**：
  - 全关（移除休眠并禁用快速启动，笔记本慎关）：管理员 `powercfg -h off`（恢复 `-h on`）。
  - **折中仅留快速启动（约缩小 30%，去掉休眠选项）**：先 `powercfg /h /size 0` 恢复系统管理，再 `powercfg /h /type reduced`。
- **页面文件（`pagefile.sys` — 本仓库唯一权威说明）**：
  - **默认保持「系统管理的大小」**（上限约 `max(3×内存, 4 GB)` 且 ≤ 卷容量 1/8；禁用"1–1.5 倍内存"旧经验，也不得设为 0）。崩溃转储依赖它（完全转储约需 `内存 + 257 MB`），无微软来源支持"最低 1024 MB / 关掉报 0x3B/0x1A"的说法。
  - C 盘极紧且有第二块**本地固定**盘时：取消自动管理 → D 盘设"系统管理的大小" → **C 盘保留较小页面文件或系统管理** → 重启生效。
- **DriverStore 旧版驱动包（`C:\Windows\System32\DriverStore\FileRepository`）**：**严禁手删**。用 `Measure-Object` 统计大小（>2 GB 提示清理），`pnputil /enum-drivers` / `dism /online /get-drivers /format:table` 找同名多版本保留最新；管理员建还原点后执行 `pnputil /delete-driver oemXX.inf /uninstall`（占用时按需 `/force`；非 PnP 过滤驱动用安全模式处理）。
- **传递优化（Delivery Optimization）**：用 `cleanmgr` 勾"传递优化文件"或管理员 **`Delete-DeliveryOptimizationCache -Force`**，**勿手删目录**；可选组策略键 `HKLM\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization` 值 `DOModifyCacheDrive`（🟡 MEDIUM，须记录撤销）改目录到非系统盘。
- **崩溃转储与错误报告**：稳定且无需排查蓝屏时，`C:\Windows\MEMORY.DMP`、`Minidump\`、`WER` 优先走 `cleanmgr`（系统错误内存转储文件），`%LOCALAPPDATA%\CrashDumps` 走 T7 回收。

---

## 四、应用/开发缓存官方清理 & 硬黑名单

> **统计口径**：WinSxS 与微信 4.x（旧 `WeChat Files` → `xwechat_files`）含大量硬链接，普通求和高估可释放量，需按文件 ID 去重（WizTree 或 `fsutil hardlink list`）。清前关闭程序，兜底手删走 T7 回收站。

| 目标 | 位置线索 | 优先官方做法与注意事项 |
|---|---|---|
| DirectX / NVIDIA 着色器 | `%LOCALAPPDATA%\D3DSCache` / `NVIDIA\DXCache`、`GLCache` | 先试 `cleanmgr` 勾 DirectX 着色器；NVIDIA 控制面板调大小或关游戏走 T7；`NVIDIA\Installer2` 只报不删，`Downloader` 可回收 |
| 剪映 / Adobe 媒体缓存 | `%LOCALAPPDATA%\JianyingPro\User Data\Cache` / `%APPDATA%\Adobe\Common\Media Cache*` | 应用内设置清除缓存（绝不删草稿；Adobe 可顺手改到 D 盘） |
| conda / Maven / Gradle | `.conda\pkgs` / `.m2\repository` / `.gradle\caches` | `conda clean --all --dry-run` → 执行；`mvn dependency:purge-local-repository`（留 `settings.xml`）；`gradle --stop` 后自动或 T7 |
| 现代开发包 CLI 矩阵 | npm / pnpm / pip / uv / NuGet / Go / Docker | `npm cache clean --force`、`pnpm store prune`、`uv cache prune`、`pip cache purge`、`nuget locals all -clear`、`go clean -modcache`、`docker builder prune -f` |
| Win11 Recall 快照 | `%LOCALAPPDATA%\CoreAIPlatform.00\UKP\{GUID}`（社区路径） | 设置 › 隐私和安全性 › Recall 和快照 关停并清除；`Dism /Online /Get-FeatureInfo /FeatureName:Recall` 只读核 |
| Defender 扫描历史 | `C:\ProgramData\Microsoft\Windows Defender\Scans\History` | **绝不手删**（受保护），在安全中心看，保留期由 `ScanPurgeItemsAfterDelay` 控制 |

### 永不删除的目录（硬黑名单）
- `C:\Windows\WinSxS`（只用 DISM `StartComponentCleanup`）
- `C:\Windows\Installer`（MSI 修复/卸载源，绝不触碰）
- `C:\ProgramData\Package Cache`（VS/VC++/.NET 安装源，走卸载或 VS `--nocache`）
- `C:\Recovery`（`reagentc /info` 只读查 WinRE）
- `C:\Windows\System32\DriverStore`（只用 `pnputil`）

### 注册表残留边界（仅"卸载不干净"可选，节省极微）
用 `Find-WcoLeftover` 只读打分 + 逐项确认，删除走 `Remove-WcoRegistryKey`（先 `reg export`，拒共享根键）；拒绝全盘扫描型"注册表清理器"。
