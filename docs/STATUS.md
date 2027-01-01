# Quick-Extensions（快捷扩展）开发与验证状态表

> **说明**：本项目于 `v0.6.0` 起从 `FrostClick（霜键）` 正式更名为 **Quick-Extensions（快捷扩展）**，并同步重命名远端仓库为 `Altair-Codes/Quick-Extensions`。
> **记录原则**：仅勾选实际完成且真机或自动化验证通过的条目；未运行或未在真机点测的场景保持 `[ ]` 并标明「待用户真机手测」或「未测」。

## 本机基准环境

- **OS**: macOS 27.3 (Build `26C62`, `arm64`)
- **Xcode**: 27.3 (Build `27C47`, `macosx27.3`)
- **Rust**: `rustc 1.100.1` (`aarch64-apple-darwin`)
- **签名现状**: 无 Apple Development Team 证书与 Provisioning Profile，采用本地 Ad-hoc 签名（`CODE_SIGN_IDENTITY = -`）

## 任务总览

| 完成 | ID | 状态 | 说明 |
|---|---|---|---|
| [x] | T00 | 已完成（自动化与打包已实测） | 完成 Git 初始化、`Cargo.toml` workspace、Xcode 4 Targets（`BuildRustFFI`、`FrostClick`、`FrostClickFinder`、`FrostClickTests`）+ 共享 scheme、AppIcon 冰蓝液态玻璃图标、嵌入 `.appex`、`codesign --verify --deep --strict` 通过，宿主已接入 `frostclick_version` 展示。 |
| [ ] | T01 | 代码与本地包就绪，**待用户真机点测** | 已实现 Finder Sync / NSServices / MenuBarExtra 探针与脱敏遥测，保留 `dist/FrostClick.app` (12M)。**已实证阻塞**：无 Apple Team Provisioning Profile 时 Xcode 27.3 拒绝构建携带 `com.apple.security.application-groups` 的目标，已拆分为 `*.AppGroup.entitlements`，故 App Group 跨进程同步待配置 Apple Team 后实测；NSServices 与 MenuBarExtra 原型可立即真机验证。 |
| [x] | T02 | 已完成（自动化已实测） | 固化 Schema v1 JSON 契约、Rust `build_menu` / `validate_action` / `create_text_in_dir_fd`、C ABI (`frostclick-ffi`)、`fixtures/` 6 个场景与期望树，Rust 18 项单测与 Xcode `FrostClickTests` 6 项双向单测全通过。 |
| [ ] | T03 | 未开始 | 前置 T01 真机结果（需确认 App Group 签名条件） |
| [ ] | T04 | 未开始 | 快速打开、终端与复制路径完整交付 |
| [ ] | T05 | 未开始 | 文本模板与常用目录完整交付 |
| [ ] | T06 | 未开始 | 完整设置窗口、拖动排序、预览、菜单栏、引导与辅助功能 |
| [ ] | T07 | 未开始 | MVP 验收 |
| [ ] | T08 | 未开始 | 兼容性、性能与 Intel/Apple Silicon 覆盖回归 |
| [ ] | T09 | 未开始 | 开源文档、候选包与公证状态记录 |

---

## 本轮实测命令与结果记录

### T00 & T02 变更清单

- Rust：`Cargo.toml`、`Cargo.lock`、`crates/frostclick-core/`、`crates/frostclick-fs/`、`crates/frostclick-ffi/`
- 跨语言 Fixtures：`fixtures/snapshot_default.json`、`fixtures/snapshot_compact.json`、`fixtures/snapshot_future_version.json`、`fixtures/context_*.json`、`fixtures/expected/menu_*.json`
- Swift & Xcode：`mac/Config/`、`mac/Shared/`、`mac/FrostClick/`、`mac/FrostClickFinder/`、`mac/FrostClickTests/`、`mac/FrostClick.xcodeproj/`
- 脚本与文档：`scripts/build-rust-lib.sh`、`scripts/generate-app-icon.sh`、`PLAN.md`、`README.md`、`LICENSE`、`docs/spike.md`

### 实跑命令与输出摘要

