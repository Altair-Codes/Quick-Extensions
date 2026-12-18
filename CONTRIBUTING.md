# 贡献指南 · Contributing to Quick-Extensions

感谢关注 **快捷扩展（Quick-Extensions）**！本项目遵循 [MIT License](LICENSE)，欢迎提交 Issue、文档完善与 Pull Request。

---

## 技术栈与目录结构

- `crates/frostclick-core`：Rust 纯逻辑核心（菜单树构建、动作校验、安全文件名校验）
- `crates/frostclick-fs`：Rust 安全文件系统层（`openat(..., O_CREAT | O_EXCL | O_NOFOLLOW)`）
- `crates/frostclick-ffi`：C ABI 静态库（`CFrostClickFFI`）
- `mac/Shared`：宿主、扩展与测试共用的纯模型 / DTO / 队列 / 缓存键
- `mac/FrostClick`：SwiftUI / AppKit 宿主应用（`Quick-Extensions.app`：执行动作、烘焙 `32×32` 菜单图标、自更新）
- `mac/FrostClickFinder`：沙盒 Finder Sync 扩展（`QuickExtensionsFinder.appex`：严禁引入 `NSWorkspace.shared.icon` / `IconServices`）

## 本地开发与校验命令

提交 PR 前请务必全部通过以下检查：

```bash
cargo fmt --all -- --check
cargo clippy --workspace --all-targets -- -D warnings
cargo test --workspace --locked
xcodebuild -project mac/FrostClick.xcodeproj -scheme FrostClick -destination 'platform=macOS' test
```

确认扩展隔离约束（仅允许注释说明，不允许代码调用）：

```bash
rg -n "NSWorkspace\.shared\.icon|IconServices|FolderIconRenderer" mac/FrostClickFinder/
```

## 工程底线（强制遵守）

1. **禁止私有 API 与 Finder 注入**：仅使用官方 `FinderSync`、`NSServices` 与 `NSWorkspace` 公开接口，绝不自动禁用或干扰用户安装的其他右键扩展。
2. **扩展轻量化红线**：`mac/FrostClickFinder` 不得调用 `NSWorkspace.shared.icon`、不得渲染大图，确保扩展物理内存长期保持在 `20 MB` 以内。
3. **文件安全底线**：任何新建文件必须经过安全命名与 `O_CREAT | O_EXCL` 独占校验，绝不覆盖已有文件或跟随恶意符号链接。
4. **零遥测与本地优先**：禁止引入任何第三方统计、上报、广告或账号体系；配置导出必须脱敏。

## 提交规范

使用 Conventional Commits 中文描述，例如：

- `feat(finder): 新增菜单双语实时切换`
- `fix(fs): 修复特殊符号文件名顺序编号边界`
- `perf(finder): 降低扩展常驻内存占用`
- `docs: 更新卸载与隐私说明`
