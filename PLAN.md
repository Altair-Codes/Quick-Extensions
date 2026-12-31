# 快捷扩展 · QuickExtensions — macOS Finder 右键工具开发计划

版本 0.1 规划稿（`v0.6.0` 起正式定名为 QuickExtensions / 快捷扩展） ｜ 单人开发 + 编程 Agent ｜ 默认中文 ｜ MIT 开源

> **品牌与工程约定**：中文名「快捷扩展」，英文名 `QuickExtensions`，仓库 `Quick-Extensions`，Bundle ID `com.altair.quickextensions`（扩展 `com.altair.quickextensions.findersync`），应用 `QuickExtensions.app`，宣传语「一键触达，无限可能。」。最低系统目标已确定为 `macOS 14.0+`（macOS 26+ 条件启用 Liquid Glass）。

## 01 产品目标

在 Finder 里找到项目目录后，右键一次就能用常用 IDE 打开。进入目录后，在空白处右键创建 Markdown，或者直接进入该目录的终端。设置窗口负责管理这些动作，日常使用不需要先打开窗口。

免费开源，MIT 协议。离线可用，无账号、试用期、订阅、广告或使用统计。设置只管理本工具提供的动作。Finder 决定系统菜单的顺序与显示位置，不能承诺任意隐藏或重排其他应用的菜单。

**首个可演示场景**  在设置中添加一个临时项目目录和本机已安装的编辑器。退出设置窗口，右键目录并在编辑器中打开，右键目录内空白处创建两次笔记，得到「未命名.md」和「未命名 2.md」。关闭 Markdown 动作后，下次打开菜单不再出现它。全程不覆盖已有内容。

## 02 第一周先验证系统能做什么

苹果将 Finder Sync 定位于同步目录。它能在注册目录中提供菜单，苹果同时明确指出它不适合用作通用 Finder 界面修改工具。将它隔离为可移除的实验适配器。先走本地开发与开源分发路线，不预设商店审核结果。不得使用私有 API、注入 Finder、模拟鼠标、关闭 SIP 或拦截全局右键。

| 入口 | 目的 | 必须验证 | 失败时的处理 |
|---|---|---|---|
| Finder Sync 扩展 | 尽可能贴近截图的直接右键 | 已注册目录内的空白处、单文件、单目录和多选分别测试，记录实际可见层级 | 只发布验证通过的场景，无法稳定工作时不默认开启 |
| macOS 服务 NSServices | 对选中的文件或文件夹执行「用快捷扩展打开…」 | 从服务粘贴板取文件 URL，主程序未启动时也能收到，记录菜单位置 | 显示启用说明，允许拖放 |
| 菜单栏 MenuBarExtra | 独立打开收藏、应用和动作面板 | 无 Finder 上下文时手选目标或拖入文件夹 | 始终保留主窗口入口 |
| Finder 工具栏按钮，P1 | 调出常用目录 | 实测未注册目录中的上下文是否为 nil | 无目标只显示收藏 |

验收报告必须区分「直接右键可用」「仅服务可用」「仅手选可用」「未测」。服务入口无法替代空白处右键。若直接右键失败，首要目标仍未达到，单独列出阻塞，禁止用设置页模拟菜单冒充已接入。

### 真机探针清单

1. 准备完整 Xcode、可用 SDK、Rust stable、签名身份和可配置的 App Group。记录系统 build、CPU、Xcode 与 rustc 版本。先验证宿主、嵌入的 .appex、签名、沙盒与共享容器。缺少签名能力时继续 Rust 测试和服务原型，扩展状态标记待验证。
2. 由用户选取测试根目录，在它下面建 demo、demo/src 和一个文本文件。只注册测试根，另建相邻未注册目录作对照。注册观察范围不等于获得写权限。
3. 在 FIFinderSync.menu(for:) 区分 contextualMenuForContainer、contextualMenuForItems 和 toolbarItemMenu。在允许的回调内读取 targetedURL()、selectedItemURLs()，生成本次不可变上下文。记录类型、数量和是否为空，调试日志不记真实路径。切换两个窗口验证不会串目录。
4. 初版先做「复制路径」探针，再做「打开目录」和「新建 Markdown」。扩展只传递动作请求，主程序重新检查权限并执行。测试窗口关闭、宿主进程退出、扩展重载及连续点击。对比系统服务能拿到的上下文。
5. 在 docs/spike.md 逐格填写本机结果、复现方式、脱敏截图、失败原因和采用方案。桌面、iCloud、OneDrive、外置盘、网络卷各自验证，不从本地文件夹结果推断。遇到其他扩展冲突不自动禁用对方。

