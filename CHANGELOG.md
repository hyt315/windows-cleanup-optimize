# 更新日志

本项目的所有显著变更都会记录在此文件。

格式基于 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/)，
本项目遵循 [语义化版本](https://semver.org/lang/zh-CN/) 规范。

## [2.3.0] - 2026-12-08

AI 上下文 Token 效率重构版（质量与技术细节零损失）：围绕 Agent 实际运行时的“读取手册 + 扫描报告”上下文消耗重构文档密度并新增精简分诊摘要输出，实测全仓文档总 Token 净降 **60.0%**，单次全量扫描报告读取降 **~71%**，同时在 `selftest.py` 建立体积预算防反弹门禁。

### 关键优化（经 `tiktoken o200k_base` 实测）
- **14 份参考手册无损高密度重构（`101,204 → 38,538 tokens`，`-61.9%` / `122.5 KB`）**：
  - 删除无用 `## 目录` 导航块、`scan-scripts.md` 25 次重复提示套话、与 `data/bloatware-catalog.json` 重复的巨型静态表格，以及已在 `scripts/templates/` 与 `Wco.Common.psm1` 脚本化的冗长内联代码块；
  - 将 `startup-mechanisms.md` 三张重叠自启清单表合并为一表；在不丢弃任何安全红线、注册表路径、命令参数、Event ID、官方依据与连续 90 条避坑编号（`1..90`）的前提下将每篇重构为高信息密度表述；
  - 顺带清理 `startup-audit.md` 与 `migration-cases.md` 中的两处历史示例路径占位（`<用户名>` / `D:\AppData\...`）。
- **全量扫描双报告与分诊摘要优先读（`scripts/full_scan.ps1`、`SKILL.md`）**：
  - `full_scan.ps1` 在完整保留 `full_scan_<ts>.txt`（与 CI 兼容）的同时，顺手生成 `summary_<ts>.txt`（仅含 `[PRE]`/`[T0]`/`[T9]`/`[T11]`/`[T13]` Top 5/`[T14]`/`[T21]`/`[ENV]`/`[EXT]` 关注项/`[PERSONA]`/`[CHK]`/`[SUM]`，实测 `7,740 → ~2,240 tokens`）；
  - `SKILL.md` 阶段 1 指导 AI **先读 `summary_*.txt`** 出体检卡与分档方案，仅需核查具体路径/明细时按段读 `full_scan_*.txt`；路由表补充 `pitfalls.md` 7 大主题编号范围以便切片按需读取。
- **防反弹预算门禁与回归测试（`scripts/selftest.py`、`tests/Wco.Residual.Tests.ps1`）**：
  - `selftest.py` 新增只依赖标准库的 UTF-8 字节预算校验（`MAX_SKILL_BYTES = 11,000`、`MAX_REF_FILE_BYTES = 26,000`、`MAX_TOTAL_REFS_BYTES = 145,000`）与 `doc-budget` 负向夹具；
  - `tests/Wco.Residual.Tests.ps1` 新增 2 项回归测试覆盖 `summary_$ts.txt` 输出结构与 `SKILL.md` 路由全覆盖。
- **元信息同步**：升级 `manifest.json`（`2.3.0`）、`README.md` / `README.en.md` 版本徽章及 `assets/banner.svg`（`v2.3`）。

## [2.2.3] - 2026-12-08

架构收敛、去重修复与验证提速版（不新增破坏性变更，保持六阶段流程、公共模块与 25 个模板骨架不变）：消除全量扫描跨段体积双计、AI 清单漂移与 Shell 扩展旧误报名单，保留同进程内模块热缓存，统一 `t01`/`t02`/`t06` 直接执行契约，并并行化负对照与自测脚本以大幅压缩 CI 与本地验证耗时。

### 修复与收敛
- **单一事实源与去重（`Wco.Common.psm1`、`full_scan.ps1`、`t16`、`t17`、`t23`）**：
  - `Wco.Common.psm1` 新增并导出 `Get-WcoAiDevTarget`（统一去重的本地 AI 模型与开发框架目录清单，`[T5E]`/`[T17]` 与 `t17` 共用且互不重合）与 `Get-WcoShellBloatPattern`（基于 `data/bloatware-catalog.json` 提取高置信 Shell 扩展审计关键词，自动剔除日常工具与宽泛通用词，消除 `BaiduNetdisk`/`Meitu` 等旧硬编码误报）；
  - `full_scan.ps1` `Add-Finding` 按规范化路径去重（避免跨段重复统计导致 `[SUM]` 虚高）；`[T2]` 改为枚举全部非 `C:` 本地固定磁盘（不再硬编码 `D/E/F`，避免漏扫 `G:` 及以上或 Dev Drive）；`full_scan [T19]` 与 `t23` 第 4 节统一改调 `Get-WcoShortcutArgument`；顺手修复 `Get-WcoShortcutArgument` 在 Windows PowerShell 5.1 下 `-LiteralPath` + `-Recurse -Include` 忽略筛选导致非 `.lnk`/`.url` 文件触发大量 COM 异常的问题，以及 `t25` `-OutFile` 路径规范化的多参数 `TrimEnd` 兼容性问题。
- **模板执行契约统一（`t01`、`t02`、`t06`）**：为仅定义函数的 `t01`/`t02`/`t06` 补充脚本级参数与 `$MyInvocation.InvocationName -ne '.'` 直接运行入口，兼顾直接 `-File` 运行与点源（dot-source）复用。

### 性能优化
- **保留同进程模块热缓存（`scripts/templates/t*.ps1`、`t24`）**：各模板由无条件 `Import-Module -Force` 改为 `if (-not (Get-Module -Name 'Wco.Common'))` 按需导入，使 `full_scan.ps1` 调用 `[EXT]` 扩展模板时延续 `$script:WcoSignerCache` 验签缓存；`t24` 新增 `-SkipWmi`（供主扫描跳过已在 `[T19]` 查过的 WMI 段）并将第 16/17 节 `AppxManifest.xml` 读盘合并为单次遍历。
- **验证基础设施提速（`scripts/selftest.py`、`tests/negative_controls.py`）**：`selftest.py` 改为单进程批量解析全部 `.ps1`/`.psm1` AST，并修复复合动词（`ConvertTo-Wco*`/`ConvertFrom-Wco*`）引用校验正则；`negative_controls.py` 改为 `ThreadPoolExecutor` 并发运行且仅复制运行时必需目录。

### 文档清理与测试
- 清理 `references/scan-scripts.md` 过时示例与 T16 误报描述，并在第九节补充新导出函数；`references/bloatware-catalog.md` 补充 JSON 全量目录分工说明；
- `tests/Wco.Residual.Tests.ps1` 新增 5 项回归测试覆盖单源 AI 清单去重、Shell 扩展误报过滤、`full_scan` 路径去重、`t24 -SkipWmi` 及 `t01`/`t02`/`t06` 直接执行。

## [2.2.2] - 2026-12-08

小版本架构微调与实战排障经验沉淀：补齐隐藏 MSIX 后台唤醒组件审计、内存压缩/SysMain 停摆诊断、`ReparsePoint` 精细分类及全量扫描系统环境自检（核心 PnP 设备、`PATH` 健康度、断裂联接点），并将多点采样验证、第三方“软件搬家/优化脚本”暗伤排查与 Electron 缓存边界等通用经验系统写入参考手册与避坑库（90 条）。

### 新增与增强
- **隐藏 MSIX/商店唤醒组件审计（`Wco.Common.psm1`、`t24-audit-autostart-extended.ps1` 第 17 节）**：
  - 公共模块新增并导出只读 XML 解析函数 `Get-WcoHiddenMsixWakeup`，识别声明 `AppListEntry="none"`（开始菜单隐藏）且携带 `windows.backgroundTasks`（`systemEvent`/`timer`）与 `runFullTrust`/`FullTrustProcess` 的第三方商店配套包（可绕过软件内自启开关及已禁用的 Win32 服务定时拉起后台进程）；
  - `t24` 第 17 节自动枚举非微软/非框架包并结合 `HKCU\...\BackgroundAccessApplications\<PackageFamilyName>` 报告后台权限状态（未锁为从不时标「关注」）。
- **内存压缩与内核换页配置检查（`t13-baseline-memory.ps1`、`full_scan.ps1` `[T13]`）**：
  - 只读读取 `SysMain` 服务状态、`Memory Compression` 进程 / `Get-MMAgent` 及 `DisablePagingExecutive`，主动标出被第三方优化脚本误关内存压缩的配置异常，并提示重启初始化 7023 边界。
- **全量扫描 `[ENV]` 系统环境健康自检（`full_scan.ps1`）**：
  - 新增只读 `[ENV]` 分段，快速检查被误禁的核心 PnP 系统设备（`ACPI\PNP0100*`、`ROOT\COMPOSITEBUS\*`、`ROOT\UMBUS\*`）、`Machine`/`User` `PATH` 失效路径与跨作用域重复项，以及常见程序与用户目录下的断裂 `Junction`/`Symlink`（自动忽略空 `LinkType` 云占位目录）。

### 修复
- **`t06-test-reparsepoint.ps1` 分类与注释修正**：使用 `-LiteralPath` 并基于 `LinkType` 与 `Target` 区分 `[JUNCTION]`/`[SYMBOLICLINK]`、`[BROKEN-LINK]` 与 `[REPARSE/CLOUD-PLACEHOLDER]`（OneDrive/iCloud 云占位目录 `LinkType` 与 `Target` 均为空，防止误判为死链），修正旧版误称 PS 5.1 取不到 `.Target` 的过时注释，并提醒 PS 5.1 下清理死链壳严禁 `Remove-Item -Recurse`。

### 文档与经验沉淀
- `references/pitfalls.md` 连续增补第 **85–90** 条（共 90 条）：隐藏 MSIX 唤醒包与 `BackgroundAccessApplications` 锁定、`SysMain`+`DisablePagingExecutive=1` 导致内存压缩停摆及热启 7023 现象、核心 PnP 设备误禁与 OEM 出厂驱动边界、云占位符与搬家死链/服务版本路径错配、Electron 孤儿更新包与纯缓存边界（含乱码父目录下现役数据防误删）、GPU/Event 37/`TdrDelay` 连续采样与时间轴防误诊原则；
- `references/startup-mechanisms.md`、`startup-audit.md`、`memory-optimization.md`、`services-optimization.md`、`performance-tuning.md`、`mklink-migration.md`、`chat-apps-migration.md`、`scan-scripts.md` 同步融入上述通用方法；
- `README.md`、`README.en.md`、`manifest.json` 同步升级至 `v2.2.2`，修正 Release 徽章目标链接指向 GitHub Releases 页。

### 测试与验证
- `tests/Wco.Residual.Tests.ps1` 新增 4 项跨平台单元测试，覆盖 `Get-WcoHiddenMsixWakeup`（隐藏唤醒清单识别 vs 普通可见/纯推送包过滤）、`t06` 空 `LinkType` 云占位符分类及 `t24` 第 17 节静态回归；
- 本机验证完成：`python scripts/selftest.py`、`Invoke-Pester ./tests`、`python tests/negative_controls.py`、`PSScriptAnalyzer` 静态检查、Windows PowerShell 5.1 / PowerShell 7 语法解析及 `full_scan.ps1 -Quick` 只读扫描证明。

### 已决与边界
- **维持整体六阶段 + 公共模块 + 25 模板架构不变**：核心骨架边界清晰，仅在 `t24` 增补第 17 节并在 `full_scan.ps1` 新增轻量 `[ENV]` 段，不打破已有接口与向后兼容；
- **只读扫描绝不自动修复系统设备/PATH/MSIX 包**：所有修复继续交由用户确认并遵循最小干预原则。

## [2.2.1] - 2026-11-23

这一版重点把「不误删、不误判、改错了能撤回」从文档承诺变成有测试证明的行为，并补强网络代理二进制状态、多网卡假网关与启动报错排查能力。依据：对 v2.2.0 做负对照（逐条关掉安全检查，看测试能不能抓住），31 处检查里 18 处关掉后测试照样全绿；读代码发现的误判与重复实现；Windows（PowerShell 5.1 + 7）测试运行反馈与通用疑难场景；联网核实的时效事实（访问于 2026-11-23）。

### 判断与优先级
- **重设计**：①特征库比对收拢到公共模块 `Get-WcoCatalogHit`（T11 与 full_scan 原来各写一套，full_scan 那套丢了置信度）；②命令行解析、通配比对、签名缓存收拢到公共模块（T18、T24、T25 各有一份近似实现）；③`undo.ps1` 改为逐步执行、逐步检查。
- **小修与增强**：名称规范化的中英混排边界、回收站对「途经 junction」的路径、服务名带空格时的 undo 命令、`t23` 单连接二进制代理标志/多默认网关抢占/TCP 排除端口只读审计、`t24` 重复自启通道与 SCM 启动失败事件关联、时效事实更正、计数与引用的自动校验。
- **维持现状**：安全底线与分档规则（第二节决定）；`pitfalls.md` 与 SKILL 安全底线的部分重复（SKILL 给结论，pitfalls 给原因和细节，读者不同，合并后任一方都会变得不完整）；selftest 里锁关键词的内容断言（守的是关键安全知识不被误删，放宽属于降标准）；Uninstall、Appx 不可自动回退（设计如此，undo 写明重装方式）。

### 新增与增强
- **网络、单连接代理与启动故障排查深化**（`t23-audit-browser-hijack.ps1`、`t24-audit-autostart-extended.ps1`、`references/performance-tuning.md`、`references/pitfalls.md`）：
  - `t23` 第 5 节新增 `Internet Settings\Connections` 二进制单连接标志（`byte[8]`）与异常编码连接项只读审计，捕捉 `ProxyEnable=0` 但 `DefaultConnectionSettings`/`SavedLegacySettings`/PPPoE 拨号项仍残留 `0x02`/`0x04`/`0x08` 代理标志导致的次日/切直连断网根因；
  - `t23` 第 9 节新增多物理网卡竞争默认网关（如主走无线、有线接入桥接光猫误领不可路由 DHCP 网关导致设置主页/网络请求超时转圈）与管理员静态 TCP 排除端口段（`netsh int ipv4 show excludedportrange` 带 `*` 标记）只读审计；
  - `t24` 第 11 节新增已启用 `Run` 键与 `Logon` 计划任务指向同一可执行文件的重复自启通道提醒；第 13 节关联近 7 天 `System` 日志中 SCM 事件 `7000`/`7023`/`7026`，定位开机慢或残留驱动/服务加载失败；
  - `references/pitfalls.md` 扩充至 84 条（新增第 83–84 条），`references/performance-tuning.md` §4.4 与 `references/scan-scripts.md` 同步补全原理与处置说明。

### 修复
- **残留与程序比对的中英混排边界**：`Get-WcoNameKey` 用 `\b` 剥版本号和位数，但 .NET 把汉字算作单词字符，`微信4.1.0.34` 只剥成 `微信4`、`微信64位` 原样保留、`QQ9.9.15` 变成 `qq9`。结果是已安装的微信、钉钉、带版本号的中文软件对应的目录被判成「疑似残留」。改为只按 ASCII 字母数字判断边界。改前 `微信4.1.0.34 → 微信4`，改后 `→ 微信`；`x264vfw`、`WPS Office 2024` 等名字里本来的数字不受影响（有测试）。
- **全量扫描的流氓软件段（[T11]）**：旧版把 64 个家族的进程名压成一张表、用 `-contains` 精确比对，丢了置信度——低置信度家族（搜狗输入法、各类壁纸等）和内置后备名单里的百度网盘、美图都显示 ⚠️。现在与 T11 共用 `Get-WcoCatalogHit`：只有 high 置信度标 ⚠️，其余标 🟡 并写明「疑似，需实机确认」；内置名单只在特征库读不到时使用；特征库读取失败时明确报「本段未检查」，不再显示成干净。
- **回收站**：路径的上级目录是 junction/符号链接时拒绝（`Get-WcoReparseAncestor`）。旧版只检查路径本身，`C:\…\AppData\X\cache` 而 `X` 是指向 D 盘的 junction 时，会按 C 盘的回收站策略放行，实际删的是 D 盘上的文件。
- **undo.ps1**：旧版在 `$ErrorActionPreference = 'Continue'` 下把各条命令依次排开，`reg import` 失败、`sc.exe` 返回非零都不会被发现，脚本「跑完了」但没还原。现在每步包在 `Invoke-WcoUndoStep` 里，cmdlet 异常和外部命令退出码都算失败，一步失败不影响其余步骤，结尾列出失败项并以退出码 1 结束；开头提示非管理员窗口。脚本可重复运行。
- `Set-WcoServiceStartType` 生成的 undo 命令给服务名加引号（含空格的服务名旧版会被拆成两个参数）。
- **测试在 Windows PowerShell 5.1 与实机环境下的兼容修复**：
  - `tests/Wco.Common.V21.Tests.ps1` 的 `Remove-WcoRegistryKey` 保护键测试补充 Mock，避免 Windows 非管理员环境下 `reg-protected` 负对照被权限检查掩盖导致存活，同时防止管理员跑变异测试时误触真实 `HKLM\SOFTWARE\Microsoft`；
  - `tests/Wco.Guards.Tests.ps1` 与 `tests/Wco.Common.Tests.ps1` 修复 `-Skip` 依赖 `$IsWindows`（PowerShell 5.1 中为 `$null`）导致 2 条 junction 测试被意外跳过的问题，改为同时判断 `$env:OS -eq 'Windows_NT'`。
- **时效更正**（来源与日期见各手册）：Recall 快照库在 `%LOCALAPPDATA%\CoreAIPlatform.00\UKP\{GUID}`（`ukg.db` 是其中的文件；路径来自社区取证资料，微软未公开），旧版写成 `…\UKG`，full_scan 扫的是不存在的目录；full_scan 对 WSL 虚拟磁盘的建议从「`--set-sparse true`」改为 `--compact` / `compact vdisk`（与手册里稀疏 VHD 不默认推荐的结论一致）；`performance-tuning.md` 的 NTFS 访问时间改为「1803 起默认系统管理」并修正「启用」误写；WSL `--compact` 自稳定版 3.0.1 起可用、`--set-sparse` 3.0.2 起不再要求 `--allow-unsafe`（仍不默认推荐）；Win11 版本建议改为「仍在服务期的版本（2026-11 为 25H2、26H2）」；Ollama FAQ 链接换为 docs.ollama.com/faq（旧链接 404）。
- **去掉已有官方出处的「存疑」**：微信 4.x 进程名 `Weixin.exe`（华为官方支持页）、企业微信存储位置与清理入口（企业微信官方帮助）、WPBT（微软 WPBT 规范）、商店应用 `uap5:StartupTask` 机制（微软清单文档）。QQ NT 与钉钉菜单路径、IFEO 是否展开 `%SystemRoot%`、Chrome `--install-dir` 仍找不到官方出处，保留「存疑」。

### 重构（行为不变或更严格）
- 公共模块新增并导出 `Resolve-WcoExecutablePath`（合并 T24 的较完整实现：`\??\`、`\SystemRoot\`、脚本类扩展名、System32 补全）、`Get-WcoListProp`、`Test-WcoIdMatch`、`Get-WcoCatalogHit`、`Get-WcoReparseAncestor`；`Get-WcoFileSigner` 按「路径 + 修改时间」缓存。删除 T18 的 `Resolve-ServiceExePath`、T24 的 `Resolve-TargetPath` / `Get-SignerCached`、T25 的 `Get-ListProp` / `Test-IdMatch` / `Get-ExeFromCommandLine` / `Test-UnderPath`、T11 的 `Get-ListProp` / `Test-IdMatch`。T25 的路径包含判断因此用上了公共模块的根目录与 UNC 根保护。

### 测试与 CI
- 新增 `tests/Wco.Guards.Tests.ps1`（44 个用例）：每条拒绝条件一个「只让这一项不满足」的用例，加一个「全部安全时通过」的对照用例；旧用例里「无回收站」的 Mock 同时把 Known 设成了 false，即使去掉无回收站检查也会被下一道检查拦住，测不到它。
- 新增负对照 `tests/negative_controls.py` + `negative_controls.json`（39 处检查）。v2.2.0 基线：31 处里 13 处被抓住、18 处存活；本版 39 处全部被抓住。清单里的 `find` 文本必须恰好出现一次，否则报「清单过期」，防止变异悄悄失效。
- 新增 `tests/Wco.Reversibility.Windows.Tests.ps1`：注册表值（含新建多级子键）、IFEO（HKLM）、注册表整键删除、服务启动类型（手动、延迟启动）、服务删除、计划任务停用与删除、启动项开关，逐一「演练不改动 → 执行 → 用 Windows PowerShell 5.1 运行 undo → 与原状逐字对比」，另测 undo 重复运行、备份文件丢失时的部分还原、回收站策略不确定时拒绝。只在 `WCO_CI_APPLY=1` 且为管理员的 Windows 上运行，开发者本机跑 Pester 会自动跳过；CI 作业若发现这些用例被跳过则判失败。放在只读证明步骤之后。
- CI Windows 作业新增 Windows PowerShell 5.1 下的 Pester。
- selftest：模板数、手册数、避坑条数、特征库家族数从文件本身数出，README（中英）、SKILL、scan-scripts 里写的数字必须一致（取消旧版对模板数「±1 都算对」的容差）；SKILL、手册、README、脚本里出现的 `Verb-Wco*` 函数必须在模块里定义（脚本调用的还须已导出），T 编号与模板文件名必须存在；README 徽章、full_scan 头注释与 manifest 版本一致，CHANGELOG 有对应条目；模板编号连续。每项都有负向夹具。
- 编辑过的 `.ps1/.psm1` 保持 CRLF + UTF-8 BOM（与 `.gitattributes` 一致）。

### 已决
- **undo 失败以退出码 1 结束，而不是遇错即停**：还原阶段每一步彼此独立，停在第一处会让后面本可还原的改动也留着；放弃了「出错立即停」的简单做法。
- **回收站对途经 junction 的路径直接拒绝，而不是解析真实卷再判断**：Windows PowerShell 5.1 没有现成的链接解析 API，自己解析 junction 链容易出错；拒绝后用户可以对链接目标的真实路径操作，代价只是多一步。
- **full_scan 的 [T11] 只看进程，服务和任务留给 T11/T24**：全量扫描要快；服务和任务的比对已在 T11 和 T24 里做，重复枚举不增加信息。
- **Windows 闭环测试用环境变量门控，而不是 Pester 标签**：标签需要调用方记得排除，环境变量默认就是「不执行」，误在用户机器上运行的风险更低。
- **不把卸载、Appx 移除纳入闭环**：两者按设计不可自动回退（undo 只写重装方式）；在 runner 上卸载真实软件也无法稳定复现。迁移和 mklink 没有写操作函数（只有 T06 只读预检），无可闭环对象。

### 未验证 / 没做完
- **HKLM / 服务 / 计划任务管理员闭环用例（`WCO_CI_APPLY=1`）由 Windows CI runner 执行**：Windows PowerShell 5.1 与 PowerShell 7 下的 `selftest`、`PSScriptAnalyzer`、Pester 全套单元测试、39/39 负对照、`full_scan.ps1 -Quick`、改动模板（`t11`/`t18`/`t23`/`t24`/`t25`）及 HKCU 闭环已验证通过；涉及修改服务、计划任务与 HKLM IFEO 的管理员级闭环用例留在一次性 CI runner 中执行。
- **没有做多用户画像的场景对照**：尚需在不同用户画像（重度游戏/企业域环境等）环境下进一步对比旧版与新版全量扫描输出。
- QQ NT、钉钉菜单路径，IFEO 是否展开 `%SystemRoot%`，Chrome `--install-dir`，哪些应用使用 StartupTask，仍无官方出处。

## [2.2.0] - 2026-11-20

实机优化深度融合版：补齐代理/VPN 退出断网、虚拟网卡路由抢占、浏览器休眠阈值与无线电池节能诊断，新增 `StartupApproved` 幽灵与孤儿任务/服务/驱动检出，扩充 2025–2026 AI IDE/Agent 与 Win11 24H2 Recall 覆盖，并用 Win32 原生枚举大幅加速目录测量与全量扫描。

### 新增
- **Win32 原生高速目录测量**（`scripts/lib/Wco.Common.psm1`）：Windows 上 `Measure-WcoDirectory` 新增 `Initialize-WcoNativeDirSizer`（C# P/Invoke `FindFirstFileExW` + `\\?\` 超长路径支持），自动跳过 `ReparsePoint`、`Offline` 与 OneDrive 云占位符（`RecallOnDataAccess`），记录 `>260` 字符超长路径数并自底向上回填 `-Cache`；非 Windows 环境自动回退纯 PowerShell 栈遍历以兼容 Linux CI。
- **网络与代理健康诊断**（`t23-audit-browser-hijack.ps1`）：
  - 检测 Edge / Chrome `SleepingTabsTimeout` 策略，若低于 300 秒（如被设为 15 秒导致点击卡顿）主动标出关注；
  - 检测 `WinINet ProxyEnable=1` 指向的本机端口（如 `127.0.0.1:<端口>`）是否仍有进程监听，捕捉 VPN/代理异常退出导致的“死代理断网”；
  - 新增第 9 节：审计虚拟网卡（`VMware`/`VirtualBox`/`TAP`/`QMTAP`/`Wintun`/`Sangfor`）错误默认网关与低 `InterfaceMetric` 抢占、未连接的闲置 `TAP-Windows`/`QMTAP` 设备，以及笔记本电池（DC）模式下无线网卡节能模式索引（≥2 时提示优化）。
- **孤儿自启、孤儿服务/驱动与 `StartupApproved` 幽灵检出**：
  - `Wco.Common.psm1` 新增并导出 `Get-WcoStartupApprovedGhost`，`t10`、`t24`、`full_scan.ps1` 同步报告 `Run` 键或启动文件夹文件已删但开关记录仍在的幽灵条目；
  - `t24-audit-autostart-extended.ps1` 第 11 节检查非微软计划任务的目标程序 / `-File` 脚本文件是否仍在磁盘上；第 13 节检查已停用但本地可执行文件/驱动文件已不存在的孤儿服务与驱动。
- **2025–2026 AI 工具链、Win11 24H2 Recall 与独立残留家族**：
  - `t17-detect-ai-model-caches.ps1`、`full_scan.ps1`、`data/volatile-paths.json` 与 `references/drive-migration-official.md` 扩充覆盖 Cursor、Windsurf、Antigravity、Claude Code、Codex CLI、OpenCode、WorkBuddy（`.workbuddy`/`.workbuddy-ai`）、CatPaw（`.meituan-catpaw`）、DoubaoWork、CodeArts、DeepSeek Harness（`.dsh`）、MiniMax、LM Studio 等；`[T5C]` 新增 Win11 24H2 Recall 快照目录（`%LOCALAPPDATA%\CoreAIPlatform.00\UKG`）扫描；
  - `data/bloatware-catalog.json` 增补至 64 个家族（新增抖音安全组件 `bytedance-edr-agent`、WeGame 残留 `wegame-leftover`、GameGuard `inca-gameguard`）；
  - `references/pitfalls.md` 扩充至 82 条，`references/system-cleanup.md` 增补开发包管理器官方 CLI 清理矩阵，`references/performance-tuning.md` 与 `startup-audit.md` 同步补充网络/节能与 `wscript.exe //B` 零黑框计划任务方案。

### 修复与性能
- **`full_scan.ps1` 与公共模块修复与提速**：
  - `[T16]` 改用公共模块 `Get-WcoShellExtension`，修复直接查 `HKLM:\Software\Classes\{GUID}` 漏掉 `\CLSID\` 导致解析全为 `?` 的问题；
  - `[T11]` 改为动态读取 `Get-WcoBloatwareCatalog`（保留内置回退名单）；
  - `[T10]` 在调用 `Get-ScheduledTaskInfo` 前先排除 `\Microsoft\*` 内置任务，避免数百次无效 RPC 耗时；
  - `[EXT]` 通过 `6>&1` 捕获 `t23`/`t24`/`t25` 的 `Write-Host` 摘要与关注项并写入报告文件，同时为全量扫描里的 `t25` 传入 `-NoSignature` 提速；
  - `Wco.Common.psm1` 补齐导出 `Get-WcoProp`（修复 `t24` 第 11 节在 Windows 上报错未检查），并为 `Get-WcoNameKey` 增加缓存、`Get-WcoNameMatch` 增加长度差 `≤1` 短路以大幅提速 `t25` 程序盘点。
- **`selftest.py` 与 Pester 测试增强**：新增 README 本地链接零死链校验、`pitfalls.md` `1..N` 连续编号校验，并在 `tests/Wco.Residual.Tests.ps1` 增加 `Get-WcoStartupApprovedGhost` 与 v2.2 特征库单元测试；`tests/Wco.Common.Tests.ps1` 在 Windows 上改用无需管理员权限的 Junction 夹具测试重解析点拒绝逻辑。

## [2.1.2] - 2026-11-12

小版本：修残留判定、体积统计和扫描报告里四处与安全底线不符的地方。不新增模板，不改写操作。

### 修复
- **残留不再划进第一档**：full_scan 的 T3（Roaming）和 T4（安装目录）旧版用双向子串匹配判定残留，却标 🟢 第一档，与「疑似残留先呈报、不批量处理」冲突；`Go` 会因 `Google Chrome` 被算成在用，`QQ` 会因 `QQMusic` 被算成在用。现在 T3、T4 模板和 full_scan 共用公共模块的 `Get-WcoInstalledIndex` + `Get-WcoResidualStatus`：先看已安装程序的安装目录和运行中进程，再按规范化名称比对，≤4 个字符的名称只认完全相等；对不上的一律标 🟡「疑似残留」，需人工核对或卸载后用 `Find-WcoLeftover` 打分。
- **体积统计不再钻进 junction**：t01、t02、t03、t05、t17 仍用 `Get-ChildItem -Recurse` 统计体积，Windows PowerShell 5.1 会顺着 junction 走进去，迁到 D 盘的数据被重复算进 C 盘。统一改用 `Measure-WcoDirectory`。
- **`Test-WcoPathUnder` 加根目录保护**：父路径是盘符根（`C:\`、`C:`）或网络共享根时返回 false。此前某个程序的 `InstallLocation` 写成 `C:\`，`Find-WcoLeftover` 就会把任意服务、目录都当成「位于其安装目录下」。该函数现已导出。
- **失败的段不再显示成「未检测到」**：full_scan 全局 `SilentlyContinue` 会吞掉出错的段。现在每段记录新增错误数和耗时，报告新增 `[CHK] 分段执行情况`：无权限、路径不存在只计数；其他异常标 ⚠️「结果可能不全」并给出首条错误。
- `full_scan.ps1` 头注释版本号从 v2.0.1 改为与 manifest 一致。

### 测试与 CI
- 新增 `tests/Wco.Residual.Tests.ps1`：路径包含与根目录保护、残留判定（短名、安装目录、运行中进程、名称规范化、名称比对从不给 🟢）、模板不再用 `-Recurse` 统计体积、full_scan 每段都登记状态。
- Windows CI 的报告标记检查补上 `[EXT]` 和 `[CHK]`。

## [2.1.1] - 2026-11-11

小版本：只修文档与注释里和 v2.1.0 改动对不上的地方，脚本行为不变。

### 修复
- `full_scan.ps1` 头注释仍引用旧编号「踩坑 64」，`pitfalls.md` 重排后应为第 22 条。
- `CONTRIBUTING.md` 仍要求把新踩坑写在「深水区」一节之前，但该节在 v2.1.0 已取消；改为放进对应主题章节并保持编号连续。
- `CONTRIBUTING.md` 与 PR 模板仍按旧做法登记新软件（ProcessName/AppData/InstallPath）；改为以 `data/bloatware-catalog.json` 为准，要求填置信度和来源。

### CI
- 只读检查失败时打印具体变化项（如哪个服务的启动类型变了），便于区分脚本问题和 Runner 自身变动（已随 v2.1.0 标签提交上线，此处补记）。

## [2.1.0] - 2026-11-11

这一版补齐「流氓软件识别、真正卸干净、自启动不漏项」三块，并按微软官方页面（访问于 2026-11-11）修正一批事实错误。无法找到官方依据的内容不改，只标「存疑」。

### 新增
- **流氓软件特征库** `data/bloatware-catalog.json`（schema 1，61 个家族）：按发布者、签名、进程、服务、计划任务、驱动、商店应用、目录线索匹配；每个家族标风险类型、置信度和来源。缺少可核对来源的标 `low`，命中只算「疑似，需实机确认」。不收录 Windows 组件、WebView2 和运行库；OEM 工具默认保留。
- **T23 浏览器劫持审计**（只读）：浏览器策略（主页、启动页、搜索、强制安装扩展）、Firefox 策略、Native Messaging、快捷方式参数、WinINet / WinHTTP 代理与 PAC、hosts、DNS、近 180 天新增的根证书（只提示人工确认，不下结论）。
- **T24 扩展自启动审计**（只读）：对照 Autoruns 类别补齐 RunOnceEx、策略 Run、Winlogon Shell/Userinit、IFEO Debugger 与 SilentProcessExit、AppInit_DLLs、文件关联劫持、Active Setup、BootExecute、LSA 包、打印监视器、Winsock、隐藏计划任务、WMI 订阅、非微软驱动、Win11「重启后恢复应用」、Edge 启动加速、商店应用 StartupTask。
- **T25 程序盘点**（只读）：已装程序与商店应用对照特征库，按「签名/发布者 → 进程/服务/任务 → 仅名称」分高、中、低三档给证据和下一步命令；≤4 个字符的名称不做模糊匹配。
- **公共模块新增写操作**（默认只演练，`-Apply` 才执行，全部留痕并写入 `undo.ps1`）：`Set-WcoStartupApproved`、`Disable-WcoScheduledTask`、`Remove-WcoScheduledTask`（先导出 XML）、`Remove-WcoService`（先导出注册表）、`Remove-WcoRegistryKey`（先 `reg export`，拒绝系统键和多产品共用的厂商根键）、`Invoke-WcoUninstall`（厂商卸载程序 / `msiexec /x`，只报告「已启动卸载程序」，之后复扫）、`Remove-WcoAppxPackage`（拒绝框架包和必需组件）、`Find-WcoLeftover`（参照 BCU 思路的残留打分，只有 Good 及以上才建议勾选）。另有只读的 `Get-WcoInstalledProgram`、`Get-WcoStartupItem`、`Get-WcoShellExtension`、`Get-WcoWmiSubscription`、`Get-WcoFileSigner` 等。
- 新增 Pester 测试 `tests/Wco.Common.V21.Tests.ps1`（StartupApproved 编码、注册表保护清单、短名匹配、商店应用保护、特征库读取）。

### 修复
- **StartupApproved 启用/禁用字节写反**：首字节 02/06 为启用，03/07 为禁用。T10 和 full_scan 现在显示每项的启用状态，已在任务管理器里禁用的不再算作活跃自启。
- `Get-ScheduledTask -Path` 改为 `-TaskPath`；「最近运行」按 LastRunTime 倒序；`autorunsc` 用 `-v` 而非 `-vt`。
- WMI 查询失败时报告「查询失败（需管理员）」，不再显示为干净；T19 现在查齐四类 WMI 对象。
- T04、T18、T19、T20 定义了函数却从不调用，现在会真正运行。
- T11 改为读特征库，同时匹配进程、服务和计划任务，并输出证据。
- T14 运行即切换电源计划并加 Defender 排除 → 改为纯只读，只打印可选命令，推荐「平衡」。
- T15 内存泄漏判断恒为真 → 改为与上一次基线逐进程对比。
- T16 壳扩展扫描查错注册表位置 → 改为查 `Classes\CLSID\{guid}\InprocServer32`（HKCU 与 HKLM 两个视图），按微软签名区分。
- T21、T22 的写操作只在 `-Enable/-Disable/-Cleanup` 加 `-Apply` 且为管理员时执行；不提供 `/ResetBase`。
- full_scan：目录测量不再跟随 junction（PS 5.1 下会重复计算），含 `[ ]` 的路径改用 `-LiteralPath`，AppData 只遍历一次；控制台编码在结束时恢复；新增 `[EXT]` 段调用 T23–T25。
- 回收站预检：读不到回收站策略时一律拒绝；超长路径报告为 `LongPath`，不再误报为 `Locked`。
- 台账只有一条记录时也写成数组。

### 文档（事实修正，依据见各手册内的链接）
- 传递优化：`Delete-DeliveryOptimizationCache -Force`（不是 `Clear-…`）；策略是「Modify Cache Drive」/`DOModifyCacheDrive`（不存在 `DoCachePath`）。
- 服务名：`diagnosticshub.standardcollector.service`、DPS 与 diagsvc 分开、CertPropSvc 为证书传播；AppXSvc、WpnService 不再推荐禁用；「永不禁用」清单去掉进程名和已停用的服务。
- `DisableWindowsSpotlightFeatures` 只对企业版/教育版生效；`powercfg /h /type reduced` 约小 30%（不是 50%）。
- robocopy 默认保留稀疏文件，`/XJ` 与稀疏无关；Defender 排除支持文件夹通配符。
- WSL：`--set-sparse` 已被放到 `--allow-unsafe` 之后，改用 `wsl --manage <发行版> --compact` 或 diskpart `compact vdisk`。
- 微信 4.x 迁移会用硬链接导入旧记录，删除旧 `WeChat Files` 实际释放的空间少于显示；删掉与官方迁移矛盾的「mklink 搬微信」做法。
- 时效更新：Win10 消费者 ESU 至 2027-10-12；Win11 24H2 家庭版/专业版 2026-10-13 结束服务；KB5089573 后存储页只在打开「临时文件」时弹 UAC；8.63 GB 问题已由 KB5044384 缓解；存储感知默认关闭。
- 页面文件统一推荐「系统管理」，删除「1–1.5 倍内存」旧经验；无来源的说法标「存疑」。
- IFEO Debugger 弹窗静音会被 Defender 识别为 `Behavior:Win32/ifeoDebugger.DB`，文档已加警告。
- `pitfalls.md` 按主题重排为 76 条，并清理相关手册中的旧编号引用。
- `chat-apps-migration.md` 中未加保护的 `rd /s /q` 已移除。

### 测试与 CI
- selftest：模板数改为 25；新增特征库结构检查；踩坑条目改为按编号统计；去掉锁死旧措辞的断言（`Clear-DeliveryOptimizationCache`、`set-sparse`、「86.」）。
- 删除 `tests/test_skill.py`（与 selftest 重复）。
- CI：`actions/checkout`、`actions/setup-python` 固定到提交 SHA；Pester 固定 5.9.1（原写法会装到 Pester 6）；PSScriptAnalyzer 固定 1.25.0。

### 未验证 / 存疑
- 新模板与改动的模板只在 Linux 上做过语法、静态检查和冒烟运行，Windows 实机行为以 CI 的 Windows 作业为准。
- 微信 / QQ / 钉钉 / 企业微信的部分路径、`Weixin.exe` 进程名、剪映与 Adobe 菜单路径、页面文件 1024 MB 下限等仍标「存疑」。

## [2.0.1] - 2026-11-08

小版本：不加新功能，只修细节、理顺体验。

### 修复
- **报告里的提示被截断**：`full_scan.ps1` 有两句提示用了中文弯引号（“”）。PowerShell 把弯引号当成字符串结束符，导致提示在"右键"处被截断。所有脚本里的弯引号已统一换成「」。
- **模板 9 会无条件弹 UAC**：旧版不论是否已是管理员，都会去提权运行一个占位路径的脚本，而且续行写法在 PowerShell 5.1 下不可靠。现在只核对剩余空间；普通权限下只打印提权命令，不自动执行。默认核对所有本地盘，`-Drive` 可指定。
- **画像反推漏判开发者**：旧版只看"残留"列表，装着 VS Code 的人反而识别不出来。现在直接检查常见开发工具目录。
- **脚本头注释与实际输出不符**：注释说有"三段式报告"，实际没有输出。现在结尾按档位汇总发现项（每档的项数、合计体积、前 5 项），并显示扫描耗时。
- 提权文档前后矛盾：一处要求"不要用 `$env:TEMP`"，另一处又统一写 `%TEMP%\wco`。现改为显式传 `-OutDir`，并说明只有换管理员账号提权时 TEMP 才会变。

### 体验
- **运行前检查**：扫描开头一次查完权限、PowerShell 版本、是否有待完成的更新重启、系统还原是否开启、C 盘是否不足 5 GB。缺什么就直接给一句修法，不阻断扫描，也不会跑到一半才报错。
- SKILL.md 阶段 1 新增第 0 步：开始前先用一句话告诉用户扫描只读、大概多久、为什么要管理员窗口；真正执行前再提醒保存工作、关掉要清理的软件。

### 代码质量
- 8 个模板函数改用 PowerShell 认可的动词，例如 `Scan-Directory` 改为 `Measure-Directory`，`Query-CompactOS` 改为 `Get-CompactOSState`。文档和 selftest 已同步。
- 新增 `PSScriptAnalyzerSettings.psd1`，CI 加跑 PSScriptAnalyzer，目前 0 条告警。
- 空 `catch {}` 改为写 Verbose；Windows CI 额外检查报告里有"运行前检查"（[PRE]）和"发现汇总"（[SUM]）两段。

## [2.0.0] - 2026-11-08

这一版不加花哨功能，主要把"可回退、不误删"从文档承诺落到代码上，并修掉几处会伤到用户的 bug。

### 修复（会伤到用户的）
- **脚本编码**：`full_scan.ps1` 含 800 多个汉字却没有 UTF-8 BOM，Windows PowerShell 5.1 会按系统 ANSI（中文系统为 GBK）读取，可能乱码或解析失败。现在所有 `.ps1` / `.psm1` 都带 BOM，selftest 会检查。
- **"移入回收站"可能变成永久删除**：以下三种情况会被拒绝执行，并报给用户：
  - 卷没有回收站（U 盘、网络盘）；
  - 回收站设为"直接删除"；
  - 体积超过回收站上限。
- **服务批量恢复其实不生效**：旧备份记的是 `Get-Service` 的 `Automatic/Manual`，`sc.exe` 不认这种写法。现在模板 12 多导出一列 `ScStart`，恢复时用它；单项回退恢复原来的启动类型，不再一律改成 `auto`。
- **模板 5 是伪代码**：原来大括号里只有注释，跑不起来。已改为可运行的只读脚本。
- **原则自相矛盾**：原则写"所有写操作须授权"，风险表第一档却写"默认自动执行"。统一为"第一档列清单、确认一次后批量执行"。
- **selftest 在没装 PowerShell 的机器上必然失败**：现在缺 pwsh 时跳过语法检查，并标 SKIP。
- **其他文件写到用户根目录**：报告、注册表备份、服务和内存基线原来写在用户根目录，和踩坑 64 冲突。现在统一写到 `%TEMP%\wco`。
- **永久删除残留**：百度网盘、迅雷残留原来直接 `Remove-Item -Recurse -Force`，现在改走回收站；删注册表键之前先 `reg export`。
- **安全降级**：
  - Defender 排除列表原来写"安全不受影响"，这是错的。现降为 🟠 HIGH，并撤回"排除 Code.exe 等 IDE 进程"的建议；改为优先推荐 Dev Drive（Defender 在其上自动用性能模式）。
  - 第三方强卸 360 脚本降为 🔴 CRITICAL 最后手段。
  - 删掉"按 F8 进安全模式"，Win10/11 默认已不支持这个按键。

### 新增
- `scripts/lib/Wco.Common.psm1`：
  - 函数：`Invoke-WcoRecycle`、`Set-WcoServiceStartType`、`Set-WcoRegistryValue`、`Add-WcoChange`、`Export-WcoUndo`、`Test-WcoAdmin`。
  - 写操作默认只演练，加 `-Apply` 才执行。
  - 执行后写 `changes.json`，并按逆序生成 `undo.ps1`。
- `full_scan.ps1`：
  - 管理员检测：普通权限运行时，报告里写明哪些数据不全。
  - `[T0]` 开机耗时实测：读事件 100，取最近 5 次的平均值。
  - Windows 10 停止支持提示。
  - 自动识别所有盘。
  - `-Quick` 真正生效。
  - 修复 `$profile` 覆盖 PowerShell 自动变量的问题。
- 内容补充：
  - 官方入口优先：设置里的清理建议、存储感知。2026 年起"Windows 更新清理"只剩 cleanmgr 里有；打开存储设置可能弹 UAC。
  - Windows.old（🟠 HIGH）。
  - Dev Drive 放包缓存（npm / pip / NuGet / Cargo / Gradle / vcpkg）。
  - winget 盘点与卸载。
  - Copilot / Recall 等 AI 组件开关。
- `data/volatile-paths.json`：微信、QQ、钉钉、TRAE 等易变路径，每条带核实日期；超过 90 天由 selftest 提醒复核。
- `evals/`：
  - 22 条触发评测，其中 7 条是不应触发的反例；
  - 10 个行为场景，每个都有 must / must_not 判定条件。
- `tests/Wco.Common.Tests.ps1`：12 个 Pester 单元测试。
- CI 加 Windows job：
  - 用 5.1 解析全部脚本；
  - 跑 Pester；
  - 真跑 `full_scan.ps1 -Quick`，并对比运行前后的服务、Run 键、电源计划，证明扫描是只读的。

### 精简
- `SKILL.md` 改成"安全底线 7 条 + 六阶段流程 + 按用户问题找手册的路由表"。去掉开场的 A/B 二选一，改为直接只读扫描、自动反推画像；新增三档预设（只清缓存 / 标准 / 深度）。
- 22 个模板从 `scan-scripts.md` 移到 `scripts/templates/tNN-*.ps1`，手册从 769 行降到 200 行左右，读手册时不用把代码装进上下文。
- 手册从 16 份合并为 14 份：
  - `windows-cleanup-optimize-pitfalls.md` 并入 `pitfalls.md`；
  - `case-study.md` 和 `trae-guide.md` 合并为 `migration-cases.md`。
- description 改为中英双语，写进用户的原话，并写明不适用的场景。
- selftest 自动核对文档里写的模板数量，防止数字和实际不一致。
- README（中英）保留原有章节结构，内容按 v2.0 全部更新：手册数、模板数、六阶段流程、安全原则、文件结构、FAQ，并加 CI 徽章；横幅去掉"100% 可回退""ZERO-HARM GUARANTEED"；PR 模板与 SECURITY.md 同步新规则。
- README 删掉不存在的文件（`validate_repo.py`、`agents/`、`SUPPORT.md`）和"绝不会误删"这类绝对化承诺。

### 已知未做
- 服务、流氓软件清单还没有改成 JSON 数据驱动，仍在 markdown 表里。
- `evals/` 只提供了用例，还没有跑出基线结果。
- 新内容涉及的设置页路径以 2026-11 的微软文档为准，未在真机逐项点验。

## [1.9.0] - 2026-09-06

### 新增
- **微软官方底层规范与深度清理避坑库（`references/windows-cleanup-optimize-pitfalls.md`）**：
  - **WinSxS 组件存储库与 DISM `/ResetBase` 风险防控**：规范组件存储安全分析与清理流程，严格禁令默认带 `/ResetBase` 参数，防止当前累积更新（LCU）被永久固化、丧失故障回滚能力；
  - **OneDrive / iCloud "文件随选 (Files On-Demand)" 水合雪崩防御**：在递归扫描与大文件排查中加入 `ReparsePoint` 与 `SparseFile` 属性拦截，严禁读取云端占位文件内容，杜绝触发后台强制下载撑爆 C 盘空间；
  - **Windows Installer (`C:\Windows\Installer`) 误删灾难拦截**：明确禁止手动批量删除 `.msi` / `.msp` 注册缓存，防止 Office、Visual Studio、SQL Server 等大型软件陷入无法更新、修复或卸载的永久损坏状态；
  - **卷影副本 (VSS) 与系统还原点防误清**：规范 `vssadmin delete shadows` 调用边界，避免静默清空用户关键系统还原点与“以前的版本”；
  - **CompactOS 原生系统文件无损压缩规范**：规范基于 WOF 驱动的 `compact /compactos:always` 压缩指令，安全稳定释放 2.0GB ~ 4.5GB C 盘空间；
  - **休眠文件 `hiberfil.sys` 瘦身权衡**：推荐使用 `powercfg /h /type reduced` 保留快速启动并缩减 50% 空间，避免盲目关闭导致开机耗时倍增。
- **工作流指令就近内联动作重构与弱引用治理（`SKILL.md`）**：
  - 全面消除流程中“详见/可参考”弱引用措辞，升级为规范的 `👉 动作：先读 [文件]` 就近内联动作指令，确保 Agent 调度时不漏步、不跳步；
  - 将深度清理避坑库无缝挂载至核心安全原则与分模块执行流程中。
- **核心扫描器与脚本库硬防御升级（`scripts/full_scan.ps1` + `references/scan-scripts.md`）**：
  - **ReparsePoint 重解析点硬过滤**：在 `Get-DirSize`、`Scan-Directory` 与 `Scan-NonSystemDrive` 中加入 `ReparsePoint` 属性硬过滤，彻底杜绝扫描过程中因读取 OneDrive/iCloud 随选占位符或目录 Junction 引发的水合雪崩与软链接死循环；
  - **模板 21（CompactOS 压缩状态查询与安全管理）**：新增 `Query-CompactOS`、`Enable-CompactOS` 与 `Disable-CompactOS` 原生 PowerShell 模板；
  - **模板 22（WinSxS 组件库安全分析与标准清理）**：新增 `Analyze-WinSxS` 与 `Start-SafeComponentCleanup` 原生 PowerShell 模板，代码级物理隔绝 `/ResetBase` 参数；
  - **全量扫描探针集成**：`scripts/full_scan.ps1` 增加 `[T21]` CompactOS 压缩状态只读探针。
- **回归测试套件强化（`scripts/selftest.py`）**：
  - 扩展 `REQUIRED_REFS` 必检清单，新增 `ResetBase`、`ReparsePoint`、`Installer` 缓存等底层避坑要点的深度内容级断言校验；
  - 补充对 `full_scan.ps1` ReparsePoint 属性过滤、CompactOS 与 WinSxS 模板的回归断言。

## [1.8.0] - 2026-09-06

### 新增
- **标准交付成果：Windows 分层体检事实卡 (Fact Card)**：
  - 在 `SKILL.md` 中规范了标准交付成果模版，涵盖 L1 磁盘与缓存、L2 自启动与驻留、L3 流氓软件与弹窗、L4 服务与内存效能四层指标，明确测量实值、正常基线与状态判定，用客观事实说话。
- **只读优先与显式授权安全纪律（Zero-Mutation）**：
  - 在核心原则中明确确立阶段 1 排查完全只读（Zero-Mutation），绝不擅自修改系统配置或移动文件；破坏性治理对策必须经用户明确授权同意后方可手动执行，且提供完整回滚命令。
- **代码级 AST 语法树回归门禁与 Pytest 支持**：
  - `scripts/selftest.py` 引入 `System.Management.Automation.Language.Parser` 对核心扫描器 `scripts/full_scan.ps1` 进行 PowerShell AST 静态语法解析，并引入 Python `ast.parse` 校验；
  - 补充 `tests/test_skill.py` 提供 Pytest 自动化发现与执行入口；
  - 补充针对坏语法与坏破坏样本的负向对抗校验断言。
- **高清矢量横幅与开源元数据补齐**：
  - 新增 `assets/banner.svg` 高清暗色系矢量封面，集成磁盘护盾、性能表盘与零伤害核心特性徽章；
  - 补齐标准 `manifest.json` 技能工程元数据。

## [1.7.0] - 2026-09-06

### 新增
- **刚需软件免卸载“弹窗彻底静音”与 IFEO 阻断技术（`references/bloatware-catalog.md`）**：
  - 针对用户无法卸载但频繁弹窗的国产刚需软件（WPS、搜狗输入法、FlashCenter、好压等），提供基于 Windows 映像劫持（Image File Execution Options, IFEO）的底层拦截方案。
  - 将弹窗专用进程（`wpscenter.exe`、`ksobulletin.exe`、`SGDownload.exe`、`SogouNews.exe`、`FFNewTask.exe`、`HaoZipPopup.exe` 等）通过 Debugger 键值重定向至系统内置静默退出程序 `systray.exe`，彻底切断弹窗拉起，同时保证主程序文字排版、输入打字、解压缩等核心功能完全正常。
  - 配套提供一键静音与一键恢复 PowerShell 脚本。
- **活动弹窗进程秒级定位器（`references/software-uninstall.md` + 模板 20）**：
  - 新增基于 Win32 原生 API（`GetForegroundWindow` / `GetWindowThreadProcessId`）的 3 秒瞬时弹窗归属溯源脚本，用户只需在弹窗弹出时点击窗口，脚本即可精准提取对应进程 ID、进程名、可执行文件完整路径及所属命令行，让伪装无标题弹窗无所遁形。
- **WMI 事件订阅持久化常驻与桌面/开始菜单快捷方式劫持审计（`references/startup-mechanisms.md` + `references/startup-audit.md` + 模板 19）**：
  - 完善自启动机制第 18 类：深度解析流氓软件利用 WMI `CommandLineEventConsumer`、`__EventFilter` 和 `__FilterToConsumerBinding` 在操作系统底层实现无进程、无服务隐蔽常驻的原理，并提供一键检测与协同清理命令。
  - 新增桌面、公共桌面、开始菜单 `.lnk` 快捷方式目标路径与附加参数审计，检测并清洗静默追加的恶意网址、渠道推广号或静默唤醒参数。
- **Windows 11 现代后台与网络传输性能调优（`references/services-optimization.md` + `references/performance-tuning.md`）**：
  - **Win11 小组件与后台 WebView 资源释放**：通过策略配置 `AllowNewsAndInterests = 0` 彻底封冻 `Widgets.exe` 与后台持续驻留的 `msedgewebview2.exe`，释放多余内存与 CPU 占用。
  - **Windows 聚焦后台静音**：抑制聚焦锁屏与后台热点推送在空闲时频繁唤醒网络与磁盘。
  - **TCP 协议栈现代化优化**：补充 Win10/Win11 原生 TCP 自动调谐级别校验（`autotuninglevel=normal`）、CUBIC 拥塞控制算法确认及网卡节能以太网（EEE）延迟规避指南。
- **踩坑记录权威扩充至 86 条（`references/pitfalls.md`）**：
  - 新增第 85 条：TCP Nagle 算法（`TcpAckFrequency`/`TCPNoDelay`）必须写入活动网卡特定的 `Interfaces\{GUID}` 路径，写在全局根路径下为无效空跑。
  - 新增第 86 条：IFEO 映像劫持拦截弹窗时，Debugger 必须指向合法静默宿主（如 `systray.exe`），不可随意填空或不存在的路径，防止系统报错中断或子进程异常循环。

### 修复
- **TCP Nagle 注册表路径缺陷修复（`references/performance-tuning.md`）**：
  - 修正此前将 `TcpAckFrequency` 与 `TCPNoDelay` 写入 `Tcpip\Parameters` 根目录的错误逻辑，改为动态获取当前具备有效 IPv4 默认网关的活动物理网卡 GUID，精准写入 `Tcpip\Parameters\Interfaces\{GUID}`，确保网络协议栈调优真实生效。
- **服务拼写错误修复（`references/services-optimization.md`）**：
  - 修正 `GammingServices` 为官方正确服务名称 `GamingServices`。
- **PyTorch 模型权重缓存路径修正（`references/scan-scripts.md` + `scripts/full_scan.ps1`）**：
  - 修正此前 `$env:LOCALAPPDATA\torch` 探测路径，规范为 PyTorch 官方统一的 `$env:USERPROFILE\.cache\torch`，并同步加入全量扫描模板 17。

### 变更
- **全量扫描脚本升级（`scripts/full_scan.ps1`）**：
  - 模板总数由 18 项扩充至 20 项，集成 `[T19]` WMI 持久化常驻与桌面/开始菜单快捷方式劫持自动审计。
  - 版本号与说明同步升至 `v1.7.0`。
- **自测试套件全面强化（`scripts/selftest.py`）**：
  - 扩展深度内容断言，覆盖网卡 GUID TCP 注册表路径、GamingServices 拼写、Win11 Widgets 优化、IFEO 映像劫持 SOP、Win32 弹窗定位器与 WMI 消费者检查，确保技能知识库的工程严谨度与可验证性。

## [1.6.0] - 2026-09-06

### 新增
- **现代开发工具链官方换盘与缓存修剪**（`references/drive-migration-official.md`）：
  - **Python uv**：支持 `UV_CACHE_DIR` 环境变量与 `uv cache prune` / `uv cache clean` 官方命令
  - **Android AVD 模拟器**：支持 `ANDROID_AVD_HOME` 环境变量将数十 GB 虚拟机镜像从 C 盘迁出
  - **ModelScope 魔搭社区**：支持 `MODELSCOPE_CACHE` 环境变量重定向
  - **PyTorch**：支持 `TORCH_HOME` 环境变量模型权重重定向
- **WSL 2.0+ 原生稀疏虚拟磁盘自动缩容**（`references/drive-migration-official.md`）：
  - 支持 Win11 23H2/24H2 原生 `wsl --manage <发行版> --set-sparse true` 稀疏磁盘模式（Linux 内删文件宿主机 VHDX 自动缩容）
  - 保留 `diskpart compact vdisk` 通用离线压缩与 export/import 迁移指南
- **微信 4.0 升级后旧版 3.x 孤岛残留治理**（`references/chat-apps-migration.md`）：
  - 针对升级 4.0 并迁移后旧版 `Documents\WeChat Files` 遗留 30GB~80GB 孤儿目录的痛点，提供 SafeRecycle 安全排查与处置 SOP
  - 补充企业微信（WeCom / WXWork）存储迁移与缓存安全清理指南
- **GitHub 顶级开源工具经验吸收**（`references/software-uninstall.md` + `references/system-cleanup.md`）：
  - 推荐顶级开源项目 **BCUninstaller (Bulk Crap Uninstaller)** 并引入其残余扫描“置信度分级（Confidence Levels）”原则
  - 规范现代驱动清理语法为 `pnputil /delete-driver oemXX.inf /uninstall`
  - 补充 Windows 原生传递优化 Cmdlet `Clear-DeliveryOptimizationCache -Force`
  - 补充系统崩溃转储（`MEMORY.DMP` / `Minidump`）安全清理指导
- **全量扫描脚本升级**（`scripts/full_scan.ps1`）：
  - 新增 `[T5E]` 专项：只读探测本地大模型（Ollama/HF/ModelScope/PyTorch）、uv 缓存、AVD 模拟器与 WSL/Docker VHDX 虚拟磁盘
  - 新增 `-Quick` 快速模式开关
  - 画像反推新增 `🤖 AI创作者/虚拟化用户`

## [1.5.0] - 2026-09-06

### 新增
- **🅰️ 全量扫描入口**（`SKILL.md` 阶段 0 二选一）：
  - 用户首次执行时 AI 询问"全量扫描 vs 画像扫描"，不再阻塞非技术用户
  - 完整流程与开场白模板见 `SKILL.md` 阶段 0
- **全量扫描主脚本**（`scripts/full_scan.ps1` + `references/scan-scripts.md` 模板 0）：
  - 一次性跑完 18 个模板，输出三段式报告（按档位 / 按类型 / 按来源模板）
  - 末尾自动反推用户画像（家庭 / 开发者 / 游戏玩家 / 笔记本）
  - 输出文件：`%USERPROFILE%\full_scan_<timestamp>.txt`
- **Shell 扩展审计升级**（`references/scan-scripts.md` 模板 16）：
  - `$expectedGood` 补充 Win11 新组件：Previous Versions / Portable Devices / CD Burning / ModernSharing / PinTo 等
  - 修复"Win11 系统自带扩展被误判为未知"的实战痛点

### 变更
- **SKILL.md 阶段 0** 拆分为"入口选择（🅰️/🅱️）"和"用户画像（仅🅱️ 模式）"
- **SKILL.md 阶段 1** 增加"🅰️ 全量扫描模式"分支说明
- **SKILL.md 阶段 2** 新增"画像自动反推"小节（仅🅰️ 模式）
- **README.md** 核心特性表更新为"两种扫描入口"（🅰️ + 🅱️）

## [1.4.0] - 2026-09-02

### 新增
- **软件深度治理与常驻服务彻底封杀**（`software-uninstall.md` + `bloatware-catalog.md` + `pitfalls.md` 79-81）：
  - **WPS Office 四层复活链根治**：`UpdateMode=manual` 配置层切断、计划任务连根拔、`wpscloudsvr` 系统服务禁用、防火墙出站阻断与旧插件池清理
  - **百度网盘**：系统常驻守护服务 `YunDetectService` 禁用/删除、`BaiduNetdiskUpdateTask` 计划任务禁用与 AppData 残留清理
  - **迅雷**：`XLServicePlatform` 与 `ThunderNetwork` 后台 P2P 上传守护服务彻底禁用与下载引擎缓存清理
  - **搜狗输入法**：`SogouCloud.exe` 云计算候选与 `SGDownload.exe` 弹窗下载器出站防火墙阻断及更新任务禁用
  - **夸克网盘**：开机常驻守护与临时分片目录治理
- **本地 AI 框架与模型大户迁移**（`drive-migration-official.md`）：
  - **Ollama 本地大模型**：官方原生环境变量 `OLLAMA_MODELS=D:\OllamaModels` 换盘指南（拯救数十 GB C 盘空间）
  - **Hugging Face / PyTorch**：预训练权重缓存环境变量 `HF_HOME=D:\HF_Cache` 迁移指南
  - **Cursor AI IDE**：代码库索引缓存与更新包残留治理
  - **Gradle / Android SDK**：`GRADLE_USER_HOME` 与 `ANDROID_HOME` 重定向
- **微信 4.x / QQ NT / 钉钉深度治理**（`chat-apps-migration.md`）：
  - 微信 4.x `%APPDATA%\Tencent\xwechat` 目录结构与清理口径（`config` 保护、`xplugin` 保留、`log`/`crashinfo` 安全清理）
  - 微信 4.x `xwechat_files` 与 OneDrive 文件夹重定向 Fallback 机制解析与探测脚本
  - QQ NT 版（v9.9+）确切设置路径（「设置 → 存储管理」聊天记录迁移与「设置 → 文件管理」接收文件保存位置）
  - 钉钉 PC 缓存支持与范围（文件存储换盘、应用内缓存清理，禁止整体搬移 `%LOCALAPPDATA%\DingTalk_91`，提供 `AlibabaProtect` 残留服务提权清理命令）
- **Win11 24H2 系统特性与避坑**（`system-cleanup.md` + `pitfalls.md` 82-84）：
  - Windows 11 24H2 “8.63 GB 更新清理显示残留” 官方计算显示 Bug 误报提醒（严禁强删 WinSxS）
  - BitLocker 全盘加密前置检测（`manage-bde -status C:`）与 48 位恢复密钥备份提醒
- **扫描模板库扩充至 18 个模板**（`scan-scripts.md`）：
  - 模板 17：本地 AI 框架与大模型缓存探测（Ollama/HuggingFace/Cursor/Gradle）
  - 模板 18：顽固后台常驻服务与守护进程深度审计（百度网盘/迅雷/搜狗/WPS）
- **自启动审计与 AutoRuns 升级**（`startup-mechanisms.md` + `startup-audit.md`）：
  - 补充 AutoRuns `-accepteula` 与 `-vt` VirusTotal 首次交互同意实操提示
  - 补充 Edge 中文策略名（「启用启动增强」）与 UI 界面名称（「启动提升」）映射表
- **selftest.py 深度内容断言增强**（`scripts/selftest.py`）：
  - 新增深度内容级断言（自动验证自启策略关键词、微信 4.x 目录、官方迁移限制与决策树存在性）

### 改进
- **SKILL.md 精简重构**：将冗长脚本抽离至 `scan-scripts.md`，主入口行数从 525 行优化至 158 行，提升 Agent 读取效率并消除规范告警（通过 skill-doctor 全部 37 项体检）
- **双语 README 架构完善**（`README.md` / `README.en.md`）：补齐 15 个参考手册的完整架构清单与中英文说明

## [1.2.0] - 2026-09-01

### 新增
- **自启动机制全清单**（`startup-mechanisms.md`）：Windows 20+ 启动点（Run/Winlogon/Active Setup/AppInit/策略 Run/StartupApproved/WMI 等），含微软官方与 MITRE 依据、检出命令、风险分级、**官方工具 AutoRuns 一键审计指南**
- **浏览器「彻底关闭」专项**（`startup-audit.md`）：Edge（启动提升 + 后台模式 + AutoLaunch + 新策略 LaunchEdgeOnWindowsStartupEnabled）与 Chrome（后台模式 + AutoLaunch）的"先切开关层再删 Run 键"完整清单，官方策略/支持页依据，根治"关了还会自启"；**纠偏：Chrome 没有「启动提升」，那是 Edge 的功能**
- **C 盘搬家官方方案优先**（`drive-migration-official.md`）：官方优先决策树 + 系统级（用户文件夹重定向/OneDrive KFM/应用移盘/页面文件/休眠/更新缓存）+ 软件级官方迁移（Steam/Epic/Xbox/浏览器/npm/pnpm/pip/JetBrains/Docker/WSL2/VirtualBox 等），全部带官方来源
- **微信/QQ/钉钉迁移专项**（`chat-apps-migration.md`）：微信 4.x/旧版目录结构对比、官方"更改保存位置"步骤、`%APPDATA%\Tencent\xwechat` 遗留坑、缓存清理、迁移验证
- **mklink 官方限制与失败案例**（`mklink-migration.md`）：微软"从未官方支持 junction 搬 AppData/Folder Redirection 不含 AppData\Local"官方依据、12 类真实失败案例（Chrome App-Bound 闪退/OneDrive 不同步/MSIX/整体搬 AppData/WSL 可移动介质等，均带来源）、兼容性预检清单
- **陷阱 68-78**（`pitfalls.md`）：浏览器复发根因、Chrome 无启动提升、StartupApproved 标记、隐藏启动点、微信 4.x xwechat 残留、OneDrive junction 失效、Chrome App-Bound、迁移后验证三动作

### 改进
- 自启动审计脚本升级：计划任务带触发器标记（Logon/Boot/Event）、新增 StartupApproved 检查节
- 迁移章节改为"官方优先，mklink 兜底"四步决策树（SKILL.md + mklink-migration.md 双重门禁）
- README 核心特性表同步"官方优先迁移"定位

### 修复
- 修正"Chrome 有启动提升"的广为流传的误传
- 修正迁移文档口径：微信/QQ 由"不兼容 mklink"升级为"官方迁移正路 + 遗留清理"

## [1.1.0] - 2026-08-21

### 新增
- **多路径检测方法学**（`bloatware-catalog.md`）：从硬编码路径改为注册表反查 → 多候选根 → 进程路径三步法
- **WPS 反复复活三层防护**（`software-uninstall.md` + `pitfalls.md`）：配置层（UpdateMode=manual）+ 任务层（3 个任务禁用）+ 服务层（wpscloudsvr 禁用）
- **非标准安装路径陷阱**（`pitfalls.md` 59）：记录 2026-08 实战案例 + 解决方案
- **HKCR 通配符陷阱**（`pitfalls.md` 60）：永久记录"不要对 HKCR\* 通配枚举"的教训
- **根目录计划任务权限陷阱**（`pitfalls.md` 62）：某些计划任务修改需要管理员
- **schtasks 隐藏错误陷阱**（`pitfalls.md` 63）：如何捕捉 Access is denied 真实错误
- **诊断脚本污染陷阱**（`pitfalls.md` 64）：脚本应放 $env:TEMP，不要放用户根目录
- **electron-updater 残留扫描模板**（`pitfalls.md` 65）
- **服务/计划任务权限分级处理**（`pitfalls.md` 66）
- **模板 16：右键菜单 / Shell 扩展审计**（`scan-scripts.md`）

### 改进
- WPS 卸载流程加入"注册表反查"和"UpdateMode 治本"步骤
- 增加 2026-08 实战沉淀的"已知良性/未知/待定"三级判定逻辑

### 修复
- 修复 WPS 自动升级被反复复活的根本问题
- 修正 bloatware 目录在非标准路径下被漏检的问题

## [1.0.0] - 早期版本

### 新增
- 六阶段工作流：诊断 → 风险分级 → 用户确认 → 分模块执行 → 验证 → 维护建议
- 13 个 reference 文档，覆盖 disk cleanup / service / task / uninstall / shell audit 等领域
- 16 个 PowerShell 扫描/清理模板
- 60+ 条实战踩坑记录
- 中国流氓软件识别清单
- WPS / 钉钉 / 360 专项卸载流程
