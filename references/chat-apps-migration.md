# 微信 / QQ / 钉钉：数据迁移与缓存清理（Chat Apps）

<!-- skill-doctor: allow-block SEC002（路径示例用 <用户名> 占位，无真实用户账户路径） -->

> **绝对共识**：微信/QQ/钉钉路径硬编码且机制特殊，**严禁使用 `mklink /J` 迁移**（易致数据库损坏或丢失，`pitfalls.md` #60）。必须使用**应用内置存储迁移**并分离清理遗留/纯缓存目录。

---

## 一、微信 PC 版（区分 4.x 与 3.9 旧版）

| 版本 | 聊天数据目录 | 配置/插件缓存（**不随迁移搬走**） | 进程名线索 |
|---|---|---|---|
| **4.x（新）** | `Documents\xwechat_files\wxid_*` 或 `%USERPROFILE%\xwechat_files\` | `%APPDATA%\Tencent\xwechat`（社区实测可近 1 GB） | `Weixin.exe`（4.0.6.33+）或 `WeChat.exe` |
| **3.9 及更早** | `Documents\WeChat Files\wxid_*` | `%APPDATA%\Tencent\WeChat` | `WeChat.exe` |

> **官方架构红线（腾讯 FAQ）**：4.0+ 会在同盘新建 `xwechat_files`，**新旧版本数据不可混用，禁止把 `WeChat Files` 手工拷入 `xwechat_files`**；若文档目录开了 OneDrive 备份冲突，微信 4.x 常回退到 `$env:USERPROFILE\xwechat_files`，迁移前两处都应只读测量。

- **官方迁移入口**：
  - **4.x**：主界面右下角「设置」›「**账号和存储**」›「**存储位置**」→ 选 D 盘空目录重启验证。（注：改到旧 `WeChat Files` 同级只用于重装系统未触发导入的场景。）
  - **3.x**：设置 › **通用设置** → 更改「微信文件默认保存位置」至非系统盘。
  - *卡在"暂时无法迁移"*：彻底杀干净 `Weixin.exe`/`WeChat.exe`/`WeChatAppEx.exe`，换新空目录并确保 D 盘空间足够。
- **缓存清理**：优先应用内存储空间管理；手动兜底须**完全退出微信后**用 `t07-safe-recycle.ps1` 回收：
  - 4.x 仅可清 `xwechat_files\wxid_*\cache`、`temp` 与 `%APPDATA%\Tencent\xwechat\{log,crashinfo,dump}`；**严禁动 `config`、`login` 与未确认的 `xplugin`**，小程序缓存（`radium\Applet`）在应用内删。
  - 3.x 优先应用内清理（`FileStorage\{Cache,Image,Video}` 直接删易丢原图）。
- **4.x 升级后旧版 `WeChat Files` 处置（硬链接陷阱）**：4.x 导入旧记录时**优先用硬链接，大部分历史图片/视频未占双份空间**，直接删除释放量往往远小于资源管理器显示值。SOP：① 在 4.x 核实全部账号历史消息/文件完整；② 用 `fsutil hardlink list` 或 WizTree 估算真实可释放空间并告知上限差距；③ 改名 `WeChat Files_old` 观察 3–7 天；④ 走 `t07-safe-recycle.ps1 -Apply` 进回收站，再按确认清空。
- **排查"改了还占 C 盘"**：检查新路径生效、C 盘 `%APPDATA%\Tencent\xwechat`、`Documents\WeChat Files` 硬链接与 `$env:USERPROFILE\xwechat_files` OneDrive 回退目录。

---

## 二、企业微信 / QQ NT / 钉钉

- **企业微信（WXWork）**：
  - 位置：`Documents\WXWork`（或 `$env:USERPROFILE\Documents\WXWork`）与 `%APPDATA%\Tencent\WXWork`。
  - 迁移/清理：头像 › 设置 › 存储管理 › **文件储存位置** 改 D 盘（企业策略可能锁定勿绕过）；用「存储空间 › 前往清理」只清 Cache；彻底退出 `WXWork.exe` 后可 T7 回收 `%APPDATA%\Tencent\WXWork\Data\{Crash,log}`，**绝不删含聊天记录的 `.db`**。
- **QQ NT（v9.9+）**：
  - 迁移：数据在 `Documents\Tencent Files\<QQ号>`（存疑：左下角菜单 › 设置 › 存储管理/文件管理修改，改后**彻底退出残留 `QQ.exe`** 再重启防写回）。
  - 瘦身安全边界：① 安装目录 `versions\` 下大体积 `.zip` 更新包，先读 `versions\config.json` 核实未被 `curVersion` 与 `readyInstaller` 引用后再用 T7 回收（勿删现役版本）；② 手动清 `%APPDATA%\QQ\Partitions\*` 或 `%APPDATA%\QQEX` 时**仅限 `Cache`、`Code Cache`、`GPUCache`、`Dawn*Cache`、`v8-compile-cache`、`wasm`、`Service Worker\CacheStorage`**，**严禁触碰 `Local Storage`、`IndexedDB`、`Network` 与现役 `Tencent Files` 目录**（即使父目录因历史迁移带乱码名，只要近期有写入且含现役数据结构即禁止当残留删）。
- **钉钉（DingTalk）**：
  - 数据在 `%APPDATA%\DingTalk` / `%LOCALAPPDATA%\DingTalk_<数字>`（应用数据不支持改盘符，仅可改接收文件位置）。清理优先应用内「高级 › 清理缓存」或完全退出后 T7 回收 `Cache`/`Code Cache`/`GPUCache`。
  - **卸后残留"钉钉保镖"（`AlibabaProtect`）**：核实无其他阿里系软件（`Get-WcoInstalledProgram`）后，管理员按序 `Set-WcoServiceStartType -StartType disabled -Apply` → 重启观察 → `Remove-WcoService -Apply` → `AlibabaProtect` 目录改 `.old` 后 T7 回收 → `Export-WcoUndo`；被自保拒绝则按 `software-uninstall.md` 第 6 步安全模式处置，**禁 `sc delete` + `rd /s /q`**。

---

## 通用排坑速查

| 现象 | 对策 |
|---|---|
| 应用内迁移中断 | 旧目录未丢但会产生新旧两份占盘，清掉不完整目标目录后重试 |
| 改了存储仍涨 C 盘 | 配置/登录/插件缓存（如 `%APPDATA%\Tencent\xwechat`）留在 C 盘 |
| 历史搬家留乱码目录 | 先核对最后写入时间与 `Tencent Files`/`nt_qq`/`wxid_*` 结构，现役数据禁删 |

相关：`drive-migration-official.md` · `mklink-migration.md`（不兼容详情）· `scan-scripts.md`（T7）· `software-uninstall.md`