## 03 默认交互与功能范围

### 菜单按场景变化

| 右键位置 | 首选动作 | 其他可用动作 | 隐藏或禁用 |
|---|---|---|---|
| 文件夹内空白处 | 新建文件 › Markdown、TXT、JSON、SQL | 在终端打开、常用目录、复制当前目录路径 | 所有依赖选中文件的动作 |
| 单个目录 | 用指定 IDE 打开 | 在终端打开、新建文件到该目录、加入常用、复制路径 | 文件专用动作 |
| 单个文件 | 用指定应用打开 | 复制路径、复制文件名、在所在目录打开终端 | 直接向文件内新建 |
| 多选 | 复制全部路径，每项一行 | 仅显示支持全部项目且允许多选的应用 | 新建、加入常用、进入终端 |
| 无可靠目标 | 打开常用目录 | 打开设置、选择目标 | 所有隐式写入 |

默认在本工具的菜单中最多置顶 3 项，其余归入「更多操作」。提供「精简为一个子菜单」选项，系统不支持的层级按实测降级。只对本工具内部排序。路径复制默认输出原始 POSIX 路径，带换行的文件名改用逐项文件 URL 格式并明确提示。

**开发者预设**  用户在本机选择 IntelliJ IDEA、Antigravity、Sublime Text、VS Code 或其他 .app。允许将最常用的一款直接置顶，例如「用 IDEA 打开」。只显示已配置且可解析的应用。Terminal 优先验证用目录 URL 打开，必须核对实际工作目录；iTerm2、其他终端逐个适配。禁止拼接 shell 命令，无法确认工作目录时隐藏相应快捷项。

**新建文件**  首版提供 UTF-8 文本模板，JSON 默认写入 `{}` 和换行。支持修改显示名、默认文件名、扩展名、顺序、启用状态和创建后定位。新建后默认在 Finder 显示，不模拟按键触发重命名。后续加入 Java、Vue、TS、YAML、Shell、README.md、.gitignore 和自定义真实文档模板。Office、WPS、iWork 仅复制用户有权使用的有效模板，包目录单独适配。导入模板不自动执行、不自动打开。

**常用目录**  拖入或通过系统选择器添加，支持别名、排序、移除、重新定位。移除只删收藏记录。目录移动后尝试刷新书签，卷离线显示「未连接」，权限失效显示「重新授权」。菜单栏与右键共用同一份收藏。

**后续范围**  P1 加入复制到指定目录、模板导入、快捷面板搜索、设置导入导出。P2 再评估移动到、文件夹图标备份与恢复、隔空投送、图片转换、按文件名建目录和快捷指令。永久删除、批量改权限、解散文件夹、任意脚本插件和全局三指手势不进入首版。

## 04 窗口与毛玻璃设计

以系统设置的分栏窗口为基础。默认进入「右键菜单」，用户立即能看到哪些动作会出现在 Finder 中。使用原生标题栏、交通灯、系统字体和 SF Symbols。侧栏底部只放扩展状态与帮助，去掉大 Logo、评分、登录和购买区域。

