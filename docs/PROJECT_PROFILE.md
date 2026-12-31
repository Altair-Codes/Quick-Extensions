# QuickExtensions（快捷扩展）项目属性与 UI 落位档案

> 本文件记录 **QuickExtensions** 的专属身份、架构、安全红线、现有 UI 视图及对齐统一液态玻璃体系的改造映射。
> 配套统一视觉与微交互规范见同目录 [QUICK_SUITE_UI_DESIGN_SYSTEM.md](QUICK_SUITE_UI_DESIGN_SYSTEM.md)。

---

## 1. 项目基础属性

| 属性项 | 当前实测值 |
| --- | --- |
| 产品名称 / 包名 | `QuickExtensions` / `QuickExtensions.app`（原名 `FrostClick / 霜键`） |
| 双语显示名 | 简体中文：**快捷扩展** · English：**QuickExtensions** |
| 宿主 Bundle Identifier | `com.altair.quickextensions` |
| Finder Sync 扩展 ID | `com.altair.quickextensions.findersync` |
| App Group Identifier | `group.com.altair.quickextensions`（配置 Apple Team 时在 `mac/Config/Local.xcconfig` 启用） |
| URL Scheme | `quickextensions://handoff` |
| 仓库地址 | <https://github.com/Altair-Codes/Quick-Extensions> |
| 当前版本 / Build | `0.7.0` / Build `19`（见 `mac/Config/Base.xcconfig`） |
| 支持平台与架构 | macOS 14.0+ Universal 2（`arm64` + `x86_64`） |
| 开源协议 | MIT License |
| 本地配置目录 | `~/Library/Application Support/QuickExtensions/`（自动无损迁移旧版 `Quick-Extensions/`、`FrostClick/`） |
| 核心技术栈 | SwiftUI + AppKit（Swift 5 / macOS 14+）+ Rust 静态库 FFI（`libfrostclick_ffi`） |

---

## 2. 产品定位与核心能力

- **定位**：Quick 家族中的 macOS Finder 右键菜单与系统快捷动作中枢，兼具伴生软件统一调度入口。
- **核心能力**：
  - **Finder 全场景右键菜单与超轻扩展**：覆盖系统磁盘与外接卷，支持空白处、单目录、单文件、多选上下文；针对 iCloud / OneDrive 同步目录提供 `系统服务 → 用快捷扩展打开…` 独立窗口；宿主预烘焙 `32×32` PNG 图标缓存，扩展真机实测 `phys_footprint ≈ 7.1 MB`。
  - **真模板新建文件**：支持 Markdown / TXT / JSON / SQL / RTF / XML / Office（`.docx`/`.xlsx`/`.pptx`）/ WPS / iWork / 开发者预设与自定义导入；文本创建经 Rust `openat(..., O_CREAT | O_EXCL | O_NOFOLLOW)` 独占写入并自动防覆盖顺延。
  - **工具箱与快捷操作**：直达终端与本机已安装 IDE、剪切粘贴、解散文件夹、文件信息与流式 MD5/SHA-256、图片格式转换（PNG/JPG/HEIC/TIFF/BMP）、常用目录直达与发送文件、18 款内置 + 512×512 自定义文件夹换标。
  - **菜单栏常驻与脱敏配置**：支持 `MenuBarExtra` 快捷面板、右键菜单实时预览、脱敏 JSON 导入导出及扩展实时内存监控。

---

## 3. 工程模块架构

