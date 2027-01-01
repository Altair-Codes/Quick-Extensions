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
| 当前版本 / Build | `0.8.0` / Build `21`（见 `mac/Config/Base.xcconfig`） |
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
| `mac/FrostClick/Services/` | `ActionExecutionEngine.swift`、`AppUpdateManager.swift`、`HealthDiagnosticsEngine.swift`、`MenuIconCacheBaker.swift`、`OfficeTemplateFactory.swift`、`FolderIconService.swift`、`ScopeBookmarkManager.swift`、`SystemServiceProvider.swift` |
| `mac/FrostClick/Views/` | 14 个 SwiftUI 视图与主题文件（含单源生成的 `GeneratedQuickSuiteTokens.swift`、`QuickSuiteTheme.swift`、`GlassSurfaceModifier.swift` 及业务视图） |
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

- **主控制台窗口（`settings-main`）**：默认 `1080 × 720`，支持自由缩放（`minWidth: 960, minHeight: 640`，由 `MainWindowConfigurator` + `.windowResizability(.contentMinSize)` 维护 48pt 透明 overlay 顶栏与红绿灯 `centerY = 24pt` 同轴对齐），左侧 `184pt` 悬浮液态玻璃侧栏 + 右侧全高内容区（滚动内容自然穿过透明顶栏下方，恢复系统原生滚动指示器），6 大分区（支持 `⌘1`–`⌘6`、`⌘,`）：
  1. `overview`（概览）→ `OverviewDashboardView.swift`（顶部健康自检状态条与可展开 4 维诊断/一键修复面板 + 按使用频次分层的快捷入口区，正常态收起为紧凑一行且零多余 Pill）
  2. `actions`（右键动作）→ `ToolboxSettingsView.swift`（支持幽灵行/插入线拖拽排序、`.app` 拖入、右键菜单收纳/展开切换）
  3. `templates`（新建模板）→ `NewFileSettingsView.swift`（默认主列表仅展示已启用模板、已停用项折叠收纳至「更多模板」并支持 `⌘F` 全量搜索，保留拖拽排序与悬停正文预览）
  4. `folders`（目录直达）→ `FoldersHubView.swift`（支持常用目录与发送目标拖拽排序与拖入文件夹）
  5. `icons`（图标工坊）→ `FolderIconSettingsView.swift`（18 款内置 + 自定义 512×512 图标网格，悬停 `1.06` 弹簧微反馈）
  6. `settings`（设置）→ `GeneralSettingsView.swift`（4 组自然色板 2×2 真实迷你窗口缩略图 + 圆形扩散主题切换 + Dock/菜单栏/开机启动/权限统一收口）
- **辅助窗口与弹层**：
  - `file-info`（`520 × 400`）→ `FileInfoWindowView.swift`
  - `quick-actions`（`640 × 500`）→ `QuickActionSheetView.swift`
  - 菜单预览 Sheet → `MenuPreviewSheetView.swift`
  - 顶部菜单栏弹窗 → `MenuBarPanelView.swift`
- **样式与单源 Token 基础**：`design-tokens/design-tokens.json`、`scripts/generate_design_tokens.py`、`GeneratedQuickSuiteTokens.swift`、`QuickSuiteTheme.swift`、`GlassSurfaceModifier.swift`、`MainSettingsView.swift`

### 5.2 对照 [QUICK_SUITE_UI_DESIGN_SYSTEM.md](QUICK_SUITE_UI_DESIGN_SYSTEM.md) v2.0 的落地现状

