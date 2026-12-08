# 迁移实战案例集（含 TRAE 专项）

> 以下三案均属于**无官方迁移设置时的 `mklink /J` 兜底案例**；实施前务必先查 `drive-migration-official.md` 决策树。统一复制命令为 **`robocopy <源> <目标> /E /XJ /COPY:DAT /DCOPY:DAT /R:1 /W:1`**（必须加 `/XJ` 排除 junction，默认保留 `/sparse` 稀疏属性；禁 xcopy，禁初次 `/MIR`）；删除旧源必须先改 `.old` 再走模板 7（`Invoke-WcoRecycle`）。

---

## 三案例实操对比

| 维度 | Case A：TRAE AppData（最复杂） | Case B：VS Code 用户数据（典型 IDE） | Case C：任意常规软件（通用快迁） |
|---|---|---|---|
| **典型目录** | `%APPDATA%\TRAE SOLO CN`（含 `VMCache` 稀疏磁盘与深嵌套） | `%APPDATA%\Code` + `%USERPROFILE%\.vscode\extensions` | `%APPDATA%` 或 `%LOCALAPPDATA%\<App>` |
| **规模与耗时** | ~5.8–10 GB（~14.4 万文件），30–60 分钟 | 1–3 GB，10–15 分钟 | <5 GB，<5 分钟 |
| **特殊机制** | 含稀疏虚拟磁盘 + 内部 junction | 无稀疏文件（**官方 Portable Mode 更优**） | 无特殊陷阱（非 MSIX、无强更新校验） |
| **关键注意事项** | 复制必加 `/XJ`；完成后对 `VMCache` 跑 `fsutil sparse queryflag` 核对稀疏态 | `.vscode` 深层 `node_modules` 靠 robocopy 长路径一次过 | 先按 `mklink-migration.md` 红灯清单排除不兼容项 |

---

## Case A：TRAE AppData 迁移关键复盘

- **核心踩坑**：
  1. 未加 `/XJ` 跑 `robocopy` 导致跟随内部 junction 重复复制，文件数暴增 3 倍（14.4 万 → 29 万）、体积膨胀约 2.5 倍（5.7 GB → 8.2 GB）；改用 `robocopy /E /XJ` 后 57 秒精准完成。
  2. 误用 `xcopy` 会跳过超 260 字符深层 `node_modules`（漏掉 6.3 万文件），改全流程统一 `robocopy /E /XJ`。
  3. 清理 29 万文件的坏副本时直接 `Remove-Item -Recurse` 极慢且锁死：应立即 `Rename-Item` 瞬间改名为 `.bad`，事后集中走模板 7（仅超回收站上限且用户确认时用 `robocopy` 空目录 `/MIR` 清空）。
- **步骤**：完全退出应用 → `mkdir "D:\AppData\Roaming\TRAE-Solo-CN-Data"` → 写入 `.ps1` 运行 `robocopy ... /E /XJ /COPY:DAT /DCOPY:DAT /R:1 /W:1`（退出码 `<8` 方可继续）→ 双核对文件数/总体积及 `fsutil sparse queryflag` → 原目录 `Rename-Item` 为 `.old` → `cmd /c mklink /J` 建链 → 启动验证无误数日后将 `.old` 走 `t07-safe-recycle.ps1 -Apply` 回收（净释放 C 盘 ~5.1 GB）。

### 附：TRAE 目录结构与直接瘦身建议
TRAE 改名 TRAE Work 后默认目录仍用 `TRAE SOLO CN`（典型 ~10 GB）及 `%USERPROFILE%\.trae-cn`：
- **🟢 第一档可清**：`TRAE SOLO CN\logs`（~800 MB）与 `CachedData`（~90 MB），退出后走 T7 回收，重启自动重建。
- **🟡 第二档可选**：`VMCache`（~6 GB，删后下次用沙盒会重下镜像）；`.trae-cn` 整目录仅在彻底卸载 TRAE 后作为残留确认清理。
- **🟠 第三档慎动**：`ModularData`（~3.9 GB，含 Agent 对话与工作区上下文）与 `.trae-cn\snapshots`（10–20 GB，建议优先从 TRAE 设置里清旧快照）。TRAE 沙盒属进程隔离，允许整目录 `mklink /J` 迁 D 盘。

---

## Case B（VS Code）& Case C（通用 5 步模板）

- **VS Code 优先官方便携版（Portable Mode，零 mklink 风险）**：在 VS Code 安装目录与 `Code.exe` 同级新建 `data` 文件夹，所有配置与扩展自动存入其中。
- **如需 mklink 迁移**：
  1. 彻底结束进程（如 `taskkill /F /IM Code.exe` 并确认无 `Insiders`/子进程）；
  2. 建 D 盘目标（如 `D:\DevData\VSCode\Roaming\Code` 与 `...\UserProfile\.vscode`）；
  3. 写 `.ps1` 跑 `robocopy <源> <目标> /E /XJ /COPY:DAT /DCOPY:DAT /R:1 /W:1`（`<8` 为成功）并核对文件数/大小；
  4. `Rename-Item` 改 `.old`，`cmd /c mklink /J` 建链（例：`mklink /J "%APPDATA%\Code" "D:\DevData\VSCode\Roaming\Code"`）；
  5. 启动测试读写、格式化监听、扩展及重开持久性，数日稳定后用 `t07-safe-recycle.ps1 -Apply` 回收 `.old`。
- **Case C 适用软件（非 MSIX、无自更新校验）**：CherryStudio、Cursor、非商店版 Kimi Desktop、通义千问、豆包、Postman/Insomnia 及多数常规 Electron 应用；直接套用上述 5 步（1 GB 约 1 分钟、5 GB 约 3 分钟）。

相关：`drive-migration-official.md` · `mklink-migration.md` · `pitfalls.md`（57–65）
