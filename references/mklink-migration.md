# 符号链接迁移（mklink 通用指南）

<!-- skill-doctor: allow-block SEC002（命令示例路径用 <user> / %用户名% 占位，无真实用户路径） -->

> **mklink 是最后手段**：动手前必先核查 `drive-migration-official.md`（微信/QQ/Steam/浏览器/开发工具/云盘大多自带官方迁移）。仅当官方无方案、路径硬编码且目标盘为本地固定 NTFS 卷时使用。

---

## 兼容性矩阵与禁止清单

- **🟡 社区可用（仍先找应用内设置）**：非 MSIX 版 AI 客户端（TRAE / Cursor / CherryStudio / WorkBuddy / Qwen / Doubao）、VS Code（也可用 Portable Mode）、Sublime、Postman/Insomnia、Discord/Slack/Telegram（优先便携版）、Obsidian（改 Vault）、Notion、Spotify/VLC/mpv。
- **⚠️ 部分兼容（优先官方替代）**：JetBrains（用 `idea.properties`）、Android Studio（`ANDROID_HOME` + `idea.properties`）、Git（`HOME` 环境变量）、npm/pnpm/yarn（改 prefix/store/cacheFolder）、Unity/UE（用 IDE 设置或 `/D`）。
- **❌ 禁止用 junction**：
  - **Docker Desktop**（WSL2 ext4 不认 junction，用安装器 `--wsl-default-data-root` / `--hyper-v-default-data-root`）；
  - **Chrome / Edge**（`App-Bound Encryption` 致程序目录闪退，User Data 易 `APPCRASH`；改用 `--user-data-dir` / `UserDataDir` 策略）；
  - **MSIX / Store 应用**（含 Claude Desktop 商店版：`AppExecLink` 重解析点及写虚拟化限制致报错）；
  - **OneDrive / OneNote**（占位符重解析点冲突会卡死同步，用官方更改文件夹位置）；
  - **微信 / QQ / 腾讯会议 / 钉钉 / Outlook**（硬编码与独占锁致损坏，走应用内设置或 `ForceOSTPath`）。

---

## 官方限制与真实失败案例（迁移前必读）

### 官方限制（Microsoft Learn）
- Junction 仅可建于**不存在的原路径位置**（先移走数据再建链接；目标须为本地固定 NTFS 卷）。
- **单路径最多 63 个 reparse point**（完整限定路径 31 个），忌深层嵌套；reparse point 会改变备份/杀软/索引预期，**VSS 不得穿越 junction 遍历**。 <!-- skill-doctor: allow CK001（63=NTFS 单路径 reparse point 上限） -->
- **微软从未官方支持用 junction 搬 `AppData`**：受支持的官方文件夹重定向清单（Roaming / Desktop / Documents / Downloads 等）**明确不含 `AppData\Local`**；Store exe 本身即 `AppExecLink` reparse point。

### 失败案例与红灯预检清单
- **失败案例实证**：① `C:\Users\<user>\AppData` 整目录迁移致开始菜单/通知/任务栏失灵；② 搬 `Windows\Installer` 或 `SoftwareDistribution` 致更新/修复/卸载失效；③ Chrome 程序目录做 junction 致 App-Bound 解密闪退、User Data 触发 `APPCRASH`；④ OneDrive 内建 junction 一直卡在 processing changes；⑤ Claude Desktop MSIX 版写入报伪 `EEXIST`、Codex 目标丢失致应用重置；⑥ WSL2 迁到 SD 卡报 `I/O error`；⑦ 便携软件退出时 `rmdir` 会直接删掉 junction 壳。
- **红灯清单（命中任一即否决或降级只迁纯缓存）**：自带增量自更新器、MSIX/UWP 包、云同步目录、关闭自动清目录的便携软件、移动硬盘/SD 卡、绑定安装路径的加密组件、多组件共享根、系统目录（`Users`/`Installer`/`WindowsApps`/`Program Files`）、含空格/深嵌套超长路径。仅无更新器、无路径校验的静态数据/纯缓存适合兜底迁移。

---

## 通用六步操作流程 & 复制工具坑