| 区域 | 设计与操作 |
|---|---|
| 窗口 | 初始 960 × 640 pt，最小 720 × 480 pt，记忆合法窗口尺寸。用 NavigationSplitView，侧栏建议 180–220 pt |
| 侧栏 | 右键菜单、快速打开、新建文件、常用目录、通用与权限、关于。P1 再显示「发送到」。使用系统选中态 |
| 标题栏 | 当前页名，右侧搜索、添加、更多。无可添加内容时隐藏加号，避免重复工具条 |
| 右键菜单页 | 顶部切换「空白处 / 文件 / 文件夹 / 多选」，下方 Table 展示启用、动作名称、适用范围、置顶和拖动柄。勾选即时保存。右侧可选预览标注「仅预览本工具的菜单」 |
| 快速打开页 | 展示应用图标、别名、适用类型和状态。点加号选择 .app，编辑面板配置允许多选、置顶和测试打开。缺失应用提供重新选择 |
| 模板与收藏页 | 复用列表，双击改别名，Return 确认，Esc 取消。底部显示所选项详情及移除按钮。完整路径支持复制，过长时中间截断 |
| 通用与权限 | 菜单栏开关、语言、作用目录、扩展启用指引、重新检测、脱敏诊断。分别显示目录授权和扩展状态，状态未知时显示「待验证」 |
| 菜单栏 | 顶部搜索，中间常用目录和最近选择的应用，底部「选择目标…」「设置…」「退出」。不扫描最近访问过的私人文件 |

### 材质和布局规则

- macOS 14–15 作为基础兼容目标。采用原生侧栏材质，必要时用 NSVisualEffectView 的 sidebar 材质。正文使用系统窗口底色、标准表格和分隔线。
- macOS 26 及以上使用支持 Liquid Glass 的 SDK 重编译，优先让系统工具栏和侧栏自动适配。自定义悬浮控件才在 `#available(macOS 26.0, *)` 分支使用 `glassEffect`。更新版本含 27 测试环境另行回归，不根据版本号硬写模糊半径。Finder 内的菜单始终由系统绘制。
- 减少透明度时自定义玻璃换不透明系统背景。增强对比度时加强边界并保留文字状态。减少动态效果时取消位移。深浅色、窗口失焦和系统强调色实时响应。
- 采用 4/8/12/16/20 pt 间距，列表行高建议 32–36 pt，正文使用 body，次要路径使用 caption。内容区边距 20 pt，小窗口 12 pt。仅列表纵向滚动，标题和底部操作固定。窗口宽低于 900 pt 时预览改为弹出面板，低于 800 pt 时折叠侧栏，保留系统恢复按钮。
- 交互默认用系统动画，额外淡入 120–160 ms。⌘F 搜索、⌘, 设置、空格切换启用，提供键盘上移和下移替代拖动。VoiceOver 读出动作名称、开关及可用状态。搜索期间禁用拖动，避免过滤后误排序。

### 组件交付约定

| SwiftUI 组件 | 输入 | 事件与状态 |
|---|---|---|
| SettingsShell | selectedSection、integrationStatus | 切页、打开帮助、恢复窗口，初次加载不闪空列表 |
| ActionTable | rows、context、query、revision | toggle、pin、move、rename，失败回滚并显示原因 |
| MenuPreview | MenuModel | 切场景，仅渲染 Rust 返回的树，不执行磁盘动作 |
| TargetEditor | app 或 folder、可用能力 | choose、validate、save、cancel，重复项定位原记录 |
| PermissionPanel | scopeStatus、extensionStatus | authorize、recheck，拒绝后仍能使用其他已授权目录 |
| QuickPanel | favorites、target、query | chooseTarget、run、dismiss，无选中目标不复用上一次的目录 |

空列表显示单一主操作，例如「添加第一个应用」。搜索无结果提供清除按钮。保存中禁止重复提交，失败保留编辑值。首次引导只需选择测试目录、启用可用入口、执行一次真实动作，可跳过。

## 05 工程设计

以 Rust 为业务核心，SwiftUI 和 AppKit 负责系统界面、沙盒授权和应用调用。只做 Mac，首版不加 WebView、后台服务器、数据库或常驻轮询进程。配置规模小，采用版本化 JSON 原子快照。后续若需要大量历史记录再评估 SQLite。