| 模块 / 路径 | 职责说明 |
| --- | --- |
| `crates/frostclick-core` | Rust 纯内存业务核心：配置契约、5 类上下文菜单树生成、安全命名与动作校验 |
| `crates/frostclick-fs` | Rust 安全文件系统层：`openat` + `O_CREAT \| O_EXCL \| O_NOFOLLOW` 独占创建与防逃逸校验 |
| `crates/frostclick-ffi` | C ABI 静态库与头文件（`CFrostClickFFI`）：panic 边界捕获、受限 JSON 交换与安全内存释放 |
| `mac/Shared/` | Swift 共享 DTO、配置模型与 Schema 迁移（v5 → v6）、`FrostClickConstants.swift`（含 `QuickZipLinkageHelper` / `QuickNoteLinkageHelper`）、`UpdateModels.swift`、`MenuIconCacheKey.swift`、`FrostClickLocalization.swift` |
| `mac/FrostClick/App/` | `FrostClickApp.swift`、`AppDelegate.swift`、`FrostClickAppState.swift` |
| `mac/FrostClick/Services/` | `ActionExecutionEngine.swift`、`AppUpdateManager.swift`、`MenuIconCacheBaker.swift`、`OfficeTemplateFactory.swift`、`FolderIconService.swift`、`ScopeBookmarkManager.swift`、`SystemServiceProvider.swift` |
| `mac/FrostClick/Views/` | 12 个 SwiftUI 视图文件（见第 5 节清单） |
| `mac/FrostClickFinder/` | App Sandbox Finder Sync 扩展：`FinderSyncController.swift`、`ExtensionMenuIconLoader.swift` |

---

## 4. 安全底线与工程红线

1. **Finder Sync 扩展沙盒隔离红线（CI 强检）**：`mac/FrostClickFinder/` 内**严禁引用** `NSWorkspace.shared.icon`、`IconServices`、`FolderIconRenderer`、`CryptoKit`、`FrostClickFFIBridge`，确保图标零驻留泄露与极低内存占用。
2. **宿主与扩展权限分层**：宿主 App 为支持跨目录动作与应用内原子自替换而关闭 App Sandbox；`FrostClickFinder` 扩展严格保持 App Sandbox。
3. **零遥测离线运行**：不扫描用户私人目录，不上传路径或统计信息（仅检查更新时访问 GitHub Releases 清单）。
4. **验证后清理缓存**：运行 `xcodebuild` / `cargo` 测试后及时清理临时 `DerivedData` 与 `target/debug` 缓存。

---

## 5. UI 架构清单与统一液态玻璃体系改造映射

### 5.1 窗口与视图清单

- **主控制台窗口（`settings-main`）**：固定 `1080 × 720`（`FixedWindowSizeEnforcer` + `.windowResizability(.contentSize)`），左侧 `184pt` 导航栏 + 右侧 Bento 内容区，6 大分区（支持 `⌘1`–`⌘6`、`⌘,`）：
  1. `overview`（概览）→ `OverviewDashboardView.swift`
  2. `actions`（右键动作）→ `ToolboxSettingsView.swift`
  3. `templates`（新建模板）→ `NewFileSettingsView.swift`
  4. `folders`（目录直达）→ `FoldersHubView.swift`
  5. `icons`（图标工坊）→ `FolderIconSettingsView.swift`
  6. `settings`（设置）→ `GeneralSettingsView.swift`
- **辅助窗口与弹层**：
  - `file-info`（`520 × 400`）→ `FileInfoWindowView.swift`
  - `quick-actions`（`640 × 500`）→ `QuickActionSheetView.swift`
  - 菜单预览 Sheet → `MenuPreviewSheetView.swift`
  - 顶部菜单栏弹窗 → `MenuBarPanelView.swift`
- **样式基础**：`MainSettingsView.swift`、`GlassSurfaceModifier.swift`

### 5.2 对照 [QUICK_SUITE_UI_DESIGN_SYSTEM.md](QUICK_SUITE_UI_DESIGN_SYSTEM.md) 的现状与升级清单

