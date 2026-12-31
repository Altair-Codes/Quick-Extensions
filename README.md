# 快捷扩展 · QuickExtensions

中文 | [English](README.en.md)

**一键触达，无限可能。**

`QuickExtensions`（中文名：**快捷扩展**，原名 `FrostClick / 霜键`）是一款免费开源的 macOS Finder 右键与快捷动作工具（MIT 协议）。离线可用，无账号、无订阅、无统计；在 Finder 中右键直达常用 IDE、终端、新建文档（自动防覆盖命名）与路径复制，采用原生 macOS 毛玻璃与 Liquid Glass 设计语言，并内置基于 GitHub Releases 的应用内自动更新。

- 仓库地址：<https://github.com/Altair-Codes/Quick-Extensions>
- 最新安装包下载：<https://github.com/Altair-Codes/Quick-Extensions/releases/latest>
- 系统要求：macOS 14.0+（macOS 26+ 自动启用 Liquid Glass 玻璃材质）
- 开源协议：[MIT License](LICENSE)

---

## 核心特性

- **原生 macOS 极简 Bento 控制台**：采用 Apple 原生极简侧栏与 6 页分栏设计（**概览**、**右键动作**、**新建模板**、**目录直达**、**图标工坊**、**设置**）；支持拖拽 `.app`/文件夹添加、双语菜单联动、右键菜单实时预览、脱敏配置导入导出、快速上手引导与实时扩展内存监控。
- **Finder 全场景右键菜单与超轻扩展**：默认覆盖系统磁盘与外接磁盘，空白处、单目录、单文件、多选全场景覆盖「新建文件 / 换标 / 剪切粘贴 / 进入终端与 IDE / 文件信息快捷子菜单」；针对 iCloud / OneDrive 同步目录提供 `系统服务 → 用快捷扩展打开…` 独立快捷动作窗口；采用宿主预烘焙 `32×32` PNG 图标缓存，扩展零 `IconServices` 驻留，真机实测 `phys_footprint` 约 `7.1 MB`。
- **新建文件与真模板生成**：内置 Markdown、TXT、JSON、SQL、RTF、XML、`Word / 文字文档`（`.docx`）、`Excel / 表格`（`.xlsx`）、`PPT / 演示文稿`（`.pptx`）、WPS 旧版格式、iWork、Shell、Python、YAML 以及 Java / Vue / TypeScript / README / `.gitignore` / Dockerfile 等开发者预设，支持弹窗自定义正文、导入任意自定义模板与「自定义创建新文件」；文本类走 Rust 核心 `openat(..., O_CREAT | O_EXCL | O_NOFOLLOW)` 独占创建，自动顺延 `未命名.md` → `未命名 2.md`，绝不覆盖已有文件。
- **发送文件到… 与常用目录**：一键将文件/文件夹移动或复制到指定常用目录；支持菜单栏与右键直达常用文件夹。
- **文件（夹）图标定制**：内置 18 款分类文件夹图标 + 自定义图片导入（自动归一化为 512×512），支持右键/控制台一键换标与恢复默认图标。
- **文件（夹）工具箱**：直达终端与常用 IDE（自动检测本机已安装 IDEA / VS Code / Cursor / Sublime Text / Antigravity / Xcode 等，默认终端置顶、多个 IDE 收纳子菜单防裁切），集成剪切粘贴移动、解散文件夹、文件信息（快捷子菜单与流式 MD5 / SHA-256 详情窗）、图片格式转换（PNG/JPG/HEIC/TIFF/BMP）、设为墙纸、隔空投送、发送替身到桌面、打印、赋予写入权限、隐藏切换与二次确认彻底删除。
- **应用内更新（免回 GitHub 手动重装）**：内置更新引擎自动检查 `update-manifest.json`，应用内下载新版并完成 SHA-256 与代码签名校验后，原子替换本地 `QuickExtensions.app` 并自动重启。
- **零追踪隐私承诺**：完全离线运行（仅在检查更新时请求 GitHub Releases 清单），不扫描用户私人目录，不上传路径或使用统计。

---

## 下载与安装

### 1. 从 GitHub Releases 安装