> **复制工具铁律**：**唯一推荐写成 `.ps1` 后用 `powershell -File` 运行 `robocopy` + `/XJ`**（`/E /XJ /COPY:DAT /DCOPY:DAT /R:1 /W:1`）。`robocopy` **默认跟随 junction**（不加 `/XJ` 会翻倍或死循环），且当前版本**默认保留稀疏状态**（`/sparse` 默认 yes）；禁止用有 260 字符限制且默认跟随链接的 `xcopy`；**严禁用 `/MIR` 做初次迁移**（永久删目标多出文件）。

1. **完全退出应用**：关窗口、确认无残留进程及后台服务。
2. **建目标目录**：如 `D:\AppData\Roaming\MyApp`（勿用 `- AppData` 后缀，免被误判为搬家旧备份）。
3. **robocopy `/XJ` 复制**：退出码 `0–7` 为成功，`>= 8` 立即中止检查；含稀疏文件（TRAE `VMCache` 等）可用 `fsutil sparse queryflag "<文件>"` 核对稀疏状态，防止逻辑大小膨胀占满目标盘（如体积暴涨多因漏加 `/XJ`）。
4. **双核对完整性**：对比源与目标文件总数及字节总和；差异巨大时先用目录分解定位，绝不带错继续。
5. **改名 → 建链接 → 验证后回收**：
   ```powershell
   Rename-Item -LiteralPath 'C:\Users\<user>\AppData\Roaming\MyApp' -NewName 'MyApp.old'
   # cmd /c mklink /J "C:\Users\<user>\AppData\Roaming\MyApp" "D:\AppData\Roaming\MyApp"
   ```
   待第 6 步验证稳定几天后，再跑 `t07-safe-recycle.ps1 -Path '...MyApp.old' -Apply` 进回收站（严禁直接绕过模板 7 删）。
6. **验证应用与生效**：确认 `(Get-Item <路径> -Force).LinkType` 为 `Junction` 且指向 D 盘，启动应用核对数据与文件监听；一周后复查 C 盘原目录未回涨（`pitfalls.md` #64）。

---

## 兼容性测试、回退、定期体检与选型

- **未知软件先试测**：先复制少量样本测试打开/读写并关闭回滚确认无碍再全量迁移。
- **回退与坏副本清理**：删除 junction 仅用 `cmd /c rmdir "<链接路径>"`（**PS 5.1 严禁 `Remove-Item -Recurse`**，否则可能穿透目标；只删壳不影响 D 盘数据），再反迁回数据。若产出异常膨胀坏副本，先 `Rename-Item` 改 `.bad` 并走 `t07-safe-recycle.ps1`；仅当超回收站上限且用户明确允许永久删除时，方可用 `robocopy "%TEMP%\_empty" "<坏副本.bad>" /MIR` 清空后删目录。
- **迁移后定期体检**：定期用 `t06-test-reparsepoint.ps1` 或 `full_scan.ps1 [ENV]` 检查断裂联接点。**切勿把 `LinkType` 与 `Target` 为空的 OneDrive/iCloud 云占位目录当死链删除**；确认真死链壳在 PS 5.1 下用 `[IO.Directory]::Delete($p, $false)` 删除；浏览器迁回标准路径后同步检查 `GoogleChromeElevationService` 等服务 `ImagePath`（防 Event `7000`）。
- **调试**：Sysinternals Process Monitor（`ACCESS_DENIED`/`PATH_NOT_FOUND`）、Event Viewer、`fsutil reparsepoint query`。
- **Junction（`/J`）vs Symlink（`/D`）& 权限**：同机本地目录 **99% 用 `/J`**（无需管理员权限，继承父目录权限）；仅跨 UNC 网络共享、单文件链接或特定备份工具要求时用 `/D`（`SeCreateSymbolicLinkPrivilege`，默认管理员或开发者模式）。`%APPDATA%` 属单用户私有，`%PROGRAMDATA%` 影响全机，Citrix/终端服务器优先组策略文件夹重定向。

---

## 实战案例与相关文档

案例详解见 `migration-cases.md`（Case A TRAE / Case B VS Code / Case C 通用）；官方迁移优先方案见 `drive-migration-official.md`；聊天软件见 `chat-apps-migration.md`；迁移避坑见 `pitfalls.md`（57–65）。