| 规范维度 | 当前已落地实现（v0.8.0 · UI v2.1 + 健康自检一键修复） | 落位文件 |
| --- | --- | --- |
| 单一事实源 Token 与对比度门禁 | 全量消费 `QuickDesignTokens`（`#066698`/`#4DC4F0` 家族青蓝、白日 `#F5F5F7` 画布、夜晚两档层级 `#121418`/`#1C1F26`/`#252932` 与侧栏 `#1D2129`、随色板派生语义色、`11/13/15` 三档字号、`14/12/8/6/999` 同心圆角、`snappy/gentle/bouncy` 三档弹簧）；`generate_design_tokens.py --check` 240 项 WCAG 全绿 | `design-tokens/design-tokens.json`、`GeneratedQuickSuiteTokens.swift`、`QuickSuiteTheme.swift` |
| 三档玻璃 + 1pt 折射高光环 | `capsule / sidebar / popover` 三档玻璃明确分级，明确 `1pt` 内描边、全周可见玻璃高光环（`rimHighlight`）与顶部 `+30%` 折射高光，`contentCard` 升级为 `.regularMaterial` + 克制 elevated tint；macOS 26+ 将 `.glassEffect` + `glassEffectID` 推广至顶栏胶囊组、悬浮侧栏壳体与底部灵动岛，macOS 14–15 平滑降级至原生 material，完整适配 `accessibilityReduceTransparency` | `GlassSurfaceModifier.swift`、`MainSettingsView.swift`、`MenuPreviewSheetView.swift`、`MenuBarPanelView.swift` |
| 健康自检与一键修复（4 维） | 顶部健康状态条：4 项全正常时收起为紧凑一行（绿点 + 内存 + 查看详情/重新检测），存在任一异常时保持降噪柔底（危险色 `6%` 柔底无红框/无红 Pill）并可展开 4 项诊断清单（Finder 扩展、共享容器与图标缓存、安全书签与常用/发送目录、QuickNote/QuickZip 伴生联动），支持单条精准修复与一键修复全部及即时内联结果反馈 | `HealthDiagnosticsEngine.swift`、`ScopeBookmarkManager.swift`、`FrostClickAppState.swift`、`OverviewDashboardView.swift` |
| Overlay 48pt 顶栏、环境光晕与自由缩放 | 顶栏采用 overlay 叠于滚动内容上方（内容留顶安全距滚动穿过玻璃），去除顶栏与正文重复大标题；底层叠加双色相色板光晕（`ambientPrimary 11–13%` + `ambientSecondary 8–10%`）；主窗支持 `min 960×640` / 默认 `1080×720` 自由缩放并保持红绿灯 `centerY = 24pt` 齐平；恢复系统原生滚动指示器 | `FrostClickApp.swift`、`GlassSurfaceModifier.swift`、`MainSettingsView.swift` |
| 统一选中态、降噪概览与折叠模板列表 | 侧栏与列表选中态统一为「强调色 `12%` 底 + 强调色文字 + 左侧 `3pt` 竖条」；概览卡片右上角计数降级为 `13pt` 正文加粗 + `.monospacedDigit()`；新建模板默认仅显示已启用项，停用项折叠进「更多模板（N）」并保留 `⌘F` 全量搜索 | `MainSettingsView.swift`、`OverviewDashboardView.swift`、`NewFileSettingsView.swift`、`FoldersHubView.swift`、`ToolboxSettingsView.swift` |
| 真实迷你界面色板预览与细节交互打磨 | 设置页 4 组自然色板 2×2 渲染真实迷你窗口缩略图（选中卡 `2pt` 强调色描边 + 右上角放大 `24pt` 对勾角标 + 未选中卡降对比）与圆形扩散过渡；列表拖拽排序支持幽灵行与 `2pt` 强调色插入线；模板行悬停弹出正文/元信息预览 Popover；图标工坊悬停 `1.06` 弹簧缩放；底部灵动岛支持弹性宽度、错误 `4pt × 2` 轻抖及多消息排队合并 | `GeneralSettingsView.swift`、`NewFileSettingsView.swift`、`ToolboxSettingsView.swift`、`FoldersHubView.swift`、`FolderIconSettingsView.swift`、`MainSettingsView.swift` |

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
./scripts/package-macos.sh --version 0.8.0 --build 21 --notes "更新说明"
```