1. 前往 [GitHub Releases](https://github.com/Altair-Codes/Quick-Extensions/releases/latest) 下载 `.dmg` 安装包（GitHub Actions 自动产出 **Universal** 通用包，同时原生支持 Apple Silicon 与 Intel Mac）。
2. 双击打开 `.dmg`，将 `QuickExtensions.app` 拖入「应用程序（`/Applications`）」文件夹（系统中文环境下自动显示为 **快捷扩展**，英文环境显示为 **QuickExtensions**）。
3. **首次启动提示**：当前开源直发版本采用本地 Ad-hoc 签名，尚未经过 Apple Developer ID 公证。首次打开若系统提示无法验证开发者，请在 Finder 中按住 `Control` 点击 `QuickExtensions.app` 选择「打开」，或在 **系统设置 → 隐私与安全性** 中点击「仍要打开」。
4. **从旧版 `Quick-Extensions` / `FrostClick（霜键）` 升级**：首次打开 `QuickExtensions.app` 时会自动从旧配置目录（`~/Library/Application Support/Quick-Extensions/` 或 `FrostClick/`）无损迁移配置、导入模板与自定义图标至 `~/Library/Application Support/QuickExtensions/`，无需重新配置。

> **注意**：请先将 `QuickExtensions.app` 拖入「应用程序」后再使用应用内自更新；从只读 DMG 卷直接运行时会拒绝原地覆写。

### 2. 应用内热更新（免再次上 GitHub 下载）

1. 在主界面「应用内更新」卡片或右上角菜单栏点击 **检查更新**（默认启动时静默检查）。
2. 检测到新版本后点击 **立即更新并重启**，软件将自动完成：
   - 从 GitHub Releases HTTPS 白名单地址下载新版 `.zip`；
   - 流式校验 `SHA-256`、Bundle ID、版本号与 `codesign --verify --deep --strict`；
   - 备份当前 `.app` 后原子替换新版本（失败自动回滚）并自动重启新版本。

---

## 工程架构

| 模块 | 职责 |
|---|---|
| `crates/frostclick-core` | Rust 纯内存业务核心：Schema v1 配置契约、5 类上下文菜单树生成、安全命名与动作校验 |
| `crates/frostclick-fs` | Rust 安全文件系统层：`openat` + `O_CREAT \| O_EXCL \| O_NOFOLLOW` 独占创建与防逃逸校验 |
| `crates/frostclick-ffi` | C ABI 静态库与头文件（`CFrostClickFFI`）：panic 边界捕获、长度受限 JSON 交换与安全内存释放 |
| `mac/Shared` | Swift 共享 DTO、FFI 桥接、App Group 快照、防重放队列与更新校验模型（`UpdateModels.swift`） |
| `mac/FrostClick` | 宿主 App（`com.altair.quickextensions`）：权限书签、动作执行、系统服务、控制台与自更新引擎 |
| `mac/FrostClickFinder` | Finder Sync 扩展（`com.altair.quickextensions.findersync`）：上下文采集与菜单投递（保持 App Sandbox） |
| `fixtures` | Rust 与 Swift 共用的固定契约测试样例 |
| `scripts` | Rust 构建脚本（`build-rust-lib.sh`）、AppIcon 生成与 macOS 打包脚本（`package-macos.sh`） |

---

## 从源码编译与自动测试

### 环境要求

- macOS 14.0+（当前开发验证基线：macOS 27.3 / Xcode 27.3）
- Xcode 与 macOS SDK
- Rust stable 工具链（`aarch64-apple-darwin`）

### 运行全量校验与测试

```bash
cargo fmt --all -- --check
cargo clippy --workspace --all-targets -- -D warnings
cargo test --workspace --locked
xcodebuild -project mac/FrostClick.xcodeproj -scheme FrostClick -destination 'platform=macOS' test
```

---

## 本地打包与后续发版（触发应用内更新）

### 本地一键打包 Universal DMG / ZIP / Manifest

```bash
./scripts/package-macos.sh \
  --version 0.6.7 \
  --build 16 \
  --notes "更新说明"
```

产物将输出至 `dist/release/`（单一 Universal 通用版，内置 `arm64 + x86_64` 双架构校验）：
- `QuickExtensions-<version>-universal.dmg`（用户首次安装用）
- `QuickExtensions-<version>-universal.zip`（应用内更新下载用）
- `SHA256SUMS.txt`
- `update-manifest.json`（应用内更新检查的清单）

### 后续发布新版本触发旧版软件内更新

方式 A（推荐，GitHub Actions 自动打包并发布）：
1. 在 `mac/Config/Base.xcconfig` 递增 `MARKETING_VERSION` 与 `CURRENT_PROJECT_VERSION` 并提交。
2. 推送版本 tag（例如 `git tag -a v0.6.7 -m "release: v0.6.7" && git push origin v0.6.7`）。
3. [`.github/workflows/release-macos.yml`](.github/workflows/release-macos.yml) 会自动构建 `.dmg`、`.zip` 与 `update-manifest.json` 并发布到 GitHub Releases；已安装的旧版 QuickExtensions 点击「检查更新」即可直接应用内更新重启。

方式 B（本机打包后用 `gh` 上传）：
1. 运行 `./scripts/package-macos.sh --version 0.6.7 --build 16 --notes "..."`。
2. 运行 `gh release create v0.6.7 dist/release/QuickExtensions-0.6.7* dist/release/SHA256SUMS.txt dist/release/update-manifest.json --repo Altair-Codes/Quick-Extensions --title "QuickExtensions v0.6.7"`。

---

## 可选：配置 Apple Developer Team 启用 App Group

本仓库默认的开源直发配置中，宿主 App 为支持应用内自替换而关闭 App Sandbox，Finder Sync 扩展保持 App Sandbox。若你需要启用 Apple Team 签名与跨进程 App Group 共享容器，可参考：

1. 复制 [mac/Config/Local.xcconfig.example](mac/Config/Local.xcconfig.example) 为 `mac/Config/Local.xcconfig`（已被 `.gitignore` 忽略）。
2. 填入你的 `DEVELOPMENT_TEAM`，并取消注释 `CODE_SIGN_STYLE = Automatic` 与 `FROSTCLICK_*_ENTITLEMENTS`（切换至 `*.AppGroup.entitlements`）。

---

## 项目文档

- 贡献指南：[CONTRIBUTING.md](CONTRIBUTING.md)
- 隐私、卸载与故障排查：[docs/PRIVACY_AND_UNINSTALL.md](docs/PRIVACY_AND_UNINSTALL.md)
- 开发计划：[PLAN.md](PLAN.md)
- 实施与验证状态：[docs/STATUS.md](docs/STATUS.md)
- T01 真机探针报告：[docs/spike.md](docs/spike.md)
