# 软件卸载与残留清理（Software Uninstall）

> **汇报红线**：卸载程序结束只能说"**已启动卸载程序**"；必须重启并经 `Get-WcoInstalledProgram` + `Find-WcoLeftover` 复扫确认条目和残留均已消失，才能汇报"已卸载"。

---

## 完整六步卸载流程

每步可停：标准卸载后复扫干净即止。写操作均走 `Wco.Common.psm1`（先演练、确认后再加 `-Apply`，最后 `Export-WcoUndo` 生成 `undo.ps1`）。

| 步骤 | 动作 | 关键工具与规则 |
|---|---|---|
| **0. 盘点** | 核清全家族多条目与安装位置 | 跑 `t25-inventory-programs.ps1`（独立列出 `SystemComponent=1` 隐藏项）；单个详情用 `Get-WcoInstalledProgram -Name '*关键词*'` 取准确 `DisplayName`、`UninstallString`、`ProductCode`、`InstallLocation` |
| **1. 官方卸载** | 界面 › `Invoke-WcoUninstall` › `winget` › Appx | ① Win 设置 › 应用 / `appwiz.cpl`；② `Invoke-WcoUninstall -Name '<完整名>' -Apply` 或 `-ProductCode '{GUID}' -Apply`（交互运行 `msiexec /x`，禁用 `QuietUninstallString` 以防漏看捆绑勾选，卸载器弹窗勾选须读给用户选）；③ `winget list --name "..."` → 一次一个 `winget uninstall --id <ID> --interactive`（禁 `--silent`）；④ 商店包用 `Remove-WcoAppxPackage -Name '...' -Apply`（加 `-AllUsers -Provisioned` 需管理员，同时清已登录与未来新用户预配包；**拒绝删 Store/App Installer/WebView2/VCLibs/UI.Xaml/安全中心**） |
| **2–3. 重启与复扫** | 让用户保存工作后重启，再对比盘点 | 重启后重跑 `Get-WcoInstalledProgram` + `t25`：条目仍在则未卸净进第 6 步；条目没了但进程服务仍在进第 4 步 |
| **4. 残留打分** | 只读候选置信度评估 | `Find-WcoLeftover -Name '<名>' -Publisher '<Publisher>' -InstallLocation '<路径>'`（思路参考开源 Apache-2.0 **BCUninstaller**）：`VeryGood/Good` 候选、`Questionable` 人工核、`Bad`（仍在用/厂商公共目录）不动；**≤4 字符不做模糊匹配**，跳过 Junction，**厂商公共根 `Tencent`/`Kingsoft`/`Baidu`/`Microsoft` 绝不整删**，用户聊天/文档默认保留 |
| **5. 确认后清理** | 按序逐项演练 → `-Apply` | ① 计划任务（`Disable-WcoScheduledTask` → 确认无用后 `Remove-WcoScheduledTask`，拒 `\Microsoft\`）；② 服务（先 `Set-WcoServiceStartType -StartType disabled` + `Stop-Service`，再 `Remove-WcoService`，**禁止 `360*`/`*2345*` 通配符删，且须官方卸载后再删免破坏卸载器**）；③ 驱动（🔴 **CRITICAL**，无自动函数，详见下）；④ 注册表（`Remove-WcoRegistryKey` 先 `reg export`，拒根键/厂商共享根键，**禁用独立注册表清理器**）；⑤ 文件夹（`t07-safe-recycle.ps1` 走回收站，Program Files 需管理员） |
| **6. 自保护升级** | 仅防自保软件失效时升级 | ① 软件内先关自我保护再走官方卸载（**禁先 `Stop-Process -Force` 硬杀**）；② 重启后再看驱动（**重启前禁删 `.sys`**）；③ 建还原点（BitLocker 先 `manage-bde -status C:` 核备份密钥）进**安全模式**（设置›恢复›高级启动，Win10/11 **F8 无效**）；④ 最后手段 🔴 CRITICAL：优先厂商清除工具，第三方强卸脚本须用户逐行读完并建还原点，**严禁 `irm | iex`** |

> **第 5 步 ③ 驱动包清理（管理员，🔴 CRITICAL）**：`Get-Service` 看不到驱动。先用 `Get-CimInstance Win32_SystemDriver`、`fltmc filters`（过滤驱动）与 `pnputil /enum-drivers` 确认归属；经**官方卸载+重启**后确定属已卸载厂商再清理：先 `Checkpoint-Computer -Description "BeforeDriverDelete"`，再 `pnputil /export-driver oemXX.inf "%TEMP%\wco\driver_backup"` 后 `pnputil /delete-driver oemXX.inf /uninstall`（**严禁手删 `.sys` 或 `DriverStore\FileRepository`**；非 PnP 过滤驱动交第 6 步安全模式处理）。

---

## 识别卸载器套路 & 弹窗定位

- **卸载器套路**：默认高亮/选中"**修复/保留/我再想想**"而卸载按钮极隐蔽；多轮恐吓挽留；勾选"顺便安装/设首页"；卸完弹网页或偷偷装 B（靠第 3 步复扫抓出）；`UninstallString` 指向 URL 或"修复工具"（先 `Get-WcoInstalledProgram` 看清再用 `msiexec /x` 或 `winget`）。
- **弹窗定位（3 秒抓现行）**：直接运行模板 [`t20-locate-popup-window.ps1`](../scripts/templates/t20-locate-popup-window.ps1)（内部通过 Win32 `GetForegroundWindow` + `GetWindowThreadProcessId` 捕获弹窗进程路径与签名）。系统通知气泡或无焦点弹窗不触发前台窗口，需用户在弹窗出现时点击一下再测，或查 设置 › 系统 › 通知。

---

## 浏览器劫持修复

1. **先用浏览器设置**：Chrome 搜索引擎/启动页/扩展/重置设置；Edge 开始主页/地址栏搜索/重置；Firefox `about:preferences`、`about:preferences#search`。
2. **显示"由你的组织管理"（策略劫持）**：
   - 运行 `t23-audit-browser-hijack.ps1`（或查 `chrome://policy` / `edge://policy`），先排除单位 IT 下发（勿动）。
   - 个人电脑**只删被写入的具体值**（`HomepageLocation`、`RestoreOnStartup*`、`NewTabPageLocation`、`DefaultSearchProvider*`、`ExtensionInstallForcelist` 等），**严禁整删 `Policies\Google\Chrome` 或 `Microsoft\Edge` 键**。先 `reg.exe export` 到会话目录，再 `Remove-ItemProperty` 并调用 `Add-WcoChange` + `Export-WcoUndo` 留痕。
   - 删后立刻复活 → 存在后台守护或驱动级劫持，回查 T24/T25 或交安全软件（见 `bloatware-catalog.md`）。

