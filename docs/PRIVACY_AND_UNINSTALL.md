# 隐私承诺、卸载方法与常见问题排查

## 1. 零追踪隐私承诺

**FrostClick（霜键）** 完全在本地运行：

- **无账号、无登录、无使用统计**：不包含任何统计 SDK、崩溃收集服务或推广追踪代码。
- **唯一联网行为**：仅在你主动检查更新或开启「启动时自动检查更新」时，向 GitHub Releases（`https://github.com/Altair-Codes/frost-click/releases`）发起只读 `GET` 请求获取 `update-manifest.json` 及更新压缩包，请求头与载荷**不包含**任何本机路径、文件名、硬件序列号或用户标识。
- **配置导出自动脱敏**：通过「导出配置（脱敏）」生成的 JSON 会自动把常用目录与发送目标路径中的个人用户目录替换为 `~`，并剔除自定义作用域路径、本地导入模板及自定义图标路径。

---

## 2. 本机数据存放位置

| 路径 | 用途 |
|---|---|
| `/Applications/FrostClick.app` | 主应用程序及内嵌 `FrostClickFinder.appex` |
| `~/Library/Application Support/FrostClick/settings.json` | 你的本地配置快照 |
| `~/Library/Application Support/FrostClick/menu-icons/` | 宿主预烘焙的 `32×32` 菜单图标缓存 |
| `~/Library/Application Support/FrostClick/templates/` | 用户导入的自定义新建模板 |
| `~/Library/Application Support/FrostClick/icons/` | 用户导入的文件夹自定义图标（512×512 PNG） |

---

## 3. 完整卸载步骤

1. 打开 **系统设置 → 通用 → 登录项与扩展 → Finder 扩展**（或旧版系统 **系统设置 → 隐私与安全性 → 扩展 → 已添加的扩展**），取消勾选 **霜键（FrostClick）**。
2. 退出菜单栏上的 **霜键**，将 `/Applications/FrostClick.app` 移入废纸篓（**不会影响你用霜键创建的任何文档或文件夹**）。
3. 如需一并清除个人偏好与缓存，可删除：
   ```bash
   rm -rf "$HOME/Library/Application Support/FrostClick"
   defaults delete com.songh.frostclick 2>/dev/null || true
   ```

---

## 4. 常见问题排查

### Q1：Finder 右键菜单里没有看到霜键？
- 检查 **系统设置 → 登录项与扩展 → Finder 扩展** 中是否已勾选「霜键」。
- 在 **霜键 → 设置 → 使用范围** 中确认当前目录属于作用范围（默认「系统磁盘 + 外接磁盘」）。
- 若处在 **iCloud 云盘 / OneDrive / 桌面** 等系统同步目录，Apple 系统可能把右键菜单分配给同步盘自身扩展：可通过 Finder **「服务 → 用霜键打开…」** 呼出快捷动作窗口，或点击右上角菜单栏霜键图标直接执行。

### Q2：更新重启后菜单还是旧版本或菜单图标未刷新？
- 打开新版霜键静待 1–2 秒即可在后台自动刷新 `menu-icons/`；如 Finder 仍缓存旧版 `.appex`，在终端执行 `pluginkit -e use -i com.songh.frostclick.FinderSync` 或重启一次 Finder（`Option + 右键 Dock Finder 图标 → 重新开启`）即可生效。

### Q3：系统提示无法验证开发者？
- 当前开源直发构建尚未绑定付费 Apple Developer ID 公证证书。可在 Finder 中按住 `Control` 点击 `FrostClick.app` → **打开**，或在 **系统设置 → 隐私与安全性** 点击 **仍要打开**。