1. `cargo fmt --all -- --check` → **exit 0**
2. `cargo clippy --workspace --all-targets -- -D warnings` → **exit 0**
3. `cargo test --workspace --locked` → **18 passed, 0 failed**：
   - `frostclick-core`：10 passed（含 4 种上下文 + 无目标、禁用/缺失应用、未来 schema 保护、损坏 JSON、未知枚举、紧凑子菜单深度限制、动作过期与 revision 校验）
   - `frostclick-fs`：5 passed（含 20 线程并发建文件不覆盖哨兵文件、空格/引号/中文/emoji/组合字符、符号链接与逃逸拦截、只读权限映射、写失败按 `(dev, ino)` 清理）
   - `frostclick-ffi`：3 passed（ABI v1、空指针/超限/坏 UTF-8 拦截、6 组 fixtures 一致性、`dir_fd` 建文件）
4. `cargo test --workspace --release --locked -- --nocapture perf_build_menu_100_actions` → **passed**：
   - 100 动作 1,000 次构树实测：`p50=0.0422ms p95=0.0475ms p99=0.0741ms`（目标 P95 ≤ 10 ms）
5. `xcodebuild -project mac/FrostClick.xcodeproj -scheme FrostClick -destination 'platform=macOS' -derivedDataPath build/DerivedData test` → **TEST SUCCEEDED**：
   - `FrostClickTests.xctest`：6 passed, 0 failed (`FixtureParityTests`: 1, `FrostClickFFITests`: 3, `HandoffAndCreateTextTests`: 2)
6. `xcodebuild -project mac/FrostClick.xcodeproj -scheme FrostClick -destination 'platform=macOS' -configuration Debug -derivedDataPath build/DerivedData build` → **BUILD SUCCEEDED**
7. `codesign --verify --deep --strict` & `codesign -d --entitlements :-` → **OK**：
   - `FrostClick.app` 与内嵌 `Contents/PlugIns/FrostClickFinder.appex` 均已开启 `com.apple.security.app-sandbox`，本地 Ad-hoc 包未包含 `com.apple.security.application-groups`
8. 产物保留与缓存清理：
   - 已保留 `dist/FrostClick.app`（`12M`，已被 `.gitignore` 忽略）供 T01 真机点测
   - 已删除 `build/` 与 `target/` 全部中间编译缓存

## 新增交付：v0.3.0 原创极简 Bento 界面、新图标与卡顿根治

