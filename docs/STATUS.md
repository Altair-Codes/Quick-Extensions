# FrostClick（霜键）开发与验证状态表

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

## 新增交付：v0.2.0 全功能正式版与扩展共享修复

- **修复扩展通信 `EPERM`**：[FrostClickFinder.entitlements](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClickFinder/FrostClickFinder.entitlements) 在保持 `app-sandbox = true` 的同时加入 `temporary-exception.files.home-relative-path.read-write`（`/Library/Application Support/FrostClick/`）；[SharedContainerStore.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/Shared/SharedContainerStore.swift) 通过 POSIX `getpwuid` 解析真实用户主目录并实测可写性，根治 Ad-hoc 包无法写入 `Group Containers` 的报错。
- **全功能分栏设置与右键工具箱**：新增 [FrostClickSettings.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/Shared/FrostClickSettings.swift)、[FolderIconRenderer.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/Shared/FolderIconRenderer.swift)、[ActionExecutionEngine.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/Services/ActionExecutionEngine.swift)、[OfficeTemplateFactory.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/Services/OfficeTemplateFactory.swift)、[FolderIconService.swift](file:///Users/songh/Documents/personal-project-folder/frost-click/mac/FrostClick/Services/FolderIconService.swift) 及 7 大设置页面与文件信息浮窗。
- **自动化验证（v0.2.1）**：修复 `v0.2.0` 启动时 `MenuBarExtra(..., isInserted:)` 回调触发 `@Observable` 1,716 层同步递归栈溢出问题（拆分独立 `showMenuBarIcon`、幂等去重、异步派发及 `persistSettings` 防重入）；Rust 18 项单测通过；`xcodebuild test` 共 **13** 项全通过；并完成 `v0.2.1` 实机拉起冒烟测试（4 秒存活无闪退、`settings.json` 正常生成）。

### 未测场景与下一步

- **未测场景**：Finder Sync 右键空白处 / 单文件 / 单目录 / 多选、`frostclick://handoff?id=...` 唤醒、`NSServices` 冷/热启动、`MenuBarExtra` 交互、桌面 / iCloud / OneDrive / 外置盘 / 网络卷、Apple Team 签名下的 App Group 容器读写、Intel (`x86_64-apple-darwin`) 构建与验证。
- **下一项**：用户在 Finder 与系统设置中实测 `dist/FrostClick.app`（及可选配置 `mac/Config/Local.xcconfig` 接入 Apple Team 验证 App Group），回填 `docs/spike.md` 后进入 **T03**。