| 路径 | 职责 |
|---|---|
| Cargo.toml、crates/frostclick-core | Rust 纯逻辑。动作注册、场景过滤、排序、文件命名、模板校验、配置迁移与错误码 |
| crates/frostclick-fs | Rust 文件操作。接收已授权目录句柄，独占创建、写入、清理失败产物，测试只使用临时目录 |
| crates/frostclick-ffi | staticlib 与 C 头文件。暴露版本、构建菜单、校验请求、执行文本新建、释放内存等窄接口 |
| mac/FrostClick.xcodeproj | FrostClick、FrostClickFinder、FrostClickTests 共享 scheme，扩展嵌入宿主，构建时链接对应架构 Rust 静态库 |
| mac/FrostClick | SwiftUI 设置、菜单栏、服务接收、应用启动、文件选择器、权限管理、单写入端 |
| mac/FrostClickFinder | Finder Sync 适配器。仅取上下文、渲染 NSMenu、提交动作，不加载完整设置界面 |
| mac/Shared | Swift DTO、App Group 快照读取、请求交接、错误映射。扩展目标只链接可用于扩展的 API |
| fixtures、docs、scripts | 跨语言固定样例，真机报告、版本兼容表、构建与发布脚本 |

### 先冻结数据契约

以下为预览及扩展共用的最小样例。id 永久稳定，label 可随语言变化。动作参数只能引用已配置资源。Swift 端持有真实 URL，Rust 过滤时只需要特征和资源引用。

```json
{
  "schemaVersion": 1,
  "revision": 12,
  "actions": [
    {"id":"new.md","kind":"createText","ref":"md","enabled":true,"pinned":false,"order":10},
    {"id":"open.ide","kind":"openApp","ref":"ide","enabled":true,"pinned":true,"order":20},
    {"id":"copy.path","kind":"copyPath","enabled":true,"pinned":false,"order":30}
  ],
  "templates": [{"id":"md","stem":"未命名","suffix":"md","body":""}],
  "apps": [{"id":"ide","label":"IDEA","accepts":["folder"],"multi":false}]
}
```

| 接口 | 约定 |
|---|---|
| build_menu(snapshot, context) → MenuModel | context 含 source、targetKind、selectionCount、类型集合、可用能力。输出按 order 和 id 稳定排序的树，节点含 id、label、enabled、reason、children。纯内存，禁止联网、扫描、启动应用或等待宿主 |
| validate_action(request, latest) → Plan 或错误 | 检查版本、动作是否仍启用、上下文与目标数量。返回受限枚举 CreateText、OpenApp、OpenFolder、OpenTerminal 或 CopyPath，禁止传自定义命令字符串 |
| create_text(dir_fd, template) → CreatedName | 目录句柄由 Swift 在授权有效期内借出，Rust 不关闭调用者句柄。返回实际文件名，Swift 负责 Finder 定位 |
| save_settings(expectedRevision, changes) | 宿主串行校验，写临时文件后同卷替换，revision 加一。冲突要求重新加载。扩展缓存最近有效快照，损坏时禁用写入并提示修复 |

FFI 使用受限长度 UTF-8 JSON 和明确的字节长度，返回内存由同一 Rust 库的 free 函数释放一次。明确空指针规则、ABI 版本和最大长度，捕获可展开的 panic，禁止跨语言展开。真实文件 URL 不经有损字符串转换参与写入。提交 Rust 与 Swift 双向解码测试，覆盖空输入、未知枚举、中文和缺字段。

### 从点击到执行