---

## 高频顽固家族专项

### 1. WPS Office
- **卸载**：用 `Get-WcoInstalledProgram -Name '*WPS*'` 反查非标准路径；让用户完全退出或按确切名结束 `wps, wpp, et, wpscloudsvr, ksolaunch`；官方卸载 → 重启 → `Find-WcoLeftover -Name 'WPS Office'`。残留重点：`%APPDATA%\kingsoft\office6`、`%APPDATA%\WPS Cloud Files`（**先确认云文档已同步**）、`%LOCALAPPDATA%\Kingsoft`、`C:\ProgramData\Kingsoft`；注册表只删产品子键（如 `HKCU\Software\Kingsoft\Office`），**不删 `Kingsoft` 根键**。保留本体瘦身可走 T7 回收旧版 `addons\pool\win-i386\` 与 `WPS Office\Temp\` 并在应用内关推送。
- **治本（升级任务复活三层修复，缺一不可）**：
  1. **配置层（普通用户会话）**：`Set-WcoRegistryValue` 将 `HKCU\Software\Kingsoft\Office\6.0\Common\updateinfo` 下 `UpdateMode` 与 **`LastUpdateMode`** 同改为 `'manual'`、`UpdateNewPageAutoShown` 改为 `'false'`（只改前者会被 `ksolaunch.exe` 用后者写回；注意异账户提权会写错 HKCU，务必在用户普通会话跑）。
  2. **任务层（管理员）**：`Disable-WcoScheduledTask` 禁用 `WpsUpdateTask_<user>`、`WpsUpdateLogonTask_<user>`、`WpsWakeWnsLogonTask`（先用 `Get-ScheduledTask` 核实 `TaskPath`）。
  3. **服务层（管理员）**：`Set-WcoServiceStartType -Name wpscloudsvr -StartType disabled`。全部确认后加 `-Apply` + `Export-WcoUndo`。

### 2. 钉钉 / 360 家族 / 网盘 / 搜狗
- **钉钉（`AlibabaProtect`）**：官方卸载钉钉与"阿里巴巴 PC 安全服务" → 重启 → 仍在则停用/禁用并 `Remove-WcoService -Name AlibabaProtect`；若自我保护拒绝，按第 6 步进安全模式；目录 `DingTalk`/`AlibabaProtect` 经 `Find-WcoLeftover` 后走 T7 与 `Remove-WcoRegistryKey`。
- **360 家族（最强自保）**：先在 360 安全防护中心关闭"自我保护" → 官方卸载（或逐个 `winget uninstall --interactive`）→ **重启后再查残留**（勿事先硬删驱动）→ 仍有残留建还原点进安全模式（设置›恢复›高级启动）→ 按 `PathName -match '\\360'`（非服务显示名通配）核对 `Win32_Service` / `Win32_SystemDriver` / `pnputil` / 任务与 `Find-WcoLeftover` 再清。
- **百度网盘 / 迅雷**：仍用本体时，仅禁用随退出常驻的后台服务（网盘 `YunDetectService`、迅雷 `XLServicePlatform` / `ThunderNetwork`）并在应用内关自启/继续上传；不再使用走官方卸载 → 重启 → 清残留服务与数据（注意勿删 `%APPDATA%\Baidu` 公共根目录下其他工具如输入法数据）。
- **搜狗输入法**：设置中关"云计算候选"与资讯推送 → 禁用更新任务 → 仍弹窗时先查清 `SGDownload.exe` 真实路径再加出站防火墙拦截（`netsh advfirewall firewall add rule name="Block_SGDownload" dir=out action=block program="<完整路径>"`，升级后路径变更需重建规则）。

---

## 第三方卸载工具边界

- **BCUninstaller（推荐，Apache-2.0 开源）**：按置信度扫残留（本仓打分规则参考自它）。禁用于捆绑软件的"静默批量卸载"，只预选 Good 以上项，确认回收站可用避免其退化为永久删除。
- **Geek / Revo Free**：只作官方卸载失败后的补充，慎用"强制删除"；**HiBit Uninstaller** 未开源，禁止使用自带"修复注册表"；不推荐存在捆绑争议的 IObit。任何工具结果均不可"全选删除"。

---

## 相关文档

识别特征 → `bloatware-catalog.md` | 只关自启 → `startup-audit.md` | 服务清单 → `services-optimization.md` | 避坑 → `pitfalls.md`