- **卡顿与内存优化**：[SharedContainerStore.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/Shared/SharedContainerStore.swift) 新增进程级容器路径缓存（消除重复磁盘探针写入）与 `.tmp-*` 孤儿文件清扫；[FolderIconRenderer.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/Shared/FolderIconRenderer.swift) 全面接入 `NSCache` 与现代 `drawingHandler`；[FrostClickAppState.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/App/FrostClickAppState.swift) 将初始化清理异步化并读取真实 `phys_footprint`。
- **全新原创界面与透明圆角新 Logo**：重做无黑框透明超椭圆冰蓝液态玻璃图标（[generate-app-icon.sh](file:///Users/songh/Documents/personal-project-folder/frost-click/scripts/generate-app-icon.sh)）；重构 6 页极简 Apple 原生界面（[OverviewDashboardView.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/Views/OverviewDashboardView.swift)、[MainSettingsView.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/Views/MainSettingsView.swift)、[FoldersHubView.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/Views/FoldersHubView.swift) 等）。
- **自动化与冒烟实测（v0.3.0）**：Rust 18 项单测通过；`xcodebuild test` 共 **13** 项全通过；真机拉起 `dist/FrostClick.app` 冒烟 4 秒存活（`CPU 1.4%`、`RSS 125,760 KB`，无残留 `.tmp-*` 临时文件）。

## 新增交付：v0.4.0 扩展内存瘦身（< 20 MB）、单文件菜单补齐与 P1 实用完善

- **扩展内存架构重做**：新增纯 Foundation 图标缓存键 [MenuIconCacheKey.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/Shared/MenuIconCacheKey.swift)、宿主侧 32×32 PNG 异步烘焙器 [MenuIconCacheBaker.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/Services/MenuIconCacheBaker.swift) 与扩展侧无 `IconServices` 加载器 [ExtensionMenuIconLoader.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClickFinder/ExtensionMenuIconLoader.swift)；从 `FrostClickFinder` 目标移除 `FrostClickFFIBridge.swift`、`UpdateModels.swift`、`FolderIconRenderer.swift` 与 `-lfrostclick_ffi`。
- **单文件与防裁切右键体验补齐**：[FinderSyncController.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClickFinder/FinderSyncController.swift) 为单文件/单目录/多选补齐 `新建文件`、`文件（夹）图标`、`剪切粘贴` 与轻量 `文件信息 ›` 快捷子菜单；Schema v3（[FrostClickSettings.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/Shared/FrostClickSettings.swift)）将 `mergeOpenAppSubmenu` 默认设为 `true`（终端置顶、多 IDE 收纳子菜单）。
- **宿主 P1 增强**：[OverviewDashboardView.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/Views/OverviewDashboardView.swift) 实时展示扩展与宿主 `phys_footprint`；[GeneralSettingsView.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/Views/GeneralSettingsView.swift) 接入脱敏配置导入/导出；[ActionExecutionEngine.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/Services/ActionExecutionEngine.swift) 与 [FileInfoWindowView.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/Views/FileInfoWindowView.swift) 支持 1 MB 分块流式 MD5 + SHA-256 计算；[MenuBarPanelView.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/Views/MenuBarPanelView.swift) 新增搜索过滤；[ToolboxSettingsView.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/Views/ToolboxSettingsView.swift) 补充拖拽手柄与上移/下移排序按钮。
- **实测结果（v0.4.0 Build 5）**：
  - `cargo fmt --all -- --check`、`cargo clippy --workspace --all-targets -- -D warnings`、`cargo test --workspace --locked`：**18 passed, 0 failed**；
  - `xcodebuild test` (`FrostClickTests`)：**16 passed, 0 failed**；
  - 独立模拟 Finder Sync 扩展加载 78 张已烘焙 32×32 PNG 并执行 50 轮 XPC `NSKeyedArchiver` 序列化，实测 `footprint` 为 **`9,025 KB`（~8.8 MB，< 20 MB 目标）**、`OS Alloc Once = 16 KB`、`iconservices.store` 映射文件 **`0`** 个（`v0.3.0` 原为 `152 MB / 1.14 GB peak`、`392` 个 `iconservices.store`）；
  - `./scripts/package-macos.sh --version 0.4.0 --build 5 --arch arm64`：产出 `FrostClick-0.4.0-macos-arm64.dmg`（4.3 MB，`hdiutil verify` VALID）与 `FrostClick-0.4.0-macos-arm64.zip`（3.9 MB），`codesign --verify --deep --strict` 通过。

## 新增交付：v0.5.0 全量功能收尾与 GitHub Actions Universal 云端打包

- **开发者预设与双语菜单**：[FrostClickSettings.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/Shared/FrostClickSettings.swift) 补充 Java / Vue / TypeScript / README / `.gitignore` / Dockerfile 开发者预设（默认关闭按需开启）；[FrostClickLocalization.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/Shared/FrostClickLocalization.swift) 与 [FinderSyncController.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClickFinder/FinderSyncController.swift) 实现中英双语右键菜单。
- **NSServices 快捷窗与菜单预览**：新增 [QuickActionSheetView.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/Views/QuickActionSheetView.swift) 独立快捷动作窗口与 [MenuPreviewSheetView.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/Views/MenuPreviewSheetView.swift) 四场景菜单实时预览。
- **控制台交互、快捷键与无障碍**：[NewFileSettingsView.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/Views/NewFileSettingsView.swift) 支持正文弹窗编辑与开发者预设补充；[FoldersHubView.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/Views/FoldersHubView.swift) 与 [ToolboxSettingsView.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/Views/ToolboxSettingsView.swift) 支持拖入 `.app`/文件夹、路径缺失检测与重新定位、`⌘F` 聚焦搜索；[OverviewDashboardView.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/Views/OverviewDashboardView.swift)、[MainSettingsView.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/Views/MainSettingsView.swift) 与 [FrostClickApp.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/App/FrostClickApp.swift) 接入快速上手引导、降低透明度/动效适配与 `⌘1–⌘6` / `⌘,` 快捷键。
- **开源文档与云端 Universal CI/Release**：新增 [CONTRIBUTING.md](file:///Users/songh/Documents/personal-project-folder/frost-click/CONTRIBUTING.md)、[PRIVACY_AND_UNINSTALL.md](file:///Users/songh/Documents/personal-project-folder/frost-click/docs/PRIVACY_AND_UNINSTALL.md)、[README.en.md](file:///Users/songh/Documents/personal-project-folder/frost-click/README.en.md)、[ci.yml](file:///Users/songh/Documents/personal-project-folder/frost-click/.github/workflows/ci.yml) 与升级版 Universal [release-macos.yml](file:///Users/songh/Documents/personal-project-folder/frost-click/.github/workflows/release-macos.yml)。
- **本地快速验证结果（v0.5.0 Build 6）**：
  - `cargo fmt --all -- --check`、`cargo clippy --workspace --all-targets -- -D warnings`、`cargo test --workspace --locked`：**18 passed, 0 failed**；
  - `xcodebuild test` (`FrostClickTests`)：**18 passed, 0 failed**；
  - 扩展静态隔离校验：零调用 `NSWorkspace.shared.icon`、`IconServices`、`FolderIconRenderer`、`CryptoKit`、`FrostClickFFIBridge`；
  - 本地未额外耗时打包 DMG，直接推送 tag `v0.5.0` 由 GitHub Actions (`macos-15`) 云端编译 Universal（`arm64 + x86_64`）并自动发布 Release。

## 新增交付：v0.5.1 扩展点击失灵根因修复与真实内存验证

- **点击失灵根因与修复**：确认 FinderSync 跨 XPC 传递 `NSMenuItem` 时会丢失 `representedObject`（始终为 `nil`）而保留 `tag` 与 `title`。新增纯 Foundation 两代滚动注册表 [MenuActionPayloadRegistry.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/Shared/MenuActionPayloadRegistry.swift) 与 [FinderSyncController.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClickFinder/FinderSyncController.swift) `tag` 主键 / `title` 兜底分发；[RequestHandoffQueue.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/Shared/RequestHandoffQueue.swift)、[FrostClickAppState.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/App/FrostClickAppState.swift) 与 [AppDelegate.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/App/AppDelegate.swift) 接入零 CPU `kqueue` 目录监听、冷启动 URL 缓冲及多通道认领去重静默；顺带将打开常用目录由选中文件改为直接打开目标目录。
- **真机实测结果（v0.5.0 扩展 & v0.5.1 单测）**：
  - 本机已安装 `FrostClick v0.5.0` 扩展进程（PID `93472`）实测 `phys_footprint` 降至 **`7,249 KB`（~7.1 MB，峰值 `7,953 KB` / `OS Alloc Once = 16 KB`）**，远优于 `< 20 MB` 目标；
  - `cargo fmt --all -- --check`、`cargo clippy --workspace --all-targets -- -D warnings`、`cargo test --workspace --locked`：**18 passed, 0 failed**；
  - `xcodebuild test` (`FrostClickTests`)：**20 passed, 0 failed**（含 XPC 丢弃 `representedObject` 时 `tag`/`title` 解析与 `kqueue` 目录监听实测）。

## 新增交付：v0.6.0 全面更名为 Quick-Extensions（快捷扩展）

- **品牌与标识全面切换**：英文名称改为 `Quick-Extensions`（`Quick-Extensions.app` / `QuickExtensionsFinder.appex`），中文名称改为「快捷扩展」，Bundle ID 升级为 `com.songh.quickextensions`（扩展 `.FinderSync` / 测试 `.Tests`），URL Scheme 为 `quickextensions://`，共享目录切换至 `~/Library/Application Support/Quick-Extensions/`，远端仓库与更新源切换至 `Altair-Codes/Quick-Extensions`。
- **旧版配置无损迁移**：[SharedContainerStore.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/Shared/SharedContainerStore.swift) 与 [FrostClickAppState.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/App/FrostClickAppState.swift) 在首次启动时自动从旧 `~/Library/Application Support/FrostClick/` 复制 `settings.json`、`templates/`、`icons/`（保留原目录不删除）。
- **验证结果（v0.6.0 Build 9）**：`cargo fmt` / `clippy` / `test`（18 passed）与 `xcodebuild test`（22 passed）全通过。

## 新增交付：v0.6.1 固定主窗口舒适比例与全页面 UI 布局精修

- **主窗口固定 1080 × 720 舒适比例**：[FrostClickApp.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/App/FrostClickApp.swift) 与 [GlassSurfaceModifier.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/Views/GlassSurfaceModifier.swift) 引入 `FixedWindowSizeEnforcer` 叠加 `.windowResizability(.contentSize)`，锁定主窗口为 `1080 × 720`（小屏幕自动按 `visibleFrame` 安全兜底），禁用拖拽缩放与全屏拉伸；[MainSettingsView.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/Views/MainSettingsView.swift) 锁定侧边栏 `184 pt` 并移除折叠按钮。
- **消除分段标签挤压与胶囊折行**：为 [ToolboxSettingsView.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/Views/ToolboxSettingsView.swift)、[FoldersHubView.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/Views/FoldersHubView.swift)、[FolderIconSettingsView.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/Views/FolderIconSettingsView.swift)、[MenuPreviewSheetView.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/Views/MenuPreviewSheetView.swift) 全部分段 `Picker` 补齐 `.labelsHidden()` 与 `.fixedSize()`；为 `StatusPill`、主/次按钮及 Bento 卡片标题增加单行约束；重整概览页 6 卡密度与目录直达双层底部工具栏。

## 新增交付：v0.6.2 程序坞（Dock）与顶部菜单栏双图标控制

- **配置兼容与动态切换**：[FrostClickSettings.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/Shared/FrostClickSettings.swift) `GeneralSettings` 新增 `showInDock`（默认 `true`）及 `decodeIfPresent` 向后兼容解码；[FrostClickAppState.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/App/FrostClickAppState.swift) 与 [AppDelegate.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/App/AppDelegate.swift) 实现启动读取、运行时 `NSApp.setActivationPolicy(.regular / .accessory)` 切换（保持当前窗口置前不丢失焦点）、关闭最后一窗保持后台常驻以及双隐藏时由 Spotlight/Finder 重开唤起主窗口。
- **概览页与设置页双入口**：[OverviewDashboardView.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/Views/OverviewDashboardView.swift) 标题栏右侧增加紧凑快捷胶囊（`Dock 栏` / `顶部栏`）；[GeneralSettingsView.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/Views/GeneralSettingsView.swift) 卡片提供完整配置与双隐藏重开提示。

## 新增交付：v0.6.3 全局隐藏右侧滚动条并优化设置页间距

- **SwiftUI + AppKit 双重隐藏滚动条**：[GlassSurfaceModifier.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/Views/GlassSurfaceModifier.swift) 新增零状态幂等 `ScrollBarHider` 修饰符 `.hideMacOSScrollBars(trigger:)`；已应用至 [MainSettingsView.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/Views/MainSettingsView.swift)、[FoldersHubView.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/Views/FoldersHubView.swift)、[MenuPreviewSheetView.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/Views/MenuPreviewSheetView.swift)、[QuickActionSheetView.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/Views/QuickActionSheetView.swift)、[FileInfoWindowView.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/Views/FileInfoWindowView.swift)，并为全项目全部 `ScrollView` 与 `List` 补齐 `showsIndicators: false` / `.scrollIndicators(.hidden)`（保留滚轮与触控板惯性滚动）。
- **设置页卡片紧凑微调**：[GeneralSettingsView.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/Views/GeneralSettingsView.swift) 调整为 `spacing: 12` 与 `.padding(15)`，提升单屏容纳度。

## 新增交付：v0.6.4 右键扩展纯后台静默执行

- **避免重复 URL 激活宿主窗口**：[RequestHandoffQueue.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/Shared/RequestHandoffQueue.swift) 新增 `isRequestPending(requestId:)`；[FinderSyncController.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClickFinder/FinderSyncController.swift) 检测到宿主已运行且通知/目录监听正常时不再发送 `quickextensions://` URL（仅在 0.35s 仍未认领时静默兜底），冷启动亦强制设置 `config.activates = false` 与 `config.hides = true`。
- **阻断 SwiftUI 外部事件弹起主窗口**：[FrostClickApp.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/App/FrostClickApp.swift) 为 3 个 `Window` 场景添加 `.handlesExternalEvents(matching: Set<String>())` 并移除主窗 `.onOpenURL`；[AppDelegate.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/App/AppDelegate.swift) 统一接收 URL 事件并在 URL 冷启动时抑制自动弹出控制台，右键点击常用目录、新建文件、拷贝路径等动作全过程保持当前 Finder 前台焦点不打断。

## 新增交付：v0.6.5 Bundle ID 统一调整为 `com.quickextensions.app`

- **标识符统一**：将宿主 App Bundle ID 从 `com.songh.quickextensions` 调整为 `com.quickextensions.app`（扩展 `com.quickextensions.app.FinderSync`、测试 `com.quickextensions.app.Tests`、App Group `group.com.quickextensions.app`、URL Type `com.quickextensions.app.handoff`、分布式通知 `com.quickextensions.app.*` 与 `scripts/package-macos.sh` 更新清单），同步更新 `README.md`、`PLAN.md`、`docs/spike.md` 与 `docs/PRIVACY_AND_UNINSTALL.md`。

## 新增交付：v0.6.6 左侧导航栏固定宽度与单行不折行修复

- **修复侧边栏被系统压缩换行**：[MainSettingsView.swift](file:///Users/songh/Documents/personal-project-folder/quick-extensions/mac/FrostClick/Views/MainSettingsView.swift) 将主窗口容器由 `NavigationSplitView` 调整为固定左侧 `184 pt` 的确定性两栏 `HStack` + `Divider()` 布局，并为菜单标题、底部状态文案与版本号补充 `.lineLimit(1)` 与 `.fixedSize(horizontal: true, vertical: false)`，避免 macOS 新系统下导航文字折行。

## 新增交付：v0.6.8 标识、双语显示名与 Universal 通用架构全面规范化

- **核心标识统一**：磁盘产物与 `PRODUCT_NAME` / `CFBundleName` 统一去连字符为 `QuickExtensions.app`；主 Bundle ID 为 `com.altair.quickextensions`，子目标全部统一为全小写 `com.altair.quickextensions.findersync` 与 `com.altair.quickextensions.tests`；数据目录升级为 `~/Library/Application Support/QuickExtensions` 并保留对旧版 `Quick-Extensions` / `FrostClick` 目录的一次性无损自动迁移。
- **macOS 原生双语显示名**：宿主与 Finder 扩展 `Info.plist` 均启用 `LSHasLocalizedDisplayName = true`，配置 `zh-Hans.lproj/InfoPlist.strings`（`快捷扩展`）与 `en.lproj/InfoPlist.strings`（`QuickExtensions`）。
- **单一 Universal 通用单包**：移除打包脚本拆分 `arm64`/`x86_64` 逻辑，Release 固定构建 `arm64 + x86_64` 通用包（`QuickExtensions-<version>-universal.dmg` / `.zip`），并内置递归全量 Mach-O `lipo -archs` 校验门禁。

## 新增交付：v0.7.1 顶栏同轴对齐修复与右键菜单收纳/展开双模式设置

- **右键菜单显示方式显性化与全站同步**：新增 `ContextMenuDisplayStyle`（`收纳进快捷扩展` / `直接展开`），在「右键动作」「设置」「菜单预览」均提供实时持久化弹簧分段切换器，开启收纳后右键一级菜单仅展示「快捷扩展 ›」并保留完整多级分类嵌套。
- **修复顶栏安全区错位与概览卡片截断**：为 `MainSettingsView` 补齐 `.ignoresSafeArea(.container, edges: .top)` 并监听 `NSTitlebarView` / `NSTitlebarContainerView` 保持红绿灯与顶栏元素严格同轴于 `centerY = 24 pt`；调整概览页「右键动作与 IDE」联动徽章位置避免标题截断。

### 未测场景与下一步

- **未测场景**：下载安装 `Quick-Extensions-0.6.0-macos-universal.dmg` 后真机首次自动迁移旧配置、系统扩展开关激活与全量动作手测；Apple Developer ID 签名公证（未配置付费证书）。
- **下一项**：从 GitHub Releases `v0.6.0` 安装 `Quick-Extensions.app` 并在系统扩展中勾选「快捷扩展」后统一调试。