1. 宿主保存私有书签和模板正文，仅将渲染所需的脱敏配置快照、注册目录引用和 revision 放入 App Group。扩展启动和配置通知时异步刷新，通知只作提示，失效时重新读取。扩展多实例不能共享进程内单例。
2. 扩展在菜单回调内捕获目标，绑定到本次菜单项。点击后生成 UUID 请求，包含时间、revision、actionId 和本地目标引用。优先验证以共享容器中每请求独立文件原子投递，扩展通过合法可用的系统机制唤起宿主。可试验 NSWorkspace 打开自有 URL，仅携带 UUID，先核实当前 SDK 对扩展调用的限制。调用不可用时实测已运行菜单栏宿主的通知消费方案，未运行则明确提示。不得假定通知会唤醒进程。
3. 宿主仅接受共享队列内存在、格式正确、未消费且未超时的请求。以原子改名认领，默认 30 秒失效。外部 URL 不得直接提供路径、应用或命令。宿主崩溃后不自动重放写请求。临时目标数据完成即清理，启动时清扫过期项。若唤醒方案不成立，回退服务或菜单栏并记录直接右键限制。
4. 宿主解析本地书签，检查授权范围、目标身份、动作与当前配置，必要时请求用户重新选择。访问结束成对释放安全作用域。App Group 只解决数据共享，不能当作磁盘授权。拒绝时不自动申请完全磁盘访问、辅助功能或自动化权限。
5. 应用打开交给 NSWorkspace，用用户选定的 .app 和文件 URL 数组。复制用 NSPasteboard。耗时操作离开主线程。成功默认安静完成，新建文件可选择定位；失败显示可操作说明，禁止静默写入其他目录。

**文件安全底线**  名称拒绝空值、NUL、路径分隔符、单点和双点。只接受单个文件名。对授权根以下的路径逐级校验，不跟随逃逸的符号链接。以目录句柄配合 openat 和 O_CREAT \| O_EXCL \| O_NOFOLLOW 独占创建，遇到 EEXIST 依次追加空格和序号，限定重试次数。写入失败只清理身份仍匹配的本次产物。复制冲突默认保留两份，跨卷移动另立任务，复制完成且校验成功前绝不删源文件。设置导出排除书签、私人路径、历史请求和密钥。

错误码至少覆盖 NO_TARGET、OUT_OF_SCOPE、PERMISSION_DENIED、STALE_BOOKMARK、APP_MISSING、READ_ONLY、NAME_CONFLICT、DISK_FULL、STALE_REQUEST、UNSUPPORTED_CONTEXT。每项映射到中文提示和恢复办法。例如只读卷显示「该位置只读，请选择其他目录」，不自动改权限。

## 06 按顺序执行的任务单

单人全职估算，按每天一个工作日计。MVP 约 14–20 天，首个公开候选版本累计 18–26 天。证书办理、等待测试机器和系统兼容性阻塞另计。每项完成后在 docs/STATUS.md 记录实际结果，未验证的部分不得勾选。

| 完成 | ID / 耗时 | 前置 | 实现与验收 |
|---|---|---|---|
| [ ] | T00 · 0.5–1 天 | 无 | 检查已有仓库、工具链和签名条件。创建最小 Cargo workspace 与 Xcode 工程、共享 scheme、README、状态表。主程序显示 Rust 返回的版本 |
| [ ] | T01 · 2–3 天 | T00 | 实现第 02 节探针。提交 docs/spike.md，明确空白处、单选、多选、冷启动和服务降级的真机结果 |
| [ ] | T02 · 1.5–2 天 | T00 | 固化 JSON、FFI、菜单纯函数和 fixtures。四种上下文快照测试通过，Swift 与 Rust 解析一致 |
| [ ] | T03 · 2–3 天 | T01、T02 | 接入单写入配置、目录授权和请求交接。两个 Finder 窗口不串目录，过期、重放、撤权均拒绝。验证设置变化可生效 |
| [ ] | T04 · 2–3 天 | T03 | 先交付快速打开、终端和复制路径。用真实项目副本验证 IDE 打开正确目录、终端 pwd 正确、路径含空格与中文正常 |
| [ ] | T05 · 2 天 | T03 | 交付文本模板和常用目录。连续及并发创建均无覆盖，移除收藏不修改磁盘对象，脱机后可恢复 |
| [ ] | T06 · 3–4 天 | T04、T05 | 完成设置窗口、拖动排序、预览、菜单栏、引导及辅助功能。按第 04 节做最小窗口与深浅色回归 |
| [ ] | T07 · 1–2 天 | T06 | 执行 MVP 验收，填写真实可用场景，修复阻塞项。交付本地可运行 .app、构建说明与测试记录 |
| [ ] | T08 · 2–3 天 | T07 | 扩展兼容性、性能与异常回归，核实 Intel 和 Apple Silicon 的实际覆盖，附可复现证据 |
| [ ] | T09 · 2–3 天 | T08 | 整理 MIT、第三方许可、贡献指南、中英文 README、隐私说明、卸载与故障文档。制作候选包和校验值，单独记录签名公证状态 |