| 规范维度 | 当前现状 | 对齐目标与落位文件 |
| --- | --- | --- |
| `48pt` 红绿灯同轴顶栏 | 当前为默认系统标题栏，未统一 `48pt` 透明顶栏与胶囊操作组 | `FrostClickApp.swift` + `MainSettingsView.swift`：启用透明全高顶栏（`centerY = 24pt`），右侧放置液态玻璃胶囊（含太阳/月亮日夜快捷切换与菜单预览按钮） |
| 应用内多层液态玻璃 + 同心圆角 | `FrostGlassCardModifier` 为纯白/深灰底 + `16pt` 圆角，仅 `StatusPill` 在 macOS 26+ 使用 `.glassEffect` | `GlassSurfaceModifier.swift`：升级为 `14pt/12pt/8pt` 同心 `.continuous` 圆角 + 顶部 1px 斜向高光与暗边玻璃材质（严格适配 `accessibilityReduceTransparency`） |
| 白日 / 跟随系统 / 夜晚 + 4 组 AAA 自然色板 | 仅被动跟随系统 `colorScheme`，无应用内双模式切换与自然色板 | 新增 `QuickSuiteThemeStore`（持久化 `classic` / `paper-basalt` / `moss-pine` / `glacier-tide` 与三态模式），在 `GeneralSettingsView.swift` 增加 2×2 双预览卡片与三态弹簧分段器 |
| 弹簧分段胶囊与按钮微缩反馈 | 侧栏与按钮为静态填充态，缺少弹簧过渡与 `0.96` 按压回弹 | `MainSettingsView.swift` + `GlassSurfaceModifier.swift`：侧栏选态与页内切换使用 `matchedGeometryEffect` + `.spring(duration: 0.35, bounce: 0.14)`；胶囊按钮增加 `scaleEffect(isPressed ? 0.96 : 1.0)` |
| 底部居中灵动岛 Toast & 数字等宽 | 现有 `toastBanner` 为普通 Capsule + `easeInOut(0.15)` | 升级为灵动岛胶囊过渡（`.spring(duration: 0.42, bounce: 0.22)`，尊重 `accessibilityReduceMotion`）；版本号、内存监控与计数统一 `.monospacedDigit()` |
| 左下角醒目设置齿轮入口 | 当前侧栏底栏仅展示扩展状态与版本号，设置项混在导航末尾 | 侧栏最左下角固定醒目 `gearshape` 按钮（悬停轻旋，检测到更新时右上角亮起强调色提示点），右侧并排展示扩展状态与等宽版本号 |

---

## 6. Quick 家族伴生联动契约

| 伴生应用 | 存在性探测机制 | 联动行为与未安装兜底 |
| --- | --- | --- |
| **QuickZip**（`com.altair.quickzip`） | `QuickZipLinkageHelper.locateQuickZipAppURL`（标准应用目录 + `NSWorkspace` Bundle ID 校验，排除 `/.Trash/`） | 通过 `quickzip://action` / `quickzip://handoff` 与队列触发压缩/解压；已安装且启用联动时由 QuickExtensions 统一承载右键归档菜单 |
| **QuickNote**（`com.altair.quicknote`） | `QuickNoteLinkageHelper.locateQuickNoteAppURL`（标准应用目录 + `NSWorkspace` 校验 `com.altair.quicknote`，排除 `/.Trash/`） | **仅检测到已安装时**于 Finder 右键与动作页展示「用快捷笔记打开」并经 `NSWorkspace.shared.open` 唤起；未安装时 Finder 右键不显示，绝不污染菜单；同时对外提供 `settings.json` 中的 `favorites.items` 供 QuickNote 单向同步常用目录 |

---

## 7. 应用内热更新与构建验证命令

- **更新清单地址**：`https://github.com/Altair-Codes/Quick-Extensions/releases/latest/download/update-manifest.json`
- **更新校验链**：GitHub HTTPS 白名单下载 Universal `.zip` → 流式 SHA-256 → Bundle ID / 版本核验 → `codesign --verify --deep --strict` → 备份当前 `.app` 后原子替换（失败自动回滚）并自动重启。
- **常用校验与打包命令**：

```bash
# Rust 静态检查与全量单测
cargo fmt --all -- --check
cargo clippy --workspace --all-targets -- -D warnings
cargo test --workspace --locked

# Swift 宿主与扩展全量测试
xcodebuild -project mac/FrostClick.xcodeproj -scheme FrostClick -destination 'platform=macOS' test

# 本地打包 Universal DMG + ZIP + SHA256SUMS + update-manifest.json
./scripts/package-macos.sh --version 0.7.0 --build 19 --notes "更新说明"
```
