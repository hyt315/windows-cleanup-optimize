# 把 C 盘内容搬到 D 盘：官方方案优先（Drive Migration, Official-First）

<!-- skill-doctor: allow-block SEC002（示例路径多为占位与官方文档引用） -->

> **核心结论（Microsoft Learn）**：**微软从未官方支持"用 mklink/junction 搬 AppData"**；受支持的文件夹重定向列表亦**明确不含 `AppData\Local`**。大多数"搬不干净"源于跳过官方方案。

---

## 一、官方优先决策树

1. **有应用内"更改存储位置 / 环境变量 / CLI 配置"？** → 直接用官方方案（第三节，覆盖绝大多数场景）。
2. **是用户库文件夹（文档/下载/桌面…）或 OneDrive 已知文件夹？** → 用系统官方重定向或 KFM（第二节）。
3. **支持重装到 D 盘或官方便携版？** → 重装或改用便携版。
4. **均不支持且路径硬编码在 C 盘** → 先过红灯预检再考虑 `mklink /J` 兜底（见 `mklink-migration.md`）。

---

## 二、系统级（Windows 官方能力）

- **用户文件夹重定向 & 新内容保存位置**：文件资源管理器右键"文档/下载/桌面/图片/视频/音乐" → **属性 → 位置 → 移动**（系统自动维护注册表，**严禁手改 `User Shell Folders`**）；另在 设置 › 系统 › 存储 › 高级存储设置 › **新内容的保存位置** 改默认盘。
- **OneDrive 已知文件夹移动（KFM）**：OneDrive 设置 › 备份 › 管理备份（[官方文档](https://learn.microsoft.com/en-us/onedrive/redirect-known-folders)）。**本地移动与 KFM 二选一不叠加**，且**严禁对其目录用 junction**。
- **UWP / Store / Xbox 游戏移盘**：设置 › 应用 › 已安装的应用 → **移动**（传统 Win32 多置灰）。
- **页面文件（`pagefile.sys`）与休眠（`hiberfil.sys`）**：`pagefile.sys` 规则与完整转储大小唯一以 `system-cleanup.md` 为准（`sysdm.cpl` 高级→虚拟内存，C 盘保留较小系统管理页面文件，勿设 0）；休眠管理员执行 `powercfg /h off`（同时关快速启动）或 `/h /size 0` + `/h /type reduced`（省约 30% 保留快速启动）。
- **Windows Update / 组件清理**：用 `cleanmgr /sageset:1` + `/sagerun:1` 及 `DISM /Online /Cleanup-Image /StartComponentCleanup`，**禁将 `SoftwareDistribution` 整目录 mklink**。

---

## 三、软件级官方迁移能力

### 3.1 游戏与通讯
- **Steam / Epic / Xbox**：Steam 设置 › 下载 › 添加库文件夹并右键游戏移动安装文件夹；Epic 客户端库 `…` › 移动；Xbox 同系统应用移动。
- **微信 / QQ / 钉钉**：用应用内存储/文件位置设置（见 `chat-apps-migration.md`，**严禁 mklink**）。
- **Telegram / Discord**：Telegram 官方提供 **Windows 便携版**（数据随目录走）；Discord 重装选 D 盘，缓存无官方迁移项。

### 3.2 本地 AI 框架、包缓存与开发工具（含 Dev Drive）

| 工具 / 框架 | 官方环境变量 / 配置 | 迁移命令 / 操作 |
|---|---|---|
| **Ollama / HF / ModelScope / PyTorch** | `OLLAMA_MODELS` / `HF_HOME` / `MODELSCOPE_CACHE` / `TORCH_HOME` | 设对应用户环境变量指向 D 盘（如 `D:\OllamaModels`）并重启服务/终端 |
| **Python `uv` / `pip` / Android AVD** | `UV_CACHE_DIR` / `PIP_CACHE_DIR` / `ANDROID_AVD_HOME` | 设环境变量或 `uv cache prune`、`pip config set global.cache-dir "D:\pip-cache"`；AVD 镜像直接由 `ANDROID_AVD_HOME` 整迁 |
| **npm / pnpm / Gradle / Git** | `npm_config_cache` / `pnpm store-dir` / `GRADLE_USER_HOME` / `HOME` | `npm config set prefix`/`cache`、`pnpm config set store-dir "D:\pnpm-store"`、环境变量指向 D 盘 |
| **NuGet / Cargo / vcpkg / Maven** | `NUGET_PACKAGES` / `CARGO_HOME` / `VCPKG_DEFAULT_BINARY_CACHE` / `MAVEN_OPTS` | 管理员 `setx /M`（如 `-Dmaven.repo.local=D:\packages\maven` 须合并原 `MAVEN_OPTS`） |
| **JetBrains IDEs / LM Studio** | `idea.properties` / 应用设置 | 改 `idea.config.path` / `system` / `plugins` / `cache`；LM Studio 设置改 Models 路径 |
| **2025–2026 AI IDE/Agent**（Cursor/Windsurf/Claude/WorkBuddy/DoubaoWork 等） | `t17` 盘点 + `t05` 清旧安装包 | 无内置路径设置时先审视工作区缓存，仍需迁则按 `mklink-migration.md` 预检 |

> **Dev Drive（Win11 22621.2338+，D 盘 ≥50 GB 推荐）**：设置 › 系统 › 存储 › 高级存储设置 › 磁盘和卷 创建 ReFS Dev Drive（VHDX 灵活；独立分区性能佳；已有分区不可原地转换）。**Defender 性能模式须同时满足「受信任（VHD 移动/重挂载后用 `fsutil devdrv trust D:` 重信任）+ Defender 实时保护开启」**。VS/SDK 本体留 C 盘，需要 Linux 权限的 WSL 文件不放 ReFS。改动变量记变更账，回退 `setx /M <变量> ""`。

### 3.3 浏览器与虚拟化 / 容器
- **Chrome / Edge / Firefox**：Chrome 快捷方式加 `--user-data-dir="D:\ChromeData"` 或策略 `HKLM\SOFTWARE\Policies\{Google\Chrome,Microsoft\Edge}\UserDataDir`（`edge://policy` 核验）；Firefox 用 `about:profiles` 或策略 `ProfileDefaultLocation`（缓存只在应用内清，**禁 junction**）。
- **Docker Desktop**：Settings › Resources › Advanced › **Disk image location**（仅 Hyper-V 后端）；WSL2 后端走下述 WSL2 命令；CLI 清理 `docker system prune -a --volumes`。
- **WSL2（先压缩再按需搬盘）**：
  - **缩容**：WSL 内 `sudo fstrim -av` → `wsl --shutdown`；新版 WSL（稳定版 3.0.1+ / `wsl --version` 核实）直接 `wsl --manage <发行版> --compact`；旧版管理员 `diskpart`（`select vdisk file="<ext4.vhdx>"` → `attach vdisk readonly` → `compact vdisk` → `detach vdisk`）。**🔴 不推荐 `--set-sparse true`**（WSL 2.5.6+ 因数据损坏风险标记为 `--allow-unsafe`/实验功能）。（Docker `vhdx` 常在 `%LOCALAPPDATA%\Docker\wsl\`，导入版查注册表 `HKCU\...\Lxss\*\BasePath`。）
  - **搬盘**：`wsl --shutdown` → `wsl --export <发行版> D:\backup\my.tar` → 确认 tar 完整后 `wsl --unregister <发行版>` → `wsl --import <发行版> D:\wsl\<发行版> D:\backup\my.tar --version 2`。
- **VirtualBox / VMware**：全局设置 `Default Machine Folder` / 首选项工作区默认虚拟机位置改 D 盘。

---

## 四、mklink 兜底禁区 & 五步迁移后统一验证清单

- **绝对不用 mklink**：`SoftwareDistribution`、`WindowsApps`、`Windows\Installer`、`C:\Users`、pagefile/hiberfil、OneDrive、微信/QQ/钉钉、MSIX/UWP、Chrome 程序目录，以及向 SD/U 盘等可移动介质迁移。
- **任何迁移完成后必查 5 项（一周后再清 C 盘旧备份）**：① 设置界面/策略路径已指向 D 盘；② 重启后正常读写与保持登录；③ 一周后复测 C 盘原目录未回涨（回涨说明组件绕过重建，用 ProcMon 抓取）；④ D 盘体积与原目录吻合；⑤ 触发一次检查更新确认正常（`pitfalls.md` #64）。

相关：`mklink-migration.md` · `chat-apps-migration.md` · `migration-cases.md` · `pitfalls.md`