**工期调整规则**  T01 超出 3 天仍无直接菜单证据时，保留实验分支和最小复现，先推进 T02 以及服务、菜单栏可用部分。T03–T07 中受影响的场景保留待验，不能将降级版标为完整 MVP。优先删可选预览、提示音、导出功能，保留权限和防覆盖测试。

## 07 验证与交付

### 自动检查

在仓库根运行：

```bash
rustc -Vv
xcodebuild -version
cargo fmt --all -- --check
cargo clippy --workspace --all-targets -- -D warnings
cargo test --workspace --locked
xcodebuild -project mac/FrostClick.xcodeproj -scheme FrostClick -destination 'platform=macOS' test
```

- 方法测试覆盖四种上下文、混合多选、禁用项、已卸载应用、空配置、配置版本过新、损坏恢复和修饰字符。未知版本不覆盖原配置。
- 在临时目录做并发 20 次同名新建，必须得到 20 个不同文件，预置同名文件内容逐字节不变。测试空格、引号、中文、emoji、只读、符号链接替换、写入中断和磁盘满模拟。
- 性能目标为 Release 下 100 个动作、预热后 1,000 次构建菜单模型 P95 ≤ 10 ms。另测扩展菜单回调耗时、宿主冷启动和空闲 CPU，记录机型和样本。目标值不可直接填成实测值。

### 手工验收矩阵

| 范围 | 通过条件 |
|---|---|
| 本地项目根、子目录、相邻未授权目录 | 区分容器与选中项，未授权不写入，重启后仍能正确访问 |
| 主程序退出、扩展停用、配置损坏 | 正确执行或明确报告不可用，有可用替代入口，无重复执行 |
| 外置卷拔出、云文件未下载、网络卷不可达 | 不阻塞 Finder，不隐式下载大文件，不回退写入主目录 |
| 14、15、26、27 测试环境 | 按系统 build 和架构逐项记通过、失败、未测。至少验证一台旧版与一台新版后再声明跨代支持 |
| 浅色、深色、降低透明度、增强对比度、减少动态效果 | 文字与选中状态可辨，原生玻璃无叠加，最小窗口无裁切，键盘可独立完成添加与排序 |
| 更新与卸载 | 覆盖升级不丢配置，停用扩展后不留下失效入口，清理设置不触碰用户创建的文件 |

发布前分别构建 aarch64-apple-darwin 与 x86_64-apple-darwin 所需的静态库，核对宿主和扩展架构及 deployment target。使用与目标兼容的 Xcode 和 SDK，无法覆盖的架构明确列为未验证。公开分发预编译包时按 Apple 流程完成 Developer ID 签名、Hardened Runtime、公证及票据验证。无证书时优先交付源码和本机编译说明。用户免费使用与维护者的 Apple 开发者费用分开核算。不得提交私钥或自动公开发布。

## 08 官方参考资料

- [Finder Sync 扩展定位与受监控目录](https://developer.apple.com/library/archive/documentation/General/Conceptual/ExtensibilityPG/Finder.html)
- [Finder Sync 菜单回调](https://developer.apple.com/documentation/findersync/1501586-fifindersync/1501585-menuformenukind)
- [macOS 系统服务](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/SysServices/Articles/providing.html)
- [App Sandbox 文件访问](https://developer.apple.com/documentation/security/accessing-files-from-the-macos-app-sandbox)
- [App Groups](https://developer.apple.com/documentation/xcode/configuring-app-groups)
- [Liquid Glass 适配](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass)
- [macOS 软件公证](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)
