# Quick-Extensions（快捷扩展）T01 真机探针报告（Spike）

> **验收分级**：`直接右键可用` ｜ `仅服务可用` ｜ `仅手选可用` ｜ `未测`
> **隐私约定**：所有日志与截图不得包含真实私人路径，仅记录动作类型、目标数量、非空标记、授权状态与错误码。

## 1. 环境与签名基线

- **系统版本**：macOS 27.3（Build `26C62`，`arm64`）
- **Xcode / SDK**：Xcode 27.3（`27C47` / `macosx27.3`）
- **Rust 工具链**：`rustc 1.100.1` (`aarch64-apple-darwin`)
- **签名方式**：本地 Ad-hoc（`-`），无 Apple Team Provisioning Profile
- **已存在第三方 Finder Sync 扩展**：本机检测到多个已安装扩展（如 `iRightMouse`、`Bandizip`、`WPS` 等）；探针测试期间未禁用、未修改任何第三方扩展。

## 2. 入口可用性矩阵（待真机实测填写）

| 入口 | 目标场景 | 当前结论 | 复现与观察结果 |
|---|---|---|---|
| Finder Sync 扩展 | 已注册目录内空白处（`contextualMenuForContainer`） | 未测（待真机点测；需 Apple Team 启用 App Group 后才能跨进程同步目录列表） | — |
| Finder Sync 扩展 | 单选文件（`contextualMenuForItems`） | 未测（待真机点测） | — |
| Finder Sync 扩展 | 单选目录（`contextualMenuForItems`） | 未测（待真机点测） | — |
| Finder Sync 扩展 | 多选混合（`contextualMenuForItems`） | 未测（待真机点测） | — |
| Finder Sync 扩展 | 相邻未注册目录对照 | 未测（待真机点测） | — |
| Finder Sync 扩展 | 两窗口快速切换不串目录 | 未测（待真机点测） | — |
| Finder Sync 扩展 | 点击唤醒宿主（`frostclick://handoff?id=...` + 通知） | 未测（待真机点测） | — |
| Finder 工具栏按钮 | 工具栏菜单（`toolbarItemMenu`）及未注册目录上下文 | 未测（待真机点测） | — |
| 系统服务 NSServices | Finder 选中项「服务 → 用快捷扩展打开…」及冷启动 | 未测（待真机点测） | — |
| 菜单栏 MenuBarExtra | 无 Finder 上下文时手选目标并执行动作 | 未测（待真机点测） | — |

## 3. 卷与目录类型覆盖（待逐项真机实测）

| 位置类型 | 状态 | 备注 |
|---|---|---|
| 本地测试目录（`demo/`、`demo/src/`） | 未测 | 禁止从本地推断外置/云盘行为 |
| 桌面（Desktop） | 未测 | — |
| iCloud Drive | 未测 | 需验证云文件未下载时不触发隐式下载 |
| OneDrive / 第三方同步盘 | 未测 | 需验证多同步扩展共存 |
| 外置磁盘 | 未测 | 需验证拔出后卷离线提示 |
| 网络共享卷 | 未测 | 需验证不可达时不阻塞 Finder |

## 4. 自动化与签名静态核查记录

### 4.1 已实证的签名与 App Group 约束

1. **实测报错（Xcode 27.3 `GatherProvisioningInputs`）**：
   - 在 `CODE_SIGN_STYLE = Manual`、`CODE_SIGN_IDENTITY = -`（无 Apple Team）条件下，当 `FrostClick.entitlements` 和 `FrostClickFinder.entitlements` 包含 `com.apple.security.application-groups` 时，Xcode 直接中断构建：
     - `error: "FrostClickFinder" requires a provisioning profile. Enable development signing and select a provisioning profile in the Signing & Capabilities editor.`
     - `error: "FrostClick" requires a provisioning profile. Enable development signing and select a provisioning profile in the Signing & Capabilities editor.`
2. **当前采取的工程拆分（不关闭沙盒）**：
   - 默认 `FrostClick.entitlements` / `FrostClickFinder.entitlements` 保持 `com.apple.security.app-sandbox = true`，暂不含 `application-groups`，使本地 Ad-hoc 构建、单测和 `NSServices` / `MenuBarExtra` 原型可运行。
   - 完整 App Group 版本保存在 `mac/FrostClick/FrostClick.AppGroup.entitlements` 和 `mac/FrostClickFinder/FrostClickFinder.AppGroup.entitlements`，通过 `mac/Config/Local.xcconfig` 一键切换。
3. **当前 Ad-hoc 包实测影响**：
   - `codesign --verify --deep --strict` 通过，宿主与内嵌 `.appex` 均已签名且开启 App Sandbox。
   - 由于当前包不含 `application-groups` entitlement，预期宿主 `SharedContainerStore.resolveContainer()` 会显示「不可用」，沙盒隔离下 `FrostClickFinder.appex` 尚无法读取宿主写入的监控目录与快照——**要完整验证 Finder Sync 直接右键，必须通过下方步骤配置 Apple Team 后重编**。

### 4.2 在 Xcode 中启用 Apple Team 与 App Group（真机测试 Finder Sync 前置）

1. 在 Xcode → Settings → Accounts 登录 Apple ID（免费个人 Apple ID 即可生成 Personal Team 开发证书与 Provisioning Profile）。
2. 复制模板：`cp mac/Config/Local.xcconfig.example mac/Config/Local.xcconfig`。
3. 编辑 `mac/Config/Local.xcconfig` 填入你的 `DEVELOPMENT_TEAM`，并取消注释：
   - `CODE_SIGN_STYLE = Automatic`
   - `CODE_SIGN_IDENTITY = Apple Development`
   - `FROSTCLICK_APP_GROUP = $(DEVELOPMENT_TEAM).com.altair.quickextensions`
   - `FROSTCLICK_HOST_ENTITLEMENTS = FrostClick/FrostClick.AppGroup.entitlements`
   - `FROSTCLICK_FINDER_ENTITLEMENTS = FrostClickFinder/FrostClickFinder.AppGroup.entitlements`
4. 重新构建：`xcodebuild -project mac/FrostClick.xcodeproj -scheme FrostClick -destination 'platform=macOS' -configuration Debug -derivedDataPath build/DerivedData build`
5. 在系统设置「登录项与扩展 → Finder 扩展」启用 **快捷扩展（Quick-Extensions）** 后按第 2/3 节表格逐项点测。
